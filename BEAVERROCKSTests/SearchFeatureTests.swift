import ComposableArchitecture
import Foundation
import Testing
@testable import BEAVERROCKS

/// `SearchFeature`: 최근 · 추천 · 결과 단계, 최근 검색어 저장, 필터와 정렬.
@MainActor
@Suite("검색 화면")
struct SearchFeatureTests {
    let game = Catalog.bundled.games[0]

    @Test func 입력하면_추천을_보여주고_검색하면_결과를_보여주며_최근_검색어에_남긴다() async {
        let store = TestStore(initialState: SearchFeature.State()) { SearchFeature() }
        #expect(store.state.phase == .recent)

        await store.send(.binding(.set(\.query, game.titleKo))) {
            $0.query = game.titleKo
        }
        #expect(store.state.phase == .suggestions)
        #expect(store.state.suggestions.first == game.titleKo)

        await store.send(.submitted) {
            $0.submittedQuery = game.titleKo
            $0.isFocused = false
            $0.$recentSearches.withLock { $0 = [game.titleKo] }
        }
        #expect(store.state.phase == .results)
        #expect(store.state.results.first == game)

        // 글자를 고치면 다시 입력 중이다.
        await store.send(.binding(.set(\.query, game.titleKo + "x"))) {
            $0.query = game.titleKo + "x"
        }
        #expect(store.state.phase == .suggestions)
    }

    @Test func 최근_검색어를_누르면_그_검색어로_찾고_맨_앞으로_올리며_X로_지운다() async {
        var state = SearchFeature.State()
        state.$recentSearches.withLock { $0 = ["퍼즐", "호러"] }
        let store = TestStore(initialState: state) { SearchFeature() }

        await store.send(.recentTapped("호러")) {
            $0.query = "호러"
            $0.submittedQuery = "호러"
            $0.isFocused = false
            $0.$recentSearches.withLock { $0 = ["호러", "퍼즐"] }
        }
        #expect(!store.state.results.isEmpty)

        await store.send(.recentRemoved("퍼즐")) {
            $0.$recentSearches.withLock { $0 = ["호러"] }
        }
    }

    @Test func 닫기는_글자가_있으면_지우고_비어_있으면_닫기를_요청한다() async {
        var state = SearchFeature.State()
        state.query = "퍼즐"
        state.submittedQuery = "퍼즐"
        state.isFocused = false
        let store = TestStore(initialState: state) { SearchFeature() }

        await store.send(.clearButtonTapped) {
            $0.query = ""
            $0.submittedQuery = nil
            $0.isFocused = true
        }
        await store.send(.clearButtonTapped)
        await store.receive(\.delegate.close)
    }

    @Test func 결과를_장르로_거르고_정렬을_바꾼다() async throws {
        let store = TestStore(initialState: SearchFeature.State()) { SearchFeature() }
        await store.send(.recentTapped("어드벤처")) {
            $0.query = "어드벤처"
            $0.submittedQuery = "어드벤처"
            $0.isFocused = false
            $0.$recentSearches.withLock { $0 = ["어드벤처"] }
        }
        let all = store.state.results
        #expect(all.count > 1)

        let filter = try #require(store.state.genreOptions.dropFirst().first)
        await store.send(.binding(.set(\.genreFilter, filter))) {
            $0.genreFilter = filter
        }
        guard case let .genre(genre) = filter else { Issue.record("장르 칩이 아님"); return }
        #expect(store.state.results.allSatisfy { $0.genres.contains(genre) })

        await store.send(.binding(.set(\.sort, .boothNumber))) {
            $0.sort = .boothNumber
        }
        #expect(store.state.results.map(\.no) == store.state.results.map(\.no).sorted())
    }

    @Test func 빈_검색어로는_검색하지_않는다() async {
        var state = SearchFeature.State()
        state.query = "   "
        let store = TestStore(initialState: state) { SearchFeature() }
        await store.send(.submitted)
        #expect(store.state.phase == .recent)
    }
}
