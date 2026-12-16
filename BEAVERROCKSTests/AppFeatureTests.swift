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

    @Test func 카메라_탭_상세에서_찾아가기를_한_번_누르면_지도_탭의_길안내가_열린다() async {
        var state = AppFeature.State()
        state.selectedTab = .scan
        state.scan.detail = GameDetailFeature.State(game: game)
        let store = TestStore(initialState: state) { AppFeature() } withDependencies: {
            $0.cameraScanClient = .previewValue
        }

        await store.send(\.scan.detail.showOnMapButtonTapped)
        await store.receive(\.scan.detail.delegate.showOnMapRequested) {
            $0.scan.detail = nil
        }
        await store.receive(\.scan.delegate.showOnMapRequested) { $0.selectedTab = .map }
        await store.receive(\.map.boothDetailRouteRequested) {
            $0.map.selectedMapBooth = game.eventBooth
            $0.map.focusRevision = 1
            $0.map.route = RouteFeature.State(destination: game, entry: .boothDetail)
        }
    }

    @Test func 평론_탭_상세에서_찾아가기를_한_번_누르면_지도_탭의_길안내가_열린다() async throws {
        let requested = LockIsolated<CatalogGame?>(nil)
        var review = ReviewTabFeature.State()
        review.boothDetail = GameDetailFeature.State(game: game)
        let reviewStore = TestStore(initialState: review) {
            ReviewTabFeature(onShowBooth: { game in requested.setValue(game) })
        }
        var state = AppFeature.State()
        state.selectedTab = .review
        let store = TestStore(initialState: state) { AppFeature() }

        await reviewStore.send(\.boothDetail.showOnMapButtonTapped)
        await reviewStore.receive(\.boothDetail.delegate.showOnMapRequested) {
            $0.boothDetail = nil
        }
        await reviewStore.finish()
        await store.send(.findBoothRequested(try #require(requested.value))) { $0.selectedTab = .map }
        await store.receive(\.map.boothDetailRouteRequested) {
            $0.map.selectedMapBooth = game.eventBooth
            $0.map.focusRevision = 1
            $0.map.route = RouteFeature.State(destination: game, entry: .boothDetail)
        }
    }

    @Test func 나의_기록에서_지도_보기를_요청하면_지도_탭의_부스_선택_카드를_띄운다() async {
        var state = AppFeature.State()
        state.selectedTab = .records
        let store = TestStore(initialState: state) { AppFeature() }
        await store.send(.records(.delegate(.showOnMapRequested(game)))) { $0.selectedTab = .map }
        await store.receive(\.map.showBooth) {
            $0.map.selectedMapBooth = game.eventBooth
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
