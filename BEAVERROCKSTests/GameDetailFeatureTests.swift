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
}
