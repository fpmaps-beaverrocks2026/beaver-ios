import ComposableArchitecture
import Foundation

nonisolated struct PublishedReview: Equatable, Identifiable, Sendable {
    let id: String
    let review: Review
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
}

@DependencyClient
nonisolated struct ReviewClient: Sendable {
    var publish: @Sendable (Review) async throws -> ReviewSaveReceipt
    var fetchPage: @Sendable (_ gameNo: Int?, _ cursor: ReviewCursor?) async throws -> ReviewPage
}

extension ReviewClient: DependencyKey {
    static let liveValue = Self(
        publish: { try await FirestoreReviewService.shared.publish($0) },
        fetchPage: { try await FirestoreReviewService.shared.fetchPage(gameNo: $0, cursor: $1) }
    )

    static let testValue = Self()
    static let previewValue = Self(
        publish: { review in ReviewSaveReceipt(projectID: "preview", documentPath: "boothReviews/preview_\(review.gameNo)") },
        fetchPage: { _, _ in ReviewPage(reviews: [], nextCursor: nil) }
    )
}

extension DependencyValues {
    var reviewClient: ReviewClient {
        get { self[ReviewClient.self] }
        set { self[ReviewClient.self] = newValue }
    }
}
