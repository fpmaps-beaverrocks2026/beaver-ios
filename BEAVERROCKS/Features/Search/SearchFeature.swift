import ComposableArchitecture
import Foundation

/// 지도 홈의 검색 화면.
///
/// - 검색어가 비어 있으면 최근 검색어를 보여준다. 누르면 그 검색어로 찾고, ✕로 하나씩 지운다.
/// - 입력하는 동안에는 일치하는 부스를 보여준다. 후보를 누르면 해당 부스 상세를 바로 연다.
/// - 키보드의 「검색」이나 최근 검색어를 누르면 결과 카드를 보여주고 최근 검색어에 남긴다.
///   결과는 장르 칩으로 거르고 정렬 버튼으로 순서를 바꾼다.
/// - 결과 카드를 누르면 부모가 부스 상세를 연다. 상세에서 돌아오면 검색 결과가 그대로 있다.
@Reducer
struct SearchFeature {
    /// 결과 정렬.
    nonisolated enum ResultSort: CaseIterable, Hashable, Sendable {
        case relevance, boothNumber, title

        var title: String {
            switch self {
            case .relevance: "정확도순"
            case .boothNumber: "부스 번호순"
            case .title: "이름순"
            }
        }
    }

    /// 화면에 보여줄 단계.
    nonisolated enum Phase: Equatable, Sendable {
        /// 검색어가 비어 있다: 최근 검색어.
        case recent
        /// 입력 중: 추천 검색어.
        case suggestions
        /// 검색을 확정했다: 결과 카드.
        case results
    }

    @ObservableState
    struct State: Equatable {
        /// 검색창에 입력한 글자.
        var query = ""
        /// 검색창에 키보드가 올라와 있는지. 화면을 열면 바로 입력할 수 있게 true로 시작한다.
        var isFocused = true
        /// 결과를 보여주고 있는 검색어. 검색창 글자를 고치면 다시 입력 중으로 돌아간다.
        var submittedQuery: String?
        /// 결과 장르 필터.
        var genreFilter = MapHomeFeature.BoothFilter.all
        /// 결과 정렬.
        var sort = ResultSort.relevance
        /// 최근 검색어.
        @Shared(.recentSearches) var recentSearches

        var trimmedQuery: String { query.trimmingCharacters(in: .whitespacesAndNewlines) }

        var phase: Phase {
            if trimmedQuery.isEmpty { return .recent }
            return submittedQuery == trimmedQuery ? .results : .suggestions
        }

        /// 입력 중 보여주는 부스 후보.
        var suggestions: [CatalogGame] {
            Array(BoothSearch.games(matching: query, in: Catalog.bundled.games).prefix(8))
        }

        /// 검색어에 맞는 부스 (필터 전, 관련도 순).
        var matchedGames: [CatalogGame] {
            guard let submittedQuery else { return [] }
            return BoothSearch.games(matching: submittedQuery, in: Catalog.bundled.games)
        }

        /// 결과 위 장르 칩: 전체 + 결과에 많은 장르 순 6개. 결과가 한 장르뿐이면 칩을 늘어놓지 않는다.
        var genreOptions: [MapHomeFeature.BoothFilter] {
            let counts = matchedGames.flatMap(\.genres).reduce(into: [String: Int]()) { $0[$1, default: 0] += 1 }
            guard counts.count > 1 else { return [.all] }
            let genres = counts.sorted { ($0.value, $1.key) > ($1.value, $0.key) }.prefix(6).map(\.key)
            return [.all] + genres.map(MapHomeFeature.BoothFilter.genre)
        }

        /// 보여줄 결과 (장르 필터 · 정렬 적용).
        var results: [CatalogGame] {
            let games = switch genreFilter {
            case .all: matchedGames
            case let .genre(genre): matchedGames.filter { $0.genres.contains(genre) }
            }
            switch sort {
            case .relevance: return games
            case .boothNumber: return games.sorted { $0.no < $1.no }
            case .title: return games.sorted { $0.titleKo.localizedStandardCompare($1.titleKo) == .orderedAscending }
            }
        }
    }

    enum Action: BindableAction {
        case binding(BindingAction<State>)
        /// 키보드의 「검색」.
        case submitted
        /// 추천 검색어를 눌렀을 때.
        case suggestionTapped(CatalogGame)
        /// 최근 검색어를 눌렀을 때.
        case recentTapped(String)
        /// 최근 검색어의 ✕.
        case recentRemoved(String)
        /// 검색창 오른쪽 ✕. 글자가 있으면 지우고, 비어 있으면 검색을 닫는다.
        case clearButtonTapped
        /// 결과 카드를 눌렀을 때.
        case resultTapped(CatalogGame)
        case delegate(Delegate)

        @CasePathable
        enum Delegate: Equatable {
            /// 검색을 닫는다.
            case close
            /// 이 부스의 상세를 연다.
            case openBooth(CatalogGame)
        }
    }

    var body: some Reducer<State, Action> {
        BindingReducer()
        Reduce { state, action in
            switch action {
            case .binding:
                return .none

            case .submitted:
                search(state.trimmedQuery, in: &state)
                return .none

            case let .recentTapped(term):
                search(term, in: &state)
                return .none

            case let .suggestionTapped(game):
                state.isFocused = false
                remember(game.titleKo, in: &state)
                return .send(.delegate(.openBooth(game)))

            case let .recentRemoved(term):
                state.$recentSearches.withLock { $0.removeAll { $0 == term } }
                return .none

            case .clearButtonTapped:
                guard state.query.isEmpty else {
                    state.query = ""
                    state.submittedQuery = nil
                    state.isFocused = true
                    return .none
                }
                return .send(.delegate(.close))

            case let .resultTapped(game):
                return .send(.delegate(.openBooth(game)))

            case .delegate:
                return .none
            }
        }
    }

    /// 검색을 확정하고 결과를 보여준다. 빈 검색어는 무시한다.
    private func search(_ term: String, in state: inout State) {
        let trimmed = term.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        state.query = trimmed
        state.submittedQuery = trimmed
        state.isFocused = false
        state.genreFilter = .all
        state.sort = .relevance
        remember(trimmed, in: &state)
    }

    private func remember(_ term: String, in state: inout State) {
        state.$recentSearches.withLock { $0 = RecentSearches.adding(term, to: $0) }
    }
}
