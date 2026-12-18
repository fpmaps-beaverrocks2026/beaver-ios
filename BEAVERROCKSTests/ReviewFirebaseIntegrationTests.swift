#if DEBUG && targetEnvironment(simulator)
import FirebaseAuth
import FirebaseCore
import FirebaseFirestore
import Foundation
import Testing
@testable import BEAVERROCKS

@MainActor
struct ReviewFirebaseIntegrationTests {
    @Test(.enabled(if: ProcessInfo.processInfo.arguments.contains("-ReviewFirebaseEmulator")))
    func 로그인_없이_평론을_조회하고_같은_문서를_수정하고_삭제한다() async throws {
        let gameNo = Int.random(in: 100_000...1_000_000_000)
        let service = FirestoreReviewService.shared

        let empty = try await service.fetchPage(gameNo: gameNo, cursor: nil)
        #expect(empty.reviews.isEmpty)
        let app = try #require(FirebaseApp.app(name: "BeaverRocksReviews"))
        let auth = Auth.auth(app: app)
        #expect(auth.currentUser == nil)

        var review = Review(gameNo: gameNo, score: 80,
                            text: "Shitake 퍼즐의 시발점인 역에서 ㅆㅂ 재미있었어요.",
                            tags: [.fun], date: .distantPast, authorName: "시.발 비버", monitorConsent: true)
        let saved = try await service.publish(review)
        let receipt = saved.receipt
        #expect(saved.review.text == "Shitake 퍼즐의 시발점인 역에서 *** 재미있었어요.")
        #expect(saved.review.authorName == "*** 비버")

        let firstPage = try await service.fetchPage(gameNo: gameNo, cursor: nil)
        // 전체 개수는 규칙의 list limit 안에서 count 집계로 센다.
        let total = try #require(try await service.fetchCount())
        #expect(total >= 1)
        let published = try #require(firstPage.reviews.first)
        let emulatorProject = ProcessInfo.processInfo.environment["REVIEW_FIREBASE_PROJECT_ID"] ?? "demo-beaverrocks-reviews"
        #expect(receipt.projectID == emulatorProject)
        #expect(receipt.reviewID == published.id)
        #expect(UUID(uuidString: published.id)?.uuidString.lowercased() == published.id)
        #expect(receipt.documentPath == "boothReviews/\(published.id)")
        #expect(published.review.gameNo == gameNo)
        #expect(published.review.text == saved.review.text)
        #expect(published.review.stars == 4)
        #expect(published.review.authorName == saved.review.authorName)
        #expect(published.review.monitorConsent == true)
        #expect(published.isMine)
        #expect(published.review.saveReceipt == receipt)
        #expect(published.review.date > .distantPast)

        review.score = 100
        review.text = "후반부 시 . 발 어려웠어요."
        review.authorName = nil
        review.monitorConsent = false
        let savedUpdate = try await service.publish(review)
        #expect(savedUpdate.receipt == receipt)
        #expect(savedUpdate.review.text == "후반부 *** 어려웠어요.")

        let updated = try await service.fetchPage(gameNo: gameNo, cursor: nil)
        #expect(updated.reviews.map(\.id) == [published.id])
        #expect(updated.reviews.map(\.review.stars) == [5])
        #expect(updated.reviews.first?.review.displayAuthor == "익명")
        #expect(updated.reviews.first?.review.monitorConsent == false)
        #expect(updated.reviews.first?.review.text == savedUpdate.review.text)

        review.text = "연락처 010-1234-5678"
        await #expect(throws: ReviewSaveError.contentRejected) {
            try await service.publish(review)
        }
        review.text = "재미있었어요."
        review.authorName = "shit@example.test"
        await #expect(throws: ReviewSaveError.contentRejected) {
            try await service.publish(review)
        }
        let retained = try await service.fetchPage(gameNo: gameNo, cursor: nil)
        #expect(retained.reviews.first?.review.text == savedUpdate.review.text)

        let reviewToDelete = try #require(retained.reviews.first?.review)
        let firestore = Firestore.firestore(app: app)
        let document = firestore.document(receipt.documentPath)
        let proof = firestore.collection("boothReviewEditKeys").document(receipt.reviewID)
        let wrongKey = String(repeating: "a", count: 43)
        let rejectedUpdate = firestore.batch()
        rejectedUpdate.setData(["key": wrongKey, "submittedAt": FieldValue.serverTimestamp()], forDocument: proof)
        rejectedUpdate.updateData(["score": 20, "updatedAt": FieldValue.serverTimestamp()], forDocument: document)
        await expectPermissionDenied(rejectedUpdate)

        let rejectedDelete = firestore.batch()
        rejectedDelete.setData(["key": wrongKey, "submittedAt": FieldValue.serverTimestamp()], forDocument: proof)
        rejectedDelete.deleteDocument(document)
        await expectPermissionDenied(rejectedDelete)
        #expect(try await document.getDocument(source: .server).get("score") as? Int == 100)

        var anotherReview = Review(gameNo: gameNo + 11_000, score: 80, text: "다른 부스의 평론", tags: [], date: .now)
        anotherReview.saveReceipt = try await service.publish(anotherReview).receipt

        try await service.deleteReview(reviewToDelete)
        try await service.deleteReview(reviewToDelete)
        let deleted = try await service.fetchPage(gameNo: gameNo, cursor: nil)
        #expect(deleted.reviews.isEmpty)
        let another = try await service.fetchPage(gameNo: anotherReview.gameNo, cursor: nil)
        #expect(another.reviews.first?.review.text == anotherReview.text)
        #expect(auth.currentUser == nil)

        try await service.deleteAllReviews()
        let afterDeletion = try await service.fetchPage(gameNo: anotherReview.gameNo, cursor: nil)
        #expect(afterDeletion.reviews.isEmpty)
        let keys = ReviewEditKeyStore(projectID: receipt.projectID)
        #expect(try keys.key(for: receipt.reviewID) == nil)
        #expect(try keys.reviewIDsByGame()[anotherReview.gameNo] == nil)
        #expect(auth.currentUser == nil)
    }

    private func expectPermissionDenied(_ batch: WriteBatch) async {
        do {
            try await batch.commit()
            Issue.record("Expected Firestore to reject a mismatched edit key.")
        } catch {
            let failure = error as NSError
            #expect(failure.domain == FirestoreErrorDomain)
            #expect(failure.code == FirestoreErrorCode.permissionDenied.rawValue)
        }
    }
}
#endif
