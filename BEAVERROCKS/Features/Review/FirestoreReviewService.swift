import FirebaseAuth
import FirebaseCore
import FirebaseFirestore
import Foundation
import OSLog

@MainActor
final class FirestoreReviewService {
    static let shared = FirestoreReviewService()

    private static let appName = "BeaverRocksReviews"
    private static let pageSize = 20
    private static let logger = Logger(subsystem: "org.beaverrocks.BEAVERROCKS", category: "Firebase")

    private var configuredApp: FirebaseApp?
    private var authenticationTask: Task<String, Error>?
    private var pendingWrites: Set<String> = []

    private init() {}

    func configureAtLaunch() {
        do {
            _ = try firebaseApp()
            Self.logger.notice("Firebase configured for booth reviews.")
        } catch {
            // 설정 파일이 없는 작업 환경에서도 지도와 간판 스캔을 열 수 있다.
            Self.logger.debug("Firebase review configuration is unavailable.")
        }
    }

    func publish(_ review: Review) async throws -> ReviewSaveReceipt {
        guard let app = try? firebaseApp(), let projectID = app.options.projectID else {
            throw ReviewSaveError.configuration
        }
        let uid: String
        do {
            uid = try await authorID(for: Auth.auth(app: app))
        } catch {
            let detail = error as NSError
            Self.logger.error("Review sign-in failed in \(projectID, privacy: .public): \(detail.domain, privacy: .public) \(detail.code).")
            if detail.code == AuthErrorCode.networkError.rawValue { throw ReviewSaveError.unavailable }
            throw ReviewSaveError.authentication
        }
        try Task.checkCancellation()

        let firestore = Firestore.firestore(app: app)
        let document = firestore.collection("boothReviews").document("\(uid)_\(review.gameNo)")
        guard pendingWrites.insert(document.path).inserted else { throw ReviewSaveError.alreadySaving }
        defer { pendingWrites.remove(document.path) }
        // 트랜잭션으로 서버의 응답을 확인한다. 오프라인 큐에 들어간 상태에서는 등록 완료를 표시하지 않는다.
        do {
            _ = try await firestore.runTransaction { transaction, _ in
                transaction.setData([
                    "authorUID": uid,
                    "gameNo": review.gameNo,
                    "score": review.score,
                    "text": review.text,
                    "tags": review.tags.map(\.rawValue),
                    "updatedAt": FieldValue.serverTimestamp(),
                    "authorName": review.authorName ?? "",
                    "monitorConsent": review.monitorConsent ?? false,
                ], forDocument: document)
                return nil
            }
        } catch {
            let detail = error as NSError
            Self.logger.error("Review write failed in \(projectID, privacy: .public): \(detail.domain, privacy: .public) \(detail.code).")
            switch error {
            case FirestoreErrorCode.permissionDenied, FirestoreErrorCode.unauthenticated:
                throw ReviewSaveError.permissionDenied
            case FirestoreErrorCode.unavailable, FirestoreErrorCode.deadlineExceeded:
                throw ReviewSaveError.unavailable
            default:
                throw ReviewSaveError.unknown
            }
        }
        Self.logger.notice("Firestore acknowledged review for booth \(review.gameNo) in \(projectID, privacy: .public).")
        return ReviewSaveReceipt(projectID: projectID, documentPath: document.path)
    }

    func fetchPage(gameNo: Int?, cursor: ReviewCursor?) async throws -> ReviewPage {
        let app = try firebaseApp()
        let firestore = Firestore.firestore(app: app)
        var query: Query = firestore.collection("boothReviews")
        if let gameNo {
            query = query.whereField("gameNo", isEqualTo: gameNo)
        }
        query = query
            .order(by: "updatedAt", descending: true)
            .order(by: FieldPath.documentID(), descending: true)
            .limit(to: Self.pageSize)
        if let cursor {
            query = query.start(after: [
                Timestamp(seconds: cursor.seconds, nanoseconds: cursor.nanoseconds),
                cursor.documentID,
            ])
        }

        let documents = try await query.getDocuments(source: .server).documents
        let currentUID = Auth.auth(app: app).currentUser?.uid
        let reviews = try documents.map { document in
            let data = try document.data(as: ReviewDocument.self)
            return PublishedReview(id: document.documentID, review: data.review, isMine: data.authorUID == currentUID)
        }
        let nextCursor: ReviewCursor?
        if documents.count == Self.pageSize, let last = documents.last,
           let timestamp = last.get("updatedAt") as? Timestamp {
            nextCursor = ReviewCursor(
                documentID: last.documentID,
                seconds: timestamp.seconds,
                nanoseconds: timestamp.nanoseconds
            )
        } else {
            nextCursor = nil
        }
        return ReviewPage(reviews: reviews, nextCursor: nextCursor)
    }

    private func authorID(for auth: Auth) async throws -> String {
        if let uid = auth.currentUser?.uid { return uid }
        if let authenticationTask { return try await authenticationTask.value }

        let task = Task { try await auth.signInAnonymously().user.uid }
        authenticationTask = task
        defer { authenticationTask = nil }
        return try await task.value
    }

    private func firebaseApp() throws -> FirebaseApp {
        if let configuredApp { return configuredApp }

        #if DEBUG && targetEnvironment(simulator)
        let arguments = ProcessInfo.processInfo.arguments
        if arguments.contains("-ReviewFirebaseEmulator") {
            let environment = ProcessInfo.processInfo.environment
            let authPort = environment["REVIEW_FIREBASE_AUTH_PORT"].flatMap(Int.init) ?? 9099
            let firestorePort = environment["REVIEW_FIRESTORE_PORT"].flatMap(Int.init) ?? 8080
            let options = FirebaseOptions(googleAppID: "1:1234567890:ios:1234567890abcdef", gcmSenderID: "1234567890")
            options.projectID = "demo-beaverrocks-reviews"
            options.apiKey = "local-emulator-key"
            let app = try configureFirebaseApp(options: options)

            let auth = Auth.auth(app: app)
            auth.useEmulator(withHost: "127.0.0.1", port: authPort)
            let firestore = Firestore.firestore(app: app)
            let settings = firestore.settings
            settings.host = "127.0.0.1:\(firestorePort)"
            settings.isSSLEnabled = false
            settings.cacheSettings = MemoryCacheSettings()
            firestore.settings = settings
            if arguments.contains("-ReviewFirebaseResetEmulatorAuth") {
                try auth.signOut()
            }
            return app
        }
        #endif

        guard let url = Bundle.main.url(forResource: "GoogleService-Info", withExtension: "plist"),
              let options = FirebaseOptions(contentsOfFile: url.path),
              options.bundleID == Bundle.main.bundleIdentifier else {
            throw ConfigurationError.missing
        }
        return try configureFirebaseApp(options: options)
    }

    private func configureFirebaseApp(options: FirebaseOptions) throws -> FirebaseApp {
        FirebaseApp.configure(name: Self.appName, options: options)
        guard let app = FirebaseApp.app(name: Self.appName) else { throw ConfigurationError.missing }
        configuredApp = app
        return app
    }

    private enum ConfigurationError: Error {
        case missing
    }
}

private nonisolated struct ReviewDocument: Decodable {
    let authorUID: String
    let gameNo: Int
    let score: Int
    let text: String
    let tags: [ReviewTag]
    let updatedAt: Timestamp
    let authorName: String?
    let monitorConsent: Bool?

    var review: Review {
        Review(gameNo: gameNo, score: score, text: text, tags: tags, date: updatedAt.dateValue(),
               authorName: authorName.flatMap { $0.isEmpty ? nil : $0 }, monitorConsent: monitorConsent)
    }
}
