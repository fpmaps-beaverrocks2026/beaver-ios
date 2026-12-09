import ComposableArchitecture
import Foundation
import Testing
@testable import BEAVERROCKS

/// `MapHomeFeature`: 게임 검색, 부스 보여주기와 강조 끄기, 안내 카드로 상세 열기, 지도 공간 id 읽기.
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
            $0.focusRevision = 1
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

    @Test func 검색어가_비어_있으면_결과를_띄우지_않는다() {
        var state = MapHomeFeature.State()
        state.query = "   "
        #expect(state.searchResults.isEmpty)
        state.query = "\(game.no)"
        #expect(state.searchResults == [game])
    }

    @Test func 검색_결과를_고르면_검색을_닫고_그_부스를_강조하되_방문으로_기록하지_않는다() async {
        var state = MapHomeFeature.State()
        state.query = game.titleKo
        state.isSearchFocused = true
        let store = TestStore(initialState: state) { MapHomeFeature() }
        await store.send(.searchSubmitted)
        await store.receive(\.searchResultSelected) {
            $0.query = ""
            $0.isSearchFocused = false
            $0.focusedGame = game
            $0.focusRevision = 1
        }
        #expect(!store.state.visitLog.isVisited(game))
    }

    @Test func 결과가_없을_때_검색을_눌러도_아무_일도_없다() async {
        var state = MapHomeFeature.State()
        state.query = "없는 게임 제목 zzz"
        let store = TestStore(initialState: state) { MapHomeFeature() }
        await store.send(.searchSubmitted)
    }

    @Test func 안내_카드를_누르면_상세를_열고_상세의_부스_찾아가기는_길안내를_연다() async {
        var state = MapHomeFeature.State()
        state.focusedGame = game
        let store = TestStore(initialState: state) { MapHomeFeature() }
        await store.send(.focusCardTapped) {
            $0.detail = GameDetailFeature.State(game: game)
        }
        await store.send(\.detail.showOnMapButtonTapped)
        await store.receive(\.detail.delegate.showOnMapRequested) {
            $0.detail = nil
            $0.focusRevision = 1
            $0.route = RouteFeature.State(destination: game)
        }
        #expect(!store.state.visitLog.isVisited(game))
    }

    @Test func 다른_탭에서_부스를_보여줄_때_남아_있던_검색어를_비우고_같은_부스도_다시_초점을_맞춘다() async {
        var state = MapHomeFeature.State()
        state.query = "경계"
        let store = TestStore(initialState: state) { MapHomeFeature() }

        await store.send(.showBooth(game)) {
            $0.query = ""
            $0.focusedGame = game
            $0.focusRevision = 1
        }
        await store.send(.showBooth(game)) {
            $0.focusRevision = 2
        }
    }

    @Test func 시트의_부스_카드를_누르면_상세를_열고_장르_필터로_목록을_거른다() async throws {
        let store = TestStore(initialState: MapHomeFeature.State()) { MapHomeFeature() }
        await store.send(.boothCardTapped(game)) {
            $0.detail = GameDetailFeature.State(game: game)
        }
        let genre = try #require(game.genres.first)
        await store.send(.binding(.set(\.boothFilter, .genre(genre)))) {
            $0.boothFilter = .genre(genre)
        }
        #expect(store.state.filteredGames.contains(game))
        #expect(store.state.filteredGames.allSatisfy { $0.genres.contains(genre) })
    }

    @Test func 여기서_출발은_추천_길안내를_열고_도착하면_내_평론_상세를_연다() async {
        let destination = Catalog.bundled.games[1]
        let store = TestStore(initialState: MapHomeFeature.State()) { MapHomeFeature() }
        store.dependencies.date = .constant(Date(timeIntervalSince1970: 0))
        await store.send(.startHereTapped(game)) {
            $0.focusedGame = game
            $0.focusRevision = 1
            $0.route = RouteFeature.State(start: game)
        }
        await store.send(\.route.recommendationTapped, destination) {
            $0.route?.destination = destination
        }
        await store.send(\.route.arrivedButtonTapped) {
            $0.$visitLog.withLock { _ = $0.markVisited(destination, at: Date(timeIntervalSince1970: 0)) }
        }
        await store.receive(\.route.delegate.arrived) {
            $0.route = nil
            $0.focusedGame = destination
            $0.focusRevision = 2
            var detail = GameDetailFeature.State(game: destination)
            detail.selectedTab = .myReview
            $0.detail = detail
        }
    }

    @Test func 길안내의_홈으로_돌아가기는_길안내만_닫는다() async {
        var state = MapHomeFeature.State()
        state.route = RouteFeature.State(start: game)
        let store = TestStore(initialState: state) { MapHomeFeature() }
        await store.send(\.route.closeButtonTapped)
        await store.receive(\.route.delegate.close) {
            $0.route = nil
        }
    }
}
