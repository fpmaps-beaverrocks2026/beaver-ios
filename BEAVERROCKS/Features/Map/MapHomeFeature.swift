import ComposableArchitecture
import Foundation

/// 지도 홈. SETEC 실내 지도 위에 검색창이 떠 있다.
///
/// 검색창에 부스 번호 · 게임 · 팀 이름을 입력하면 결과 목록을 보여주고, 고른 부스를 지도에서 강조한다.
/// 다른 탭에서 「지도에서 이 부스 보기」를 고를 때도 같은 방법으로 보여준다.
/// 위쪽 안내 카드를 누르면 부스 상세를 연다. 여기서 연 부스는 방문으로 기록하지 않는다.
@Reducer
struct MapHomeFeature {
    @ObservableState
    struct State: Equatable {
        /// 검색창에 입력한 글자.
        var query = ""
        /// 검색창에 키보드가 올라와 있는지.
        var isSearchFocused = false
        /// 지도에서 보여주는 부스. 강조 표시와 위쪽 안내 카드에 쓴다.
        var focusedGame: CatalogGame?
        /// 같은 부스를 다시 고를 때도 지도 카메라를 옮기기 위한 요청 번호.
        var focusRevision = 0
        /// 안내 카드로 연 부스 상세.
        @Presents var detail: GameDetailFeature.State?
        /// 방문 기록 (검색 결과의 방문 표시).
        @Shared(.visitLog) var visitLog

        /// 강조할 지도 공간(IMDF unit) id. 부스 자리가 아직 카탈로그에 없으면 nil.
        var focusedUnitID: UUID? {
            focusedGame?.unitId.flatMap(UUID.init(uuidString:))
        }

        /// 검색 결과. 검색어가 비어 있으면 목록을 띄우지 않는다.
        var searchResults: [CatalogGame] {
            guard !query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return [] }
            return Catalog.bundled.games.searched(query)
        }
    }

    enum Action: BindableAction {
        case binding(BindingAction<State>)
        /// 검색창 바깥(지도)을 눌렀을 때. 키보드를 내린다.
        case mapTapped
        /// 키보드의 「검색」. 첫 번째 결과를 고른다.
        case searchSubmitted
        /// 검색 결과에서 부스를 골랐을 때.
        case searchResultSelected(CatalogGame)
        /// 부모가 보낸다: 이 부스를 지도에서 보여준다.
        case showBooth(CatalogGame)
        /// 안내 카드를 눌렀을 때. 부스 상세를 연다.
        case focusCardTapped
        /// 안내 카드의 닫기. 강조를 끈다.
        case clearFocusButtonTapped
        case detail(PresentationAction<GameDetailFeature.Action>)
    }

    var body: some Reducer<State, Action> {
        BindingReducer()
        Reduce { state, action in
            switch action {
            case .binding:
                return .none

            case .mapTapped:
                state.isSearchFocused = false
                return .none

            case .searchSubmitted:
                guard let first = state.searchResults.first else { return .none }
                return .send(.searchResultSelected(first))

            case let .searchResultSelected(game):
                focus(game, in: &state)
                return .none

            case let .showBooth(game):
                focus(game, in: &state)
                return .none

            case .focusCardTapped:
                guard let game = state.focusedGame else { return .none }
                state.detail = GameDetailFeature.State(game: game)
                return .none

            case .clearFocusButtonTapped:
                state.focusedGame = nil
                return .none

            // 이미 지도 위에 있으므로 상세만 닫고 그 부스로 카메라를 맞춘다.
            case let .detail(.presented(.delegate(.showOnMapRequested(game)))):
                state.detail = nil
                focus(game, in: &state)
                return .none

            case .detail:
                return .none
            }
        }
        .ifLet(\.$detail, action: \.detail) {
            GameDetailFeature()
        }
    }

    /// 검색어를 비우고 키보드를 내린 뒤 해당 부스를 지도에서 강조하고 카메라 이동을 요청한다.
    private func focus(_ game: CatalogGame, in state: inout State) {
        state.query = ""
        state.isSearchFocused = false
        state.focusedGame = game
        state.focusRevision &+= 1
    }
}
