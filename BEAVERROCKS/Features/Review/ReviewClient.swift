import ComposableArchitecture
import Foundation

nonisolated struct PublishedReview: Equatable, Identifiable, Sendable {
    let id: String
    let review: Review
    var authorID: String? = nil
    var isMine = false
}

nonisolated struct ReviewCursor: Equatable, Sendable {
    let documentID: String
    let seconds: Int64
    let nanoseconds: Int32
}

nonisolated struct ReviewPage: Equatable, Sendable {
    let reviews: [PublishedReview]
    let nextCursor: ReviewCursor?
}

nonisolated enum ReviewSaveError: Error, Equatable, Sendable {
    case configuration, authentication, permissionDenied, unavailable, alreadySaving, unknown
    case contentRejected, noLongerAvailable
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
    let reason: ReviewReportReason

    var subject: String { "[BEAVERMAPS 평론 신고] \(reason.title)" }

    var body: String {
        let gameNo = reviewID.split(separator: "_").last.map(String.init) ?? "-"
        return """
        신고 사유: \(reason.title)
        부스 번호: \(gameNo)
        평론 ID: \(reviewID)

        추가로 알려주실 내용이 있다면 아래에 적어 주세요.

        """
    }
}

nonisolated enum ReviewAccountDeletionError: Error, Equatable {
    case requiresRecentLogin
}

@DependencyClient
nonisolated struct ReviewClient: Sendable {
    var publish: @Sendable (Review) async throws -> SavedReview
    var fetchPage: @Sendable (_ gameNo: Int?, _ cursor: ReviewCursor?) async throws -> ReviewPage
    var report: @Sendable (ReviewReportDraft) async throws -> Void
    var copyReport: @Sendable (ReviewReportDraft) async -> Void
    var deleteReview: @Sendable (Review) async throws -> Void
    var hasAnonymousAccount: @Sendable () async -> Bool = { false }
    var deleteAnonymousAccount: @Sendable () async throws -> Void

    /// 문서 조회 한도를 지키면서 전체 목록을 읽는다.
    func fetchFeed() async throws -> [PublishedReview] {
        var reviews: [PublishedReview] = []
        var cursor: ReviewCursor?
        repeat {
            try Task.checkCancellation()
            let page = try await fetchPage(nil, cursor)
            reviews.append(contentsOf: page.reviews)
            cursor = page.nextCursor
        } while cursor != nil
        return reviews
    }
}

extension ReviewClient: DependencyKey {
    static let liveValue = Self(
        publish: { try await FirestoreReviewService.shared.publish($0) },
        fetchPage: { try await FirestoreReviewService.shared.fetchPage(gameNo: $0, cursor: $1) },
        report: { try await FirestoreReviewService.shared.report($0) },
        copyReport: { await FirestoreReviewService.shared.copyReport($0) },
        deleteReview: { try await FirestoreReviewService.shared.deleteReview($0) },
        hasAnonymousAccount: { await FirestoreReviewService.shared.hasAnonymousAccount() },
        deleteAnonymousAccount: { try await FirestoreReviewService.shared.deleteAnonymousAccount() }
    )

    static let testValue = Self()
    static let previewValue = Self(
        publish: { review in
            SavedReview(
                review: review,
                receipt: ReviewSaveReceipt(projectID: "preview", documentPath: "boothReviews/preview_\(review.gameNo)")
            )
        },
        fetchPage: { _, _ in ReviewPage(reviews: [], nextCursor: nil) },
        report: { _ in },
        copyReport: { _ in },
        deleteReview: { _ in },
        hasAnonymousAccount: { false },
        deleteAnonymousAccount: {}
    )
}

extension DependencyValues {
    var reviewClient: ReviewClient {
        get { self[ReviewClient.self] }
        set { self[ReviewClient.self] = newValue }
    }
}
