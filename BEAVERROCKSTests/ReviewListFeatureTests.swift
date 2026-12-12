import ComposableArchitecture
import Foundation
import Testing
@testable import BEAVERROCKS

@MainActor
@Suite("평론 목록")
struct ReviewListFeatureTests {
    @Test func 목록에서_내_평론_한_건만_삭제한다() async {
        let receipt = ReviewSaveReceipt(projectID: "test", documentPath: "boothReviews/me_3")
        let own = Review(gameNo: 3, score: 80, text: "제 평론", tags: [], date: .now, saveReceipt: receipt)
        let other = Review(gameNo: 3, score: 100, text: "다른 평론", tags: [], date: .now)
        var local = own
        local.date = .distantPast
        let another = Review(gameNo: 8, score: 80, text: "다른 부스의 내 평론", tags: [], date: .now)

        var state = ReviewListFeature.State()
        state.reviews = [
            PublishedReview(id: "me_3", review: own, isMine: true),
            PublishedReview(id: "other_3", review: other),
        ]
        state.$localReviews.withLock { $0 = [local, another] }
        let deleted = LockIsolated<Review?>(nil)
        let store = TestStore(initialState: state) {
            ReviewListFeature()
        } withDependencies: {
            $0.reviewClient.deleteReview = { review in deleted.setValue(review) }
        }
        store.exhaustivity = .off

        await store.send(.deleteReviewTapped(other))
        #expect(store.state.notice == nil)
        #expect(deleted.value == nil)

        await store.send(.deleteReviewTapped(own))
        #expect(store.state.notice != nil)
        #expect(deleted.value == nil)
        await store.send(.notice(.presented(.confirmDelete(own))))
        await store.receive(\.deletionFinished)

        #expect(deleted.value == own)
        #expect(store.state.reviews.ids == ["other_3"])
        #expect(store.state.localReviews.ids == [another.id])
    }
}
