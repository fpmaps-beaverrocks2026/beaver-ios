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

        var review = Review(gameNo: gameNo, score: 80, text: "굿", tags: [.fun], date: .distantPast,
                            authorName: "비버", monitorConsent: true)
        let receipt = try await service.publish(review)

        let firstPage = try await service.fetchPage(gameNo: gameNo, cursor: nil)
        let published = try #require(firstPage.reviews.first)
        #expect(receipt.projectID == "demo-beaverrocks-reviews")
        #expect(receipt.documentPath == "boothReviews/\(published.id)")
        #expect(published.review.gameNo == gameNo)
        #expect(published.review.text == review.text)
        #expect(published.review.stars == 4)
        #expect(published.review.authorName == "비버")
        #expect(published.review.monitorConsent == true)
        #expect(published.isMine)
        #expect(published.review.date > .distantPast)

        review.score = 100
        review.authorName = nil
        review.monitorConsent = false
        let updatedReceipt = try await service.publish(review)
        #expect(updatedReceipt == receipt)

        let updated = try await service.fetchPage(gameNo: gameNo, cursor: nil)
        #expect(updated.reviews.map(\.id) == [published.id])
        #expect(updated.reviews.map(\.review.stars) == [5])
        #expect(updated.reviews.first?.review.displayAuthor == "익명")
        #expect(updated.reviews.first?.review.monitorConsent == false)
    }
}
#endif
