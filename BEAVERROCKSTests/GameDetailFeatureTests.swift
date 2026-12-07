import ComposableArchitecture
import Foundation
import Testing
@testable import BEAVERROCKS

/// `GameDetailFeature`: 설명 펼치기, 평론 작성 열기와 등록 알림, 지도 요청을 부모에게 알리기, 닫기.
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

    @Test func 평론을_등록하면_토스트를_잠깐_띄운다() async {
        let clock = TestClock()
        var state = GameDetailFeature.State(game: game)
        state.reviewEditor = ReviewEditorFeature.State(game: game)
        let store = TestStore(initialState: state) {
            GameDetailFeature()
        } withDependencies: {
            $0.continuousClock = clock
        }
        let review = Review(gameNo: game.no, score: 90, text: "열 글자가 넘는 평론", tags: [.fun], date: .distantPast)
        await store.send(\.reviewEditor.delegate.submitted, review) {
            $0.toastMessage = "평론을 등록했어요"
        }
        await clock.advance(by: .seconds(2))
        await store.receive(\.toastDismissed) {
            $0.toastMessage = nil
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

    @Test func 방문했어요를_누르면_처음_한_번만_방문을_기록한다() async {
        let now = Date(timeIntervalSinceReferenceDate: 1_000)
        let store = TestStore(initialState: GameDetailFeature.State(game: game)) {
            GameDetailFeature()
        } withDependencies: {
            $0.date.now = now
        }
        await store.send(.visitedButtonTapped) {
            $0.$visitLog.withLock { _ = $0.markVisited(game, at: now) }
        }
        #expect(store.state.isVisited)
        await store.send(.visitedButtonTapped)
        #expect(store.state.visitLog.visitDate(of: game) == now)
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
