import FirebaseAuth
import FirebaseCore
import FirebaseFirestore
import Foundation
import OSLog
import UIKit

@MainActor
final class FirestoreReviewService {
    static let shared = FirestoreReviewService()

    private static let appName = "BeaverRocksReviews"
    private static let pageSize = 20
    private static let logger = Logger(subsystem: "org.beaverrocks.BEAVERROCKS", category: "Firebase")

    private var configuredApp: FirebaseApp?
    private var authenticationTask: Task<User, Error>?
    private var pendingWrites: Set<String> = []
    private var isDeletingAccount = false

    private init() {}

    func configureAtLaunch() {
        do {
            _ = try firebaseApp()
            Self.logger.notice("Firebase configured for booth reviews.")
        } catch {
            // 설정 파일이 없는 작업 환경에서도 지도와 간판 스캔을 열 수 있다.
            Self.logger.error("Firebase review setup failed: \(String(describing: error), privacy: .public)")
        }
    }

    func publish(_ review: Review) async throws -> SavedReview {
        guard let app = try? firebaseApp(), let projectID = app.options.projectID else {
            throw ReviewSaveError.configuration
        }
        let originalText = review.text.trimmingCharacters(in: .whitespacesAndNewlines)
        let originalName = (review.authorName ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        guard !ReviewContentFilter.containsContactInformation(originalText, originalName) else {
            throw ReviewSaveError.contentRejected
        }
        let text = ReviewContentFilter.maskProfanity(in: originalText)
        let authorName = ReviewContentFilter.maskProfanity(in: originalName)

        guard !isDeletingAccount else { throw ReviewSaveError.alreadySaving }
        let user = try await reviewUser(for: Auth.auth(app: app))
        guard !isDeletingAccount else { throw ReviewSaveError.alreadySaving }
        let uid = user.uid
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
                    "text": text,
                    "tags": review.tags.map(\.rawValue),
                    "updatedAt": FieldValue.serverTimestamp(),
                    "authorName": authorName,
                    "monitorConsent": review.monitorConsent ?? false,
                ], forDocument: document)
                return nil
            }
        } catch {
            throw Self.saveError(error, projectID: projectID)
        }
        var savedReview = review
        savedReview.text = text
        savedReview.authorName = authorName.isEmpty ? nil : authorName
        let receipt = ReviewSaveReceipt(projectID: projectID, documentPath: document.path)
        return SavedReview(review: savedReview, receipt: receipt)
    }

    /// 운영팀 주소로 신고 메일 작성 화면을 연다. 메일 앱을 열지 못하면 오류를 던진다.
    func report(_ draft: ReviewReportDraft) async throws {
        var components = URLComponents()
        components.scheme = "mailto"
        components.path = ReviewReportDraft.address
        components.queryItems = [
            URLQueryItem(name: "subject", value: draft.subject),
            URLQueryItem(name: "body", value: draft.body),
        ]
        guard let url = components.url, await UIApplication.shared.open(url) else {
            throw ReviewSaveError.unavailable
        }
    }

    func copyReport(_ draft: ReviewReportDraft) {
        UIPasteboard.general.string = "받는 사람: \(ReviewReportDraft.address)\n제목: \(draft.subject)\n\n\(draft.body)"
    }

    func deleteReview(_ review: Review) async throws {
        guard let receipt = review.saveReceipt else { return }
        guard let app = try? firebaseApp(), let projectID = app.options.projectID else {
            throw ReviewSaveError.configuration
        }
        guard let user = Auth.auth(app: app).currentUser else { throw ReviewSaveError.authentication }

        let path = "boothReviews/\(user.uid)_\(review.gameNo)"
        guard receipt.projectID == projectID, receipt.documentPath == path else {
            throw ReviewSaveError.permissionDenied
        }
        guard !isDeletingAccount, pendingWrites.insert(path).inserted else { throw ReviewSaveError.alreadySaving }
        defer { pendingWrites.remove(path) }

        let firestore = Firestore.firestore(app: app)
        let document = firestore.document(path)
        do {
            _ = try await firestore.runTransaction { transaction, _ in
                transaction.deleteDocument(document)
                return nil
            }
        } catch {
            throw Self.saveError(error, projectID: projectID)
        }
    }

    func hasAnonymousAccount() -> Bool {
        guard let app = try? firebaseApp() else { return false }
        return Auth.auth(app: app).currentUser?.isAnonymous == true
    }

    func deleteAnonymousAccount() async throws {
        let app = try firebaseApp()
        guard let projectID = app.options.projectID else { throw ReviewSaveError.configuration }
        let auth = Auth.auth(app: app)
        guard let user = auth.currentUser else { return }
        guard user.isAnonymous else { throw ReviewSaveError.permissionDenied }
        guard !isDeletingAccount, pendingWrites.isEmpty else { throw ReviewSaveError.alreadySaving }
        isDeletingAccount = true
        defer { isDeletingAccount = false }

        do {
            _ = try await user.getIDToken()
        } catch {
            let authError = AuthErrorCode(rawValue: (error as NSError).code)
            if authError == .userNotFound || authError == .userTokenExpired || authError == .invalidUserToken {
                do {
                    try await user.reload()
                } catch {
                    if AuthErrorCode(rawValue: (error as NSError).code) == .userNotFound {
                        try auth.signOut()
                        return
                    }
                    throw error
                }
            }
            throw error
        }
        // 공개 평론을 먼저 지운 뒤 익명 계정을 삭제한다. 계정이 먼저 사라지면 평론을 지울 권한이 없어진다.
        let firestore = Firestore.firestore(app: app)
        let authored = firestore.collection("boothReviews")
            .whereField("authorUID", isEqualTo: user.uid)
            .limit(to: Self.pageSize)
        do {
            while true {
                let page = try await authored.getDocuments(source: .server)
                if page.isEmpty { break }
                let batch = firestore.batch()
                for document in page.documents { batch.deleteDocument(document.reference) }
                try await batch.commit()
            }
        } catch {
            throw Self.saveError(error, projectID: projectID)
        }

        do {
            try await user.delete()
        } catch {
            let code = AuthErrorCode(rawValue: (error as NSError).code)
            if code == .requiresRecentLogin { throw ReviewAccountDeletionError.requiresRecentLogin }
            if code != .userNotFound { throw error }
        }
        try auth.signOut()
    }

    private static func saveError(_ error: Error, projectID: String) -> ReviewSaveError {
        let detail = error as NSError
        logger.error("Review write failed in \(projectID, privacy: .public): \(detail.domain, privacy: .public) \(detail.code).")
        switch error {
        case FirestoreErrorCode.permissionDenied, FirestoreErrorCode.unauthenticated:
            return .permissionDenied
        case FirestoreErrorCode.unavailable, FirestoreErrorCode.deadlineExceeded:
            return .unavailable
        default:
            return .unknown
        }
    }

    func fetchCount() -> Int? {
        // boothReviews의 list 규칙은 limit <= 20을 요구해 전체 count()를 허용하지 않는다.
        nil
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
            let isMine = data.authorUID == currentUID
            var review = data.review
            if isMine, let projectID = app.options.projectID {
                review.saveReceipt = ReviewSaveReceipt(projectID: projectID, documentPath: document.reference.path)
            }
            return PublishedReview(id: document.documentID, review: review, authorID: data.authorUID, isMine: isMine)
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

    private func reviewUser(for auth: Auth) async throws -> User {
        if let user = auth.currentUser { return user }
        do {
            if let authenticationTask { return try await authenticationTask.value }
            let task = Task { try await auth.signInAnonymously().user }
            authenticationTask = task
            defer { authenticationTask = nil }
            return try await task.value
        } catch {
            let detail = error as NSError
            Self.logger.error("Review sign-in failed: \(detail.domain, privacy: .public) \(detail.code).")
            if detail.code == AuthErrorCode.networkError.rawValue { throw ReviewSaveError.unavailable }
            throw ReviewSaveError.authentication
        }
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
            options.projectID = environment["REVIEW_FIREBASE_PROJECT_ID"] ?? "demo-beaverrocks-reviews"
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

        guard let url = Bundle.main.url(forResource: "GoogleService-Info", withExtension: "plist") else {
            throw ConfigurationError.missingPlist
        }
        guard let options = FirebaseOptions(contentsOfFile: url.path),
              let projectID = options.projectID, !projectID.isEmpty else {
            throw ConfigurationError.invalidPlist
        }
        guard options.bundleID == Bundle.main.bundleIdentifier else {
            throw ConfigurationError.bundleIdentifierMismatch
        }
        return try configureFirebaseApp(options: options)
    }

    private func configureFirebaseApp(options: FirebaseOptions) throws -> FirebaseApp {
        FirebaseApp.configure(name: Self.appName, options: options)
        guard let app = FirebaseApp.app(name: Self.appName) else { throw ConfigurationError.appUnavailable }
        configuredApp = app
        return app
    }

    private enum ConfigurationError: Error {
        case missingPlist, invalidPlist, bundleIdentifierMismatch, appUnavailable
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
