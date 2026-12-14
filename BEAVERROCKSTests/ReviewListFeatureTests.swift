import ComposableArchitecture
import Foundation
import Testing
@testable import BEAVERROCKS

@MainActor
@Suite("평론 목록")
struct ReviewListFeatureTests {
    @Test func 전체_평론은_마지막_페이지까지_조회하고_공개_목록을_정렬한다() async {
        let updated = Date(timeIntervalSince1970: 10_000)
        let cursor = ReviewCursor(documentID: "newest", seconds: 100, nanoseconds: 0)
        let blocked = published("blocked", score: 100, seconds: 101, authorID: "blocked-author")
        let newest = published("newest", score: 60, seconds: 100)
        let highest = published("highest", score: 100, seconds: 50)

        let state = ReviewTabFeature.State()
        state.reviewList.$blockedAuthors.withLock { $0 = [BlockedReviewAuthor(id: "blocked-author", name: "차단 작성자")] }
        let store = TestStore(initialState: state) {
            ReviewTabFeature(onShowBooth: { _ in })
        } withDependencies: {
            $0.date.now = updated
            $0.reviewClient.fetchPage = { gameNo, after in
                #expect(gameNo == nil)
                if after == nil {
                    return ReviewPage(reviews: [blocked, newest], nextCursor: cursor)
                }
                #expect(after == cursor)
                return ReviewPage(reviews: [highest], nextCursor: nil)
            }
        }

        await store.send(\.reviewList.refresh) { $0.reviewList.isLoading = true }
        await store.receive(\.reviewList.feedLoaded) {
            $0.reviewList.isLoading = false
            $0.reviewList.didLoad = true
            $0.reviewList.lastUpdated = updated
            $0.reviewList.reviews = [blocked, newest, highest]
        }
        #expect(store.state.sortedReviews == [newest, highest])
        #expect(store.state.latestReview == newest)
        await store.send(.binding(.set(\.sort, .highestRated))) { $0.sort = .highestRated }
        #expect(store.state.sortedReviews == [highest, newest])
        #expect(store.state.latestReview == newest)
    }

    @Test func 서버에_내_평론이_있으면_기존_값을_채워_작성기를_연다() async {
        let game = Catalog.bundled.games[0]
        let review = Review(gameNo: game.no, score: 80, text: "기존 평론", tags: [], date: .now,
                            authorName: "비버", monitorConsent: true)
        var state = ReviewTabFeature.State()
        state.reviewList.reviews = [PublishedReview(id: "mine", review: review, isMine: true)]
        let store = TestStore(initialState: state) {
            ReviewTabFeature(onShowBooth: { _ in })
        }

        await store.send(.writeReviewTapped(game)) {
            $0.editor = ReviewEditorFeature.State(game: game)
            $0.editor?.stars = 4
            $0.editor?.text = "기존 평론"
            $0.editor?.authorName = "비버"
            $0.editor?.monitorConsent = true
        }
        #expect(store.state.reviewList.localReviews.isEmpty)
    }

    private func published(_ id: String, score: Int, seconds: TimeInterval, authorID: String? = nil) -> PublishedReview {
        let review = Review(gameNo: 3, score: score, text: "평론", tags: [], date: Date(timeIntervalSince1970: seconds))
        return PublishedReview(id: id, review: review, authorID: authorID)
    }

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
