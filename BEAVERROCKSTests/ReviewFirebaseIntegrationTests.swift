#if DEBUG && targetEnvironment(simulator)
import Foundation
import Testing
@testable import BEAVERROCKS

@MainActor
struct ReviewFirebaseIntegrationTests {
    @Test(.enabled(if: ProcessInfo.processInfo.arguments.contains("-ReviewFirebaseEmulator")))
    func 평론을_조회하고_같은_부스의_작성자_평론을_덮어쓴다() async throws {
        let gameNo = Int.random(in: 10_000...Int(Int32.max))
        let service = FirestoreReviewService.shared

        let empty = try await service.fetchPage(gameNo: gameNo, cursor: nil)
        #expect(empty.reviews.isEmpty)

        var review = Review(gameNo: gameNo, score: 83, text: "손맛이 좋은 게임이었어요", tags: [.fun], date: .distantPast)
        try await service.publish(review)

        let firstPage = try await service.fetchPage(gameNo: gameNo, cursor: nil)
        let published = try #require(firstPage.reviews.first)
        #expect(published.review.gameNo == gameNo)
        #expect(published.review.text == review.text)
        #expect(published.review.score == 83)
        #expect(published.review.date > .distantPast)

        review.score = 94
        try await service.publish(review)

        let updated = try await service.fetchPage(gameNo: gameNo, cursor: nil)
        #expect(updated.reviews.map(\.id) == [published.id])
        #expect(updated.reviews.map(\.review.score) == [94])
    }
}
#endif
