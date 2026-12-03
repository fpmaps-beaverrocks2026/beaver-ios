import ComposableArchitecture
import Foundation
import Testing
@testable import BEAVERROCKS

/// `MapHomeFeature`: 부스 보여주기와 강조 끄기, 지도 공간 id 읽기.
@MainActor
@Suite("지도 홈")
struct MapHomeFeatureTests {
    let game = Catalog.bundled.games[0]

    @Test func 부스를_보여주면_키보드를_내리고_강조하며_닫기로_끈다() async {
        var state = MapHomeFeature.State()
        state.isSearchFocused = true
        let store = TestStore(initialState: state) { MapHomeFeature() }
        await store.send(.showBooth(game)) {
            $0.isSearchFocused = false
            $0.focusedGame = game
        }
        await store.send(.clearFocusButtonTapped) {
            $0.focusedGame = nil
        }
    }

    @Test func 부스_자리가_있을_때만_지도_공간_id를_만든다() {
        var state = MapHomeFeature.State()
        state.focusedGame = game
        #expect(state.focusedUnitID == nil)

        let unit = UUID()
        var placed = game
        placed.unitId = unit.uuidString
        state.focusedGame = placed
        #expect(state.focusedUnitID == unit)

        placed.unitId = "잘못된 id"
        state.focusedGame = placed
        #expect(state.focusedUnitID == nil)
    }
}
