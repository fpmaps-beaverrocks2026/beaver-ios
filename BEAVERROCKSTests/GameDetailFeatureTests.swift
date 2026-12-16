import ComposableArchitecture
import Foundation
import Testing
@testable import BEAVERROCKS

/// `GameDetailFeature`: 부스 상세와 평론 목록 동작.
@MainActor
@Suite("부스 상세")
struct GameDetailFeatureTests {
    let game = Catalog.bundled.games[0]

    @Test func 평론하기는_작성_화면을_열고_지도에서_보기는_부모에게_알린다() async {
        let store = TestStore(initialState: GameDetailFeature.State(game: game)) {
            GameDetailFeature()
        }
        await store.send(.reviewButtonTapped) {
            $0.reviewEditor = ReviewEditorFeature.State(game: game)
        }
        await store.send(.showOnMapButtonTapped)
        await store.receive(\.delegate.showOnMapRequested)
    }

    @Test func 내_평론_탭에서_로컬_기록_없이도_조회한_내_평론을_수정한다() async {
        let receipt = ReviewSaveReceipt(projectID: "test", reviewID: "mine")
        let review = Review(gameNo: game.no, score: 80, text: "기존 평론", tags: [], date: .now, saveReceipt: receipt)
        let published = PublishedReview(id: receipt.reviewID, review: review, isMine: true)
        var state = GameDetailFeature.State(game: game)
        state.selectedTab = .myReview
        let store = TestStore(initialState: state) {
            GameDetailFeature()
        } withDependencies: {
            $0.reviewClient.fetchPage = { _, _ in ReviewPage(reviews: [published], nextCursor: nil) }
        }

        await store.send(.boothReviewsVisible)
        await store.receive(\.reviewList.refresh) { $0.reviewList.isLoading = true }
        #expect(!store.state.canOpenReviewEditor)
        await store.receive(\.reviewList.pageLoaded) {
            $0.reviewList.isLoading = false
            $0.reviewList.didLoad = true
            $0.reviewList.reviews = [published]
        }
        #expect(store.state.myReview == review)
        await store.send(.reviewButtonTapped) {
            $0.reviewEditor = ReviewEditorFeature.State(game: game, existingReview: review)
        }
        #expect(store.state.reviewEditor?.isEditing == true)
    }

    @Test func 등록_완료_화면에서_둘러보기를_누르면_같은_부스의_평론을_조회한다() async {
        var state = GameDetailFeature.State(game: game)
        state.selectedTab = .myReview
        state.reviewEditor = ReviewEditorFeature.State(game: game)
        let expectedGameNo = game.no
        let store = TestStore(initialState: state) {
            GameDetailFeature()
        } withDependencies: {
            $0.reviewClient.fetchPage = { gameNo, _ in
                #expect(gameNo == expectedGameNo)
                return ReviewPage(reviews: [], nextCursor: nil)
            }
        }

        await store.send(\.reviewEditor.delegate.browseReviews) {
            $0.reviewEditor = nil
            $0.selectedTab = .othersReviews
        }
        await store.receive(\.reviewList.refresh) { $0.reviewList.isLoading = true }
        await store.receive(\.reviewList.pageLoaded) {
            $0.reviewList.isLoading = false
            $0.reviewList.didLoad = true
        }
    }

    @Test func 등록_완료_화면에서_돌아가기를_누르면_상세를_닫지_않고_내_평론_탭을_연다() async {
        var state = GameDetailFeature.State(game: game)
        var editor = ReviewEditorFeature.State(game: game)
        let review = Review(gameNo: game.no, score: 100, text: "재밌었어요.", tags: [], date: .now)
        editor.savedReview = SavedReview(
            review: review,
            receipt: ReviewSaveReceipt(projectID: "demo-test", reviewID: "test")
        )
        state.reviewEditor = editor
        let store = TestStore(initialState: state) {
            GameDetailFeature()
        } withDependencies: {
            $0.dismiss = DismissEffect { Issue.record("부스 상세가 닫혔어요.") }
        }

        await store.send(\.reviewEditor.continueButtonTapped)
        await store.receive(\.reviewEditor.delegate.continueExploring) {
            $0.reviewEditor = nil
            $0.selectedTab = .myReview
        }
    }

    @Test func 이미_본_부스의_평론_탭으로_돌아오면_서버를_다시_조회한다() async {
        var state = GameDetailFeature.State(game: game)
        state.reviewList.didLoad = true
        let review = Review(gameNo: game.no, score: 100, text: "새 평론", tags: [], date: .now)
        let published = PublishedReview(id: "another_author", review: review)
        let store = TestStore(initialState: state) {
            GameDetailFeature()
        } withDependencies: {
            $0.reviewClient.fetchPage = { _, _ in ReviewPage(reviews: [published], nextCursor: nil) }
        }

        await store.send(.boothReviewsVisible)
        await store.receive(\.reviewList.refresh) { $0.reviewList.isLoading = true }
        await store.receive(\.reviewList.pageLoaded) {
            $0.reviewList.isLoading = false
            $0.reviewList.reviews = [published]
        }
    }

    @Test func 더_보기로_설명을_펼치고_닫기로_시트를_닫는다() async {
        var dismissed = false
        let store = TestStore(initialState: GameDetailFeature.State(game: game)) {
            GameDetailFeature()
        } withDependencies: {
            $0.dismiss = DismissEffect { dismissed = true }
        }
        await store.send(.descriptionToggleButtonTapped) { $0.showsFullDescription = true }
        await store.send(.closeButtonTapped)
        #expect(dismissed)
    }

    @Test func 방문_버튼은_누를_때마다_방문_기록을_켜고_끈다() async {
        let now = Date(timeIntervalSinceReferenceDate: 1_000)
        let store = TestStore(initialState: GameDetailFeature.State(game: game)) {
            GameDetailFeature()
        } withDependencies: {
            $0.date.now = now
        }
        await store.send(.visitedButtonTapped) {
            $0.$visitLog.withLock { _ = $0.markVisited(game, at: now) }
        }
        #expect(store.state.visitLog.visitDate(of: game) == now)
        await store.send(.visitedButtonTapped) {
            $0.$visitLog.withLock { _ = $0.unmarkVisited(game) }
        }
        #expect(!store.state.isVisited)
    }

    @Test func 소개_영상은_앱_안에서_재생한다() async throws {
        let withVideo = try #require(Catalog.bundled.games.first { $0.youtubeId != nil })
        let store = TestStore(initialState: GameDetailFeature.State(game: withVideo)) {
            GameDetailFeature()
        }
        await store.send(.videoButtonTapped) {
            $0.isPlayingVideo = true
        }
        #expect(store.state.videoURL?.absoluteString.contains("youtube.com/embed/") == true)
    }

    @Test func 탭을_고르면_고른_탭이_바뀐다() async {
        let store = TestStore(initialState: GameDetailFeature.State(game: game)) {
            GameDetailFeature()
        }
        await store.send(.binding(.set(\.selectedTab, .myReview))) {
            $0.selectedTab = .myReview
        }
    }
}
