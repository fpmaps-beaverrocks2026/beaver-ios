import ComposableArchitecture
import Foundation

nonisolated struct PublishedReview: Equatable, Identifiable, Sendable {
    let id: String
    let review: Review
    var authorID: String? = nil
    var isMine = false
}

nonisolated struct ReviewCursor: Hashable, Sendable {
    let documentID: String
    let seconds: Int64
    let nanoseconds: Int32
}

nonisolated struct ReviewPage: Equatable, Sendable {
    let reviews: [PublishedReview]
    let nextCursor: ReviewCursor?
}

nonisolated enum ReviewSaveError: Error, Equatable, Sendable {
    case configuration, permissionDenied, unavailable, alreadySaving, unknown, contentRejected
}

nonisolated enum ReviewReportReason: String, CaseIterable, Sendable {
    case abuse, inappropriate, personalInformation, spam, other

    var title: String {
        switch self {
        case .abuse: "욕설·괴롭힘"
        case .inappropriate: "부적절한 콘텐츠"
        case .personalInformation: "개인정보 노출"
        case .spam: "스팸·광고"
        case .other: "기타"
        }
    }
}

nonisolated struct ReviewReportDraft: Equatable, Sendable {
    static let address = "hello@plusminus-zero.com"

    let reviewID: String
    let gameNo: Int
    let reason: ReviewReportReason

    var subject: String { "[BeaverMaps 2026 평론 신고] \(reason.title)" }

    var body: String {
        """
        신고 사유: \(reason.title)
        부스 번호: \(gameNo)
        평론 ID: \(reviewID)

        추가로 알려주실 내용이 있다면 아래에 적어 주세요.

        """
    }
}

@DependencyClient
nonisolated struct ReviewClient: Sendable {
    var publish: @Sendable (Review) async throws -> SavedReview
    var fetchPage: @Sendable (_ gameNo: Int?, _ cursor: ReviewCursor?) async throws -> ReviewPage
    var fetchCount: @Sendable () async throws -> Int?
    var report: @Sendable (ReviewReportDraft) async throws -> Void
    var copyReport: @Sendable (ReviewReportDraft) async -> Void
    var deleteReview: @Sendable (Review) async throws -> Void
    var deleteAllReviews: @Sendable () async throws -> Int
}

extension ReviewClient: DependencyKey {
    static let liveValue = Self(
        publish: { try await FirestoreReviewService.shared.publish($0) },
        fetchPage: { try await FirestoreReviewService.shared.fetchPage(gameNo: $0, cursor: $1) },
        fetchCount: { try await FirestoreReviewService.shared.fetchCount() },
        report: { try await FirestoreReviewService.shared.report($0) },
        copyReport: { await FirestoreReviewService.shared.copyReport($0) },
        deleteReview: { try await FirestoreReviewService.shared.deleteReview($0) },
        deleteAllReviews: { try await FirestoreReviewService.shared.deleteAllReviews() }
    )

    static let testValue: Self = {
        var client = Self()
        client.fetchCount = { nil }
        return client
    }()
    static let previewValue = Self(
        publish: { review in
            @Shared(.reviews) var reviews
            @Shared(.reviewFeedRevision) var revision
            let receipt = ReviewSaveReceipt(projectID: "preview", reviewID: "preview_\(review.gameNo)")
            var local = review
            local.saveReceipt = receipt
            $reviews.withLock { $0[id: local.gameNo] = local }
            $revision.withLock { $0 += 1 }
            return SavedReview(review: local, receipt: receipt)
        },
        fetchPage: { _, _ in ReviewPage(reviews: [], nextCursor: nil) },
        fetchCount: { nil },
        report: { _ in },
        copyReport: { _ in },
        deleteReview: { review in
            @Shared(.reviews) var reviews
            @Shared(.reviewFeedRevision) var revision
            $reviews.withLock { _ = $0.remove(id: review.gameNo) }
            $revision.withLock { $0 += 1 }
        },
        deleteAllReviews: {
            @Shared(.reviews) var reviews
            @Shared(.reviewFeedRevision) var revision
            let count = $reviews.withLock { reviews in
                let count = reviews.count
                reviews.removeAll()
                return count
            }
            $revision.withLock { $0 += 1 }
            return count
        }
    )
}

extension DependencyValues {
    var reviewClient: ReviewClient {
        get { self[ReviewClient.self] }
        set { self[ReviewClient.self] = newValue }
    }
}
