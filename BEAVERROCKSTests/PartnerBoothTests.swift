import ComposableArchitecture
import Foundation
import Testing
@testable import BEAVERROCKS

/// 파트너 · 스페셜 · 기타 부스(P, S, O 번호): 묶음, 고정 번호, 검색, 칩.
@MainActor
@Suite("파트너 부스")
struct PartnerBoothTests {
    @Test func 배치도의_PSO_칸을_이름이_같은_이웃끼리_묶고_고정_번호를_붙인다() throws {
        let games = PartnerBooth.games
        #expect(games.count == 13)
        #expect(games.allSatisfy { $0.isPartnerBooth })
        #expect(Set(games.map(\.no)).count == games.count)
        #expect(Set(games.map(\.no)).isDisjoint(with: Catalog.bundled.games.map(\.no)))

        let aha = try #require(Catalog.game(1001))
        #expect(aha.titleKo == "아하오호")
        #expect(aha.displayBooth == "P001~P002")
        #expect(aha.eventBooth?.code == "P001")
        #expect(aha.mapUnitID == EventBooth.byCode["P001"]?.unitID)

        let chrono = try #require(Catalog.game(1012))
        #expect(chrono.displayBooth == "P012~P014")
        #expect(Catalog.game(2001)?.titleKo == "좀비고")
        #expect(Catalog.game(2001)?.coreKo == "스페셜 팝업")
        #expect(Catalog.game(3001)?.displayBooth == "O001~O003")
        #expect(Catalog.game(1002) == nil)
        #expect(Catalog.game(Catalog.bundled.games[0].no) == Catalog.bundled.games[0])
    }

    @Test func 지도에서_누른_파트너_칸은_묶음_부스를_연다() throws {
        let booth = try #require(EventBooth.byCode["P013"])
        #expect(booth.game == nil)
        #expect(booth.reviewableGame?.no == 1012)
        let gameBooth = try #require(EventBooth.bundled.first { $0.gameID != nil })
        #expect(gameBooth.reviewableGame == gameBooth.game)
    }

    @Test func 검색하면_파트너_부스도_나온다() {
        var state = SearchFeature.State()
        state.query = "크로노"
        #expect(state.suggestions.map(\.no) == [1012])

        state.submittedQuery = "와콤"
        #expect(state.results.map(\.no) == [1009])

        state.submittedQuery = "P10"
        #expect(state.results.first?.no == 1010)
    }

    @Test func 검색_결과에_파트너_부스가_섞이면_파트너_부스_칩으로_거른다() async {
        var state = SearchFeature.State()
        state.query = "게임"
        state.submittedQuery = state.query
        state.isFocused = false
        let store = TestStore(initialState: state) { SearchFeature() }
        #expect(store.state.matchedGames.contains { $0.isPartnerBooth })
        #expect(store.state.matchedGames.contains { !$0.isPartnerBooth })
        #expect(store.state.genreOptions.prefix(2) == [.all, .partner])

        await store.send(.binding(.set(\.genreFilter, .partner))) {
            $0.genreFilter = .partner
        }
        #expect(!store.state.results.isEmpty)
        #expect(store.state.results.allSatisfy { $0.isPartnerBooth })
    }

    @Test func 지도_시트도_파트너_부스_칩으로_거른다() {
        #expect(MapHomeFeature.BoothFilter.options.prefix(2) == [.all, .partner])
        var state = MapHomeFeature.State()
        state.boothFilter = .partner
        #expect(state.filteredGames.map(\.no) == PartnerBooth.games.map(\.no).sorted())
        state.boothFilter = .all
        #expect(state.filteredGames.count == Catalog.bundled.games.count + PartnerBooth.games.count)
    }

    @Test func 파트너_부스는_방문_도장을_남기지_않는다() async throws {
        let partner = try #require(Catalog.game(1003))
        let store = TestStore(initialState: GameDetailFeature.State(game: partner)) { GameDetailFeature() }
        await store.send(.visitedButtonTapped)
        #expect(!store.state.isVisited)
    }
}
