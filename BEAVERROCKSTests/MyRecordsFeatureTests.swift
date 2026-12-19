import ComposableArchitecture
import Foundation
import Testing
@testable import BEAVERROCKS

/// `MyRecordsFeature`: 기록에서 부스를 열어도 방문으로 기록하지 않는다.
@MainActor
@Suite("나의 기록")
struct MyRecordsFeatureTests {
    @Test func 부스를_누르면_상세를_열고_방문은_기록하지_않는다() async {
        let game = Catalog.bundled.games[2]
        let store = TestStore(initialState: MyRecordsFeature.State()) {
            MyRecordsFeature()
        }
        await store.send(.gameTapped(game)) {
            $0.detail = GameDetailFeature.State(game: game)
        }
        #expect(!store.state.visitLog.isVisited(game))
    }

    @Test func 상세의_지도에서_보기는_상세를_닫고_부모에게_알린다() async {
        let game = Catalog.bundled.games[2]
        var state = MyRecordsFeature.State()
        state.detail = GameDetailFeature.State(game: game)
        let store = TestStore(initialState: state) {
            MyRecordsFeature()
        }
        await store.send(\.detail.showOnMapButtonTapped)
        await store.receive(\.detail.delegate.showOnMapRequested) {
            $0.detail = nil
        }
        await store.receive(\.delegate.showOnMapRequested)
    }
}
