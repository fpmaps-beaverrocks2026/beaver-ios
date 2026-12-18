import ComposableArchitecture
import Foundation
import Testing
@testable import BEAVERROCKS

@MainActor
@Suite("평론 목록")
struct ReviewListFeatureTests {
    @Test func 평점순에서도_다음_페이지를_합쳐_정렬하고_집계_개수를_유지한다() async {
        let updated = Date(timeIntervalSince1970: 10_000)
        let cursor = ReviewCursor(documentID: "newest", seconds: 100, nanoseconds: 0)
        let blocked = published("blocked", score: 100, seconds: 101, authorID: "blocked-author")
        let newest = published("newest", score: 60, seconds: 100)
        let highest = published("highest", score: 100, seconds: 50)
        let countCalls = LockIsolated(0)

        let state = ReviewTabFeature.State()
        state.reviewList.$blockedAuthors.withLock { $0 = [BlockedReviewAuthor(id: "blocked-author", name: "차단 작성자")] }
        let store = TestStore(initialState: state) {
            ReviewTabFeature(onShowBooth: { _ in })
        } withDependencies: {
            $0.date.now = updated
            $0.reviewClient.fetchCount = {
                countCalls.withValue { $0 += 1 }
                return 120
            }
            $0.reviewClient.fetchPage = { gameNo, after in
                #expect(gameNo == nil)
                if after == nil {
                    return ReviewPage(reviews: [blocked, newest], nextCursor: cursor)
                }
                #expect(after == cursor)
                return ReviewPage(reviews: [newest, highest], nextCursor: nil)
            }
        }

        await store.send(\.reviewList.refresh) {
            $0.reviewList.isLoading = true
            $0.reviewList.lastFeedRequest = .init(startedAt: updated, revision: state.reviewList.revision)
        }
        await store.receive(\.reviewList.feedLoaded) {
            $0.reviewList.isLoading = false
            $0.reviewList.didLoad = true
            $0.reviewList.nextCursor = cursor
            $0.reviewList.lastUpdated = updated
            $0.reviewList.totalCount = 120
            $0.reviewList.reviews = [blocked, newest]
        }
        #expect(store.state.sortedReviews == [newest])
        await store.send(.binding(.set(\.sort, .highestRated))) { $0.sort = .highestRated }
        await store.send(\.reviewList.loadMore) { $0.reviewList.isLoading = true }
        await store.receive(\.reviewList.pageLoaded) {
            $0.reviewList.isLoading = false
            $0.reviewList.nextCursor = nil
            $0.reviewList.reviews = [blocked, newest, highest]
        }
        #expect(countCalls.value == 1)
        #expect(store.state.reviewList.displayedCount == 120)
        #expect(store.state.reviewList.displayedCountText == "120")
        #expect(store.state.sortedReviews == [highest, newest])
        #expect(store.state.latestReview == newest)
        await store.send(.binding(.set(\.sort, .latest))) { $0.sort = .latest }
        #expect(store.state.sortedReviews == [newest, highest])
    }

    @Test func 피드_끝에_닿을_때마다_다음_페이지를_조회한다() async {
        let updated = Date(timeIntervalSince1970: 10_000)
        let reviews = (1...65).map { id in
            published(String(id), score: 80, seconds: TimeInterval(66 - id),
                      authorID: id == 1 ? "blocked-author" : nil)
        }
        let cursors = [20, 40, 60].map {
            ReviewCursor(documentID: String($0), seconds: Int64(66 - $0), nanoseconds: 0)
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
                let nextCursor = cursors.first { $0.documentID == String(end) }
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
            $0.nextCursor = cursors[0]
            $0.lastUpdated = updated
            $0.reviews = IdentifiedArray(uniqueElements: reviews.prefix(20))
        }
        #expect(offsets.value == [0])
        #expect(store.state.displayedCount == 19)
        // 집계를 못 받으면 읽은 수에 +를 붙여 전체가 아님을 보여준다.
        #expect(store.state.displayedCountText == "19+")

        for end in [40, 60, 65] {
            await store.send(.loadMore) { $0.isLoading = true }
            await store.receive(\.pageLoaded) {
                $0.isLoading = false
                $0.nextCursor = cursors.first { $0.documentID == String(end) }
                $0.reviews = IdentifiedArray(uniqueElements: reviews.prefix(end))
            }
        }
        #expect(offsets.value == [0, 20, 40, 60])
        #expect(store.state.displayedCount == 64)
        #expect(store.state.displayedCountText == "64")
    }

    @Test func 마지막_페이지면_더_조회하지_않는다() async {
        let updated = Date(timeIntervalSince1970: 10_000)
        let review = published("last", score: 80, seconds: 100)
        let calls = LockIsolated(0)
        let state = ReviewListFeature.State()
        let store = TestStore(initialState: state) {
            ReviewListFeature()
        } withDependencies: {
            $0.date.now = updated
            $0.reviewClient.fetchPage = { _, after in
                #expect(after == nil)
                calls.withValue { $0 += 1 }
                return ReviewPage(reviews: [review], nextCursor: nil)
            }
        }

        await store.send(.refresh) {
            $0.isLoading = true
            $0.lastFeedRequest = .init(startedAt: updated, revision: state.revision)
        }
        await store.receive(\.feedLoaded) {
            $0.isLoading = false
            $0.didLoad = true
            $0.lastUpdated = updated
            $0.reviews = [review]
        }
        await store.send(.loadMore)
        await store.finish()
        #expect(calls.value == 1)
    }

    @Test func 다음_페이지를_불러오는_중에는_중복_요청하지_않는다() async {
        let cursor = ReviewCursor(documentID: "newest", seconds: 100, nanoseconds: 0)
        let newest = published("newest", score: 80, seconds: 100)
        let older = published("older", score: 80, seconds: 50)
        let calls = LockIsolated(0)
        let response = AsyncStream<ReviewPage>.makeStream()
        var state = ReviewListFeature.State()
        state.didLoad = true
        state.reviews = [newest]
        state.nextCursor = cursor
        let store = TestStore(initialState: state) {
            ReviewListFeature()
        } withDependencies: {
            $0.reviewClient.fetchPage = { _, after in
                #expect(after == cursor)
                calls.withValue { $0 += 1 }
                for await page in response.stream { return page }
                throw CancellationError()
            }
        }

        await store.send(.loadMore) { $0.isLoading = true }
        await store.send(.loadMore)
        await store.send(.loadMore)
        response.continuation.yield(ReviewPage(reviews: [older], nextCursor: nil))
        response.continuation.finish()
        await store.receive(\.pageLoaded) {
            $0.isLoading = false
            $0.nextCursor = nil
            $0.reviews = [newest, older]
        }
        #expect(calls.value == 1)
    }

    @Test func 피드는_60초_안에_자동_재조회하지_않고_수동_새로고침은_바로_한다() async {
        let start = Date(timeIntervalSince1970: 10_000)
        let now = LockIsolated(start)
        let cursor = ReviewCursor(documentID: "newest", seconds: 100, nanoseconds: 0)
        let newest = published("newest", score: 80, seconds: 100)
        let older = published("older", score: 80, seconds: 50)
        let requestedCursors = LockIsolated<[ReviewCursor?]>([])
        let state = ReviewListFeature.State()
        let store = TestStore(initialState: state) {
            ReviewListFeature()
        } withDependencies: {
            $0.date = DateGenerator { now.value }
            $0.reviewClient.fetchPage = { _, after in
                requestedCursors.withValue { $0.append(after) }
                if after == nil { return ReviewPage(reviews: [newest], nextCursor: cursor) }
                return ReviewPage(reviews: [older], nextCursor: nil)
            }
        }

        await store.send(.refreshFeedIfNeeded) {
            $0.isLoading = true
            $0.lastFeedRequest = .init(startedAt: start, revision: state.revision)
        }
        await store.receive(\.feedLoaded) {
            $0.isLoading = false
            $0.didLoad = true
            $0.nextCursor = cursor
            $0.lastUpdated = start
            $0.reviews = [newest]
        }

        let manualRefresh = start.addingTimeInterval(59)
        now.setValue(manualRefresh)
        await store.send(.loadMore) { $0.isLoading = true }
        await store.receive(\.pageLoaded) {
            $0.isLoading = false
            $0.nextCursor = nil
            $0.reviews = [newest, older]
        }
        await store.send(.refreshFeedIfNeeded)
        #expect(requestedCursors.value == [nil, cursor])

        await store.send(.refresh) {
            $0.isLoading = true
            $0.lastFeedRequest = .init(startedAt: manualRefresh, revision: state.revision)
        }
        await store.receive(\.feedLoaded) {
            $0.isLoading = false
            $0.nextCursor = cursor
            $0.lastUpdated = manualRefresh
            $0.reviews = [newest]
        }
        #expect(requestedCursors.value == [nil, cursor, nil])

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
        #expect(requestedCursors.value == [nil, cursor, nil, nil])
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

    @Test func 로컬_기록_없이도_목록의_내_평론을_찾아_수정_화면을_연다() async {
        let game = Catalog.bundled.games[0]
        let receipt = ReviewSaveReceipt(projectID: "test", reviewID: "mine")
        let text = String(repeating: "가", count: 110)
        let review = Review(gameNo: game.no, score: 80, text: text, tags: [.sound], date: .now,
                            authorName: "비버", monitorConsent: true, saveReceipt: receipt)
        let other = Review(gameNo: game.no, score: 100, text: "다른 평론", tags: [], date: .now)
        var state = ReviewTabFeature.State()
        state.reviewList.reviews = [
            PublishedReview(id: "other", review: other),
            PublishedReview(id: receipt.reviewID, review: review, isMine: true),
        ]
        let store = TestStore(initialState: state) {
            ReviewTabFeature(onShowBooth: { _ in })
        }

        #expect(store.state.reviewList.localReviews.isEmpty)
        #expect(store.state.ownReview(for: game) == review)
        await store.send(.writeReviewTapped(game)) {
            $0.editor = ReviewEditorFeature.State(game: game, existingReview: review)
        }
        #expect(store.state.editor?.isEditing == true)
        #expect(store.state.editor?.stars == 4)
        #expect(store.state.editor?.text == text)
        #expect(store.state.editor?.textLimit == text.count)
        #expect(store.state.editor?.authorName == "비버")
        #expect(store.state.editor?.monitorConsent == true)
    }

    private func published(_ id: String, score: Int, seconds: TimeInterval, authorID: String? = nil) -> PublishedReview {
        let review = Review(gameNo: 3, score: score, text: "평론", tags: [], date: Date(timeIntervalSince1970: seconds))
        return PublishedReview(id: id, review: review, authorID: authorID)
    }

    @Test(arguments: [true, false])
    func 목록에서_내_평론_한_건만_삭제한다(hasLocalReceipt: Bool) async {
        let receipt = ReviewSaveReceipt(projectID: "test", reviewID: "me_3")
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
        state.$localReviews.withLock { $0 = hasLocalReceipt ? [local, another] : [another] }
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
    }

    @Test func UUID_평론을_신고할_때_평론의_부스_번호를_쓴다() async {
        let id = UUID().uuidString.lowercased()
        let review = Review(gameNo: 42, score: 80, text: "다른 평론", tags: [], date: .now)
        var state = ReviewListFeature.State()
        state.reviews = [PublishedReview(id: id, review: review)]
        let store = TestStore(initialState: state) {
            ReviewListFeature()
        } withDependencies: {
            $0.reviewClient.report = { draft in
                #expect(draft.reviewID == id)
                #expect(draft.gameNo == review.gameNo)
                #expect(draft.body.contains("부스 번호: 42"))
            }
        }
        store.exhaustivity = .off

        await store.send(.reportRequested(id, .spam))
        await store.receive(\.reportFinished)
    }

    @Test(arguments: [true, false])
    func 신고한_평론은_작성자를_직접_차단할_때까지_보인다(mailOpened: Bool) async {
        let author = BlockedReviewAuthor(id: "author", name: "작성자")
        let review = published("review", score: 80, seconds: 100, authorID: author.id)
        let draft = ReviewReportDraft(reviewID: review.id, gameNo: review.review.gameNo, reason: .spam)
        let recorder = AnalyticsRecorder()
        let store = TestStore(initialState: ReviewListFeature.State(reviews: [review])) {
            ReviewListFeature()
        } withDependencies: {
            $0.defaultFileStorage = .inMemory
            $0.analytics = recorder.client
            $0.reviewClient.report = { sent in
                #expect(sent == draft)
                if !mailOpened { throw ReviewSaveError.unavailable }
            }
        }

        await store.send(.reportRequested(review.id, .spam)) { $0.isReporting = true }
        #expect(store.state.visibleReviews == [review])
        #expect(store.state.blockedAuthors.isEmpty)

        store.exhaustivity = .off
        await store.receive(\.reportFinished) { $0.isReporting = false }
        let title = mailOpened ? "메일 앱에서 신고를 보내 주세요" : "메일 앱을 열지 못했어요"
        #expect(store.state.notice?.title == TextState(title))
        #expect(store.state.visibleReviews == [review])
        #expect(store.state.blockedAuthors.isEmpty)

        await store.send(.blockAuthor(id: author.id, name: author.name))
        #expect(store.state.blockedAuthors == [author])
        #expect(store.state.visibleReviews.isEmpty)
        #expect(recorder.events == [.reviewReport(.spam, mailOpened: mailOpened), .authorBlock])
    }
}
