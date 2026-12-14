import ComposableArchitecture
import Foundation
import Testing
@testable import BEAVERROCKS

@MainActor
@Suite("평론 목록")
struct ReviewListFeatureTests {
    @Test func 여러_페이지의_공개_평론을_정렬하고_집계_개수를_표시한다() async {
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
            $0.reviewClient.fetchCount = { 120 }
            $0.reviewClient.fetchPage = { gameNo, after in
                #expect(gameNo == nil)
                if after == nil {
                    return ReviewPage(reviews: [blocked, newest], nextCursor: cursor)
                }
                #expect(after == cursor)
                return ReviewPage(reviews: [highest], nextCursor: nil)
            }
        }

        await store.send(\.reviewList.refresh) {
            $0.reviewList.isLoading = true
            $0.reviewList.lastFeedRequest = .init(startedAt: updated, revision: state.reviewList.revision)
        }
        await store.receive(\.reviewList.feedLoaded) {
            $0.reviewList.isLoading = false
            $0.reviewList.didLoad = true
            $0.reviewList.lastUpdated = updated
            $0.reviewList.totalCount = 120
            $0.reviewList.reviews = [blocked, newest, highest]
        }
        #expect(store.state.reviewList.displayedCount == 120)
        #expect(store.state.sortedReviews == [newest, highest])
        #expect(store.state.latestReview == newest)
        await store.send(.binding(.set(\.sort, .highestRated))) { $0.sort = .highestRated }
        #expect(store.state.sortedReviews == [highest, newest])
        #expect(store.state.latestReview == newest)
    }

    @Test func 피드는_최신_60개를_읽으면_다음_페이지를_조회하지_않는다() async {
        let updated = Date(timeIntervalSince1970: 10_000)
        let reviews = (1...80).map { id in
            published(String(id), score: 80, seconds: TimeInterval(81 - id),
                      authorID: id == 1 ? "blocked-author" : nil)
        }
        let offsets = LockIsolated<[Int]>([])
        let state = ReviewListFeature.State()
        state.$blockedAuthors.withLock { $0 = [BlockedReviewAuthor(id: "blocked-author", name: "차단 작성자")] }
        let store = TestStore(initialState: state) {
            ReviewListFeature()
        } withDependencies: {
            $0.date.now = updated
            $0.reviewClient.fetchCount = { throw URLError(.cannotConnectToHost) }
            $0.reviewClient.fetchPage = { gameNo, cursor in
                #expect(gameNo == nil)
                let offset = cursor.flatMap { Int($0.documentID) } ?? 0
                offsets.withValue { $0.append(offset) }
                let end = min(offset + 20, reviews.count)
                let nextCursor = end == reviews.count ? nil : ReviewCursor(
                    documentID: String(end), seconds: Int64(81 - end), nanoseconds: 0
                )
                return ReviewPage(reviews: Array(reviews[offset..<end]), nextCursor: nextCursor)
            }
        }

        await store.send(.refreshFeedIfNeeded) {
            $0.isLoading = true
            $0.lastFeedRequest = .init(startedAt: updated, revision: state.revision)
        }
        await store.receive(\.feedLoaded) {
            $0.isLoading = false
            $0.didLoad = true
            $0.lastUpdated = updated
            $0.reviews = IdentifiedArray(uniqueElements: reviews.prefix(60))
        }
        #expect(offsets.value == [0, 20, 40])
        #expect(store.state.displayedCount == 59)
    }

    @Test func 피드는_60초_안에_자동_재조회하지_않고_수동_새로고침은_바로_한다() async {
        let start = Date(timeIntervalSince1970: 10_000)
        let now = LockIsolated(start)
        let calls = LockIsolated(0)
        let state = ReviewListFeature.State()
        let store = TestStore(initialState: state) {
            ReviewListFeature()
        } withDependencies: {
            $0.date = DateGenerator { now.value }
            $0.reviewClient.fetchPage = { _, _ in
                calls.withValue { $0 += 1 }
                return ReviewPage(reviews: [], nextCursor: nil)
            }
        }

        await store.send(.refreshFeedIfNeeded) {
            $0.isLoading = true
            $0.lastFeedRequest = .init(startedAt: start, revision: state.revision)
        }
        await store.receive(\.feedLoaded) {
            $0.isLoading = false
            $0.didLoad = true
            $0.lastUpdated = start
        }

        let manualRefresh = start.addingTimeInterval(59)
        now.setValue(manualRefresh)
        await store.send(.refreshFeedIfNeeded)
        #expect(calls.value == 1)

        await store.send(.refresh) {
            $0.isLoading = true
            $0.lastFeedRequest = .init(startedAt: manualRefresh, revision: state.revision)
        }
        await store.receive(\.feedLoaded) {
            $0.isLoading = false
            $0.lastUpdated = manualRefresh
        }
        #expect(calls.value == 2)

        let expiration = manualRefresh.addingTimeInterval(60)
        now.setValue(expiration)
        await store.send(.refreshFeedIfNeeded) {
            $0.isLoading = true
            $0.lastFeedRequest = .init(startedAt: expiration, revision: state.revision)
        }
        await store.receive(\.feedLoaded) {
            $0.isLoading = false
            $0.lastUpdated = expiration
        }
        #expect(calls.value == 3)
    }

    @Test func 평론_작성으로_목록_버전이_바뀌면_60초_안에도_재조회한다() async {
        let updated = Date(timeIntervalSince1970: 10_000)
        let now = updated.addingTimeInterval(1)
        var state = ReviewListFeature.State()
        state.didLoad = true
        state.lastUpdated = updated
        state.lastFeedRequest = .init(startedAt: updated, revision: state.revision - 1)
        let store = TestStore(initialState: state) {
            ReviewListFeature()
        } withDependencies: {
            $0.date.now = now
            $0.reviewClient.fetchPage = { _, _ in ReviewPage(reviews: [], nextCursor: nil) }
        }

        await store.send(.refreshFeedIfNeeded) {
            $0.isLoading = true
            $0.lastFeedRequest = .init(startedAt: now, revision: state.revision)
        }
        await store.receive(\.feedLoaded) {
            $0.isLoading = false
            $0.lastUpdated = now
        }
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
