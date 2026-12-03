import ComposableArchitecture
import Foundation
import Testing
@testable import BEAVERROCKS

/// `GameDetailFeature`: 설명 펼치기, 평론 · 지도 요청을 부모에게 알리기, 닫기.
@MainActor
@Suite("부스 상세")
struct GameDetailFeatureTests {
    let game = Catalog.bundled.games[0]

    @Test func 평론하기와_지도에서_보기는_부모에게_알린다() async {
        let store = TestStore(initialState: GameDetailFeature.State(game: game)) {
            GameDetailFeature()
        }
        await store.send(.reviewButtonTapped)
        await store.receive(\.delegate.reviewRequested)
        await store.send(.showOnMapButtonTapped)
        await store.receive(\.delegate.showOnMapRequested)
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
