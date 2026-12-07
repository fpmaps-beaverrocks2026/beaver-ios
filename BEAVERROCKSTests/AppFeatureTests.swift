import ComposableArchitecture
import Foundation
import Testing
@testable import BEAVERROCKS

/// `AppFeature`: 탭 고르기와 「지도에서 이 부스 보기」로 지도 탭 옮기기.
@MainActor
@Suite("앱 루트")
struct AppFeatureTests {
    let game = Catalog.bundled.games[0]

    @Test func 탭을_고르면_그_탭으로_바뀐다() async {
        let store = TestStore(initialState: AppFeature.State()) { AppFeature() }
        await store.send(.tabSelected(.records)) { $0.selectedTab = .records }
    }

    @Test func 스캔_탭에서_지도_보기를_요청하면_지도_탭에서_그_부스를_보여준다() async {
        var state = AppFeature.State()
        state.selectedTab = .scan
        let store = TestStore(initialState: state) { AppFeature() }
        await store.send(.scan(.delegate(.showOnMapRequested(game)))) { $0.selectedTab = .map }
        await store.receive(\.map.showBooth) {
            $0.map.focusedGame = game
            $0.map.focusRevision = 1
        }
    }

    @Test func 나의_기록에서_지도_보기를_요청해도_지도_탭으로_옮긴다() async {
        var state = AppFeature.State()
        state.selectedTab = .records
        let store = TestStore(initialState: state) { AppFeature() }
        await store.send(.records(.delegate(.showOnMapRequested(game)))) { $0.selectedTab = .map }
        await store.receive(\.map.showBooth) {
            $0.map.focusedGame = game
            $0.map.focusRevision = 1
        }
    }

    @Test func 스캔에서_홈으로_돌아가면_지도_탭으로_옮긴다() async {
        var state = AppFeature.State()
        state.selectedTab = .scan
        let store = TestStore(initialState: state) { AppFeature() }
        await store.send(.scan(.delegate(.homeRequested))) { $0.selectedTab = .map }
    }
}
