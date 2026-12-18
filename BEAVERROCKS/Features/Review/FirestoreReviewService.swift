import ComposableArchitecture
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
    /// 전체 개수를 셀 때의 상한. firestore.rules의 list limit과 같다.
    private static let countLimit = 1000
    private static let logger = Logger(subsystem: "org.beaverrocks.BEAVERROCKS", category: "Firebase")

    @Shared(.reviews) private var reviews
    @Shared(.reviewFeedRevision) private var revision
    private var configuredApp: FirebaseApp?
    private var migrationTask: Task<Void, Error>?
    private var ownershipRestorationTask: Task<Void, Error>?
    private var pendingGames: Set<Int> = []
    private var isDeletingAll = false

    private init() {}

    func configureAtLaunch() {
        do {
            let app = try firebaseApp()
            guard let projectID = app.options.projectID else { throw ReviewSaveError.configuration }
            Task {
                try? await migrateLegacyReviews(app: app, projectID: projectID)
                try? await restoreOwnedReviews(app: app, projectID: projectID)
            }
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

        try await migrateLegacyReviews(app: app, projectID: projectID)
        try? await restoreOwnedReviews(app: app, projectID: projectID)
        guard !isDeletingAll, pendingGames.insert(review.gameNo).inserted else { throw ReviewSaveError.alreadySaving }
        defer { pendingGames.remove(review.gameNo) }

        let keys = ReviewEditKeyStore(projectID: projectID)
        let localReceipt = reviews[id: review.gameNo]?.saveReceipt
        let reservedID = try keys.reviewIDsByGame()[review.gameNo]
        if let localReceipt, localReceipt.projectID == projectID, localReceipt.reviewID != reservedID {
            throw ReviewSaveError.permissionDenied
        }
        let reviewID = reservedID ?? UUID().uuidString.lowercased()
        let authorID = try keys.authorID()
        // Save the reservation before sending so an interrupted response can be retried with the same ID and key.
        let key = try keys.reserveKey(for: reviewID, gameNo: review.gameNo)
        let receipt = ReviewSaveReceipt(projectID: projectID, reviewID: reviewID)
        let firestore = Firestore.firestore(app: app)
        let document = firestore.document(receipt.documentPath)
        let proof = firestore.collection("boothReviewEditKeys").document(reviewID)
        let hash = ReviewOwnership.hash(key)

        // A transaction requires a server commit and does not enqueue an offline write.
        do {
            _ = try await firestore.runTransaction { transaction, _ in
                transaction.setData(Self.editProof(key), forDocument: proof)
                transaction.setData([
                    "authorUID": authorID,
                    "gameNo": review.gameNo,
                    "score": review.score,
                    "text": text,
                    "tags": review.tags.map(\.rawValue),
                    "updatedAt": FieldValue.serverTimestamp(),
                    "authorName": authorName,
                    "monitorConsent": review.monitorConsent ?? false,
                    "editKeyHash": hash,
                ], forDocument: document)
                return nil
            }
        } catch {
            throw Self.saveError(error, projectID: projectID)
        }

        var savedReview = review
        savedReview.text = text
        savedReview.authorName = authorName.isEmpty ? nil : authorName
        savedReview.saveReceipt = receipt
        try await storeLocalReview(savedReview)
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
        let app = try? firebaseApp()
        if let app, let projectID = app.options.projectID {
            if let receipt = review.saveReceipt, receipt.projectID != projectID {
                throw ReviewSaveError.permissionDenied
            }
            do {
                try await migrateLegacyReviews(app: app, projectID: projectID)
            } catch where review.saveReceipt == nil {
                // Local-only reviews can be deleted even when migration fails.
            }
            try? await restoreOwnedReviews(app: app, projectID: projectID)
        } else if review.saveReceipt != nil {
            throw ReviewSaveError.configuration
        }

        guard let receipt = review.saveReceipt, let app else {
            guard !isDeletingAll, !pendingGames.contains(review.gameNo) else { throw ReviewSaveError.alreadySaving }
            if reviews[id: review.gameNo] == review {
                $reviews.withLock { _ = $0.remove(id: review.gameNo) }
                try await $reviews.save()
                $revision.withLock { $0 += 1 }
            }
            return
        }
        guard !isDeletingAll, pendingGames.insert(review.gameNo).inserted else { throw ReviewSaveError.alreadySaving }
        defer { pendingGames.remove(review.gameNo) }
        _ = try await deleteRemoteReview(receipt, gameNo: review.gameNo, firestore: Firestore.firestore(app: app))
    }

    @discardableResult
    func deleteAllReviews() async throws -> Int {
        guard let app = try? firebaseApp(), let projectID = app.options.projectID else {
            throw ReviewSaveError.configuration
        }
        try await migrateLegacyReviews(app: app, projectID: projectID)
        try? await restoreOwnedReviews(app: app, projectID: projectID)
        guard !isDeletingAll, pendingGames.isEmpty else { throw ReviewSaveError.alreadySaving }
        isDeletingAll = true
        defer { isDeletingAll = false }

        let firestore = Firestore.firestore(app: app)
        let keys = ReviewEditKeyStore(projectID: projectID)
        var removedGames: Set<Int> = []
        for (gameNo, reviewID) in try keys.reviewIDsByGame() {
            let receipt = ReviewSaveReceipt(projectID: projectID, reviewID: reviewID)
            if try await deleteRemoteReview(receipt, gameNo: gameNo, firestore: firestore) {
                removedGames.insert(gameNo)
            }
        }
        // Clear local-only records and any old receipts that could not be claimed.
        $reviews.withLock { reviews in
            reviews.removeAll { review in
                guard review.saveReceipt?.projectID == nil || review.saveReceipt?.projectID == projectID else {
                    return false
                }
                removedGames.insert(review.gameNo)
                return true
            }
        }
        try await $reviews.save()
        $revision.withLock { $0 += 1 }
        return removedGames.count
    }

    private func deleteRemoteReview(_ receipt: ReviewSaveReceipt, gameNo: Int, firestore: Firestore) async throws -> Bool {
        let keys = ReviewEditKeyStore(projectID: receipt.projectID)
        let key = try keys.key(for: receipt.reviewID)
        let document = firestore.document(receipt.documentPath)
        let proof = firestore.collection("boothReviewEditKeys").document(receipt.reviewID)
        let removedRemote: Bool
        do {
            let result = try await firestore.runTransaction { transaction, errorPointer in
                do {
                    // A lost delete response can be retried even when the document is already gone.
                    guard try transaction.getDocument(document).exists else { return false }
                    guard let key else { throw ReviewSaveError.permissionDenied }
                    transaction.setData(Self.editProof(key), forDocument: proof)
                    transaction.deleteDocument(document)
                    return true
                } catch {
                    errorPointer?.pointee = error as NSError
                }
                return nil
            }
            removedRemote = (result as? Bool) == true
        } catch {
            throw Self.saveError(error, projectID: receipt.projectID)
        }
        let removedLocal = reviews[id: gameNo]?.saveReceipt == receipt
        if removedLocal {
            $reviews.withLock { _ = $0.remove(id: gameNo) }
            try await $reviews.save()
        }
        try keys.removeKey(for: receipt.reviewID)
        $revision.withLock { $0 += 1 }
        return removedRemote || removedLocal
    }

    private func migrateLegacyReviews(app: FirebaseApp, projectID: String) async throws {
        if let migrationTask { return try await migrationTask.value }
        let auth = Auth.auth(app: app)
        guard let user = auth.currentUser, user.isAnonymous else { return }

        let task = Task {
            do {
                try await claimLegacyReviews(authorID: user.uid, app: app, projectID: projectID)
                try auth.signOut()
            } catch {
                throw Self.saveError(error, projectID: projectID)
            }
        }
        migrationTask = task
        defer { migrationTask = nil }
        try await task.value
    }

    private func claimLegacyReviews(authorID: String, app: FirebaseApp, projectID: String) async throws {
        let keys = ReviewEditKeyStore(projectID: projectID)
        _ = try keys.authorID(reusing: authorID)
        let firestore = Firestore.firestore(app: app)
        let authored = firestore.collection("boothReviews")
            .whereField("authorUID", isEqualTo: authorID)
            .order(by: FieldPath.documentID())
            .limit(to: Self.pageSize)
        var query = authored
        while true {
            let page = try await query.getDocuments(source: .server)
            for document in page.documents {
                let data = try document.data(as: ReviewDocument.self)
                let reviewID = document.documentID
                guard reviewID == "\(authorID)_\(data.gameNo)" else { continue }
                if let hash = data.editKeyHash {
                    guard let key = try keys.key(for: reviewID), ReviewOwnership.hash(key) == hash else { continue }
                } else {
                    let key = try keys.reserveKey(for: reviewID, gameNo: data.gameNo)
                    let hash = ReviewOwnership.hash(key)
                    let proof = firestore.collection("boothReviewEditKeys").document(reviewID)
                    let reference = document.reference
                    let claimed = try await firestore.runTransaction { transaction, errorPointer in
                        do {
                            let current = try transaction.getDocument(reference)
                            guard current.exists else { return false }
                            if let currentHash = current.get("editKeyHash") as? String { return currentHash == hash }
                            transaction.setData(Self.editProof(key), forDocument: proof)
                            transaction.updateData(["editKeyHash": hash], forDocument: reference)
                            return true
                        } catch {
                            errorPointer?.pointee = error as NSError
                            return nil
                        }
                    }
                    guard claimed as? Bool == true else {
                        try keys.removeKey(for: reviewID)
                        continue
                    }
                }

                var local = data.review
                local.saveReceipt = ReviewSaveReceipt(projectID: projectID, reviewID: reviewID)
                try await storeLocalReview(local)
            }
            guard page.count == Self.pageSize, let last = page.documents.last else { return }
            query = authored.start(afterDocument: last)
        }
    }

    private func restoreOwnedReviews(app: FirebaseApp, projectID: String) async throws {
        if let ownershipRestorationTask { return try await ownershipRestorationTask.value }
        guard !isDeletingAll, pendingGames.isEmpty else { return }

        // Keep the completed task for this launch. A failed attempt can be retried.
        let task = Task {
            do {
                let keys = ReviewEditKeyStore(projectID: projectID)
                let firestore = Firestore.firestore(app: app)
                for (gameNo, reviewID) in try keys.reviewIDsByGame() {
                    guard reviews[id: gameNo]?.saveReceipt?.projectID != projectID,
                          let key = try keys.key(for: reviewID) else { continue }

                    let receipt = ReviewSaveReceipt(projectID: projectID, reviewID: reviewID)
                    let document = try await firestore.document(receipt.documentPath).getDocument(source: .server)
                    guard document.exists else { continue }
                    // A write waiting on a previous failed attempt may have resumed during the read.
                    guard !isDeletingAll, !pendingGames.contains(gameNo) else { throw ReviewSaveError.alreadySaving }
                    guard reviews[id: gameNo]?.saveReceipt?.projectID != projectID,
                          try keys.key(for: reviewID) == key else { continue }

                    guard document.get("gameNo") as? Int == gameNo,
                          document.get("editKeyHash") as? String == ReviewOwnership.hash(key) else {
                        try keys.removeKey(for: reviewID)
                        continue
                    }

                    var review = try document.data(as: ReviewDocument.self).review
                    review.saveReceipt = receipt
                    try await storeLocalReview(review)
                }
            } catch {
                ownershipRestorationTask = nil
                throw error
            }
        }
        ownershipRestorationTask = task
        try await task.value
    }

    private func storeLocalReview(_ review: Review) async throws {
        $reviews.withLock { $0[id: review.gameNo] = review }
        try await $reviews.save()
        $revision.withLock { $0 += 1 }
    }

    nonisolated private static func editProof(_ key: String) -> [String: Any] {
        ["key": key, "submittedAt": FieldValue.serverTimestamp()]
    }

    private static func saveError(_ error: Error, projectID: String) -> ReviewSaveError {
        if let error = error as? ReviewSaveError { return error }
        let detail = error as NSError
        logger.error("Review operation failed in \(projectID, privacy: .public): \(detail.domain, privacy: .public) \(detail.code).")
        switch error {
        case FirestoreErrorCode.permissionDenied, FirestoreErrorCode.unauthenticated:
            return .permissionDenied
        case FirestoreErrorCode.unavailable, FirestoreErrorCode.deadlineExceeded:
            return .unavailable
        default:
            return .unknown
        }
    }

    /// 전체 평론 개수. 목록을 다 읽지 않고 서버 count 집계로 센다 (1000개당 읽기 1회).
    /// list 규칙이 limit을 요구하므로 상한을 두고 센다.
    func fetchCount() async throws -> Int? {
        let app = try firebaseApp()
        let query = Firestore.firestore(app: app).collection("boothReviews").limit(to: Self.countLimit)
        let snapshot = try await query.count.getAggregation(source: .server)
        return snapshot.count.intValue
    }

    func fetchPage(gameNo: Int?, cursor: ReviewCursor?) async throws -> ReviewPage {
        let app = try firebaseApp()
        guard let projectID = app.options.projectID else { throw ReviewSaveError.configuration }
        try? await migrateLegacyReviews(app: app, projectID: projectID)
        try? await restoreOwnedReviews(app: app, projectID: projectID)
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
        let ownedIDs = Set(reviews.compactMap { review in
            review.saveReceipt.flatMap { $0.projectID == projectID ? $0.reviewID : nil }
        })
        let keys = ReviewEditKeyStore(projectID: projectID)
        let keychainKeys = Dictionary(uniqueKeysWithValues: documents.compactMap { document -> (String, String)? in
            let id = document.documentID
            guard !ownedIDs.contains(id), let key = try? keys.key(for: id) else { return nil }
            return (id, key)
        })
        let published = try documents.map { document in
            let data = try document.data(as: ReviewDocument.self)
            let isMine = ReviewOwnership.isMine(
                documentID: document.documentID,
                editKeyHash: data.editKeyHash,
                localReceiptIDs: ownedIDs,
                keychainKeys: keychainKeys
            )
            var review = data.review
            if isMine { review.saveReceipt = ReviewSaveReceipt(projectID: projectID, reviewID: document.documentID) }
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
        return ReviewPage(reviews: published, nextCursor: nextCursor)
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
            options.apiKey = "AIzaSyLocalEmulatorKeyForTests000000000"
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
    let editKeyHash: String?

    var review: Review {
        Review(gameNo: gameNo, score: score, text: text, tags: tags, date: updatedAt.dateValue(),
               authorName: authorName.flatMap { $0.isEmpty ? nil : $0 }, monitorConsent: monitorConsent)
    }
}
