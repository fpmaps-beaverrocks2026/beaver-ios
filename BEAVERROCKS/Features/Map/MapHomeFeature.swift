import ComposableArchitecture
import Foundation

/// 지도 홈. SETEC 실내 지도 위에 검색창이 떠 있다.
/// 다른 탭에서 「지도에서 이 부스 보기」를 고르면 그 부스를 강조하고 그곳으로 지도를 옮긴다.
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

        /// 강조할 지도 공간(IMDF unit) id. 부스 자리가 아직 카탈로그에 없으면 nil.
        var focusedUnitID: UUID? {
            focusedGame?.unitId.flatMap(UUID.init(uuidString:))
        }
    }

    enum Action: BindableAction {
        case binding(BindingAction<State>)
        /// 검색창 바깥(지도)을 눌렀을 때. 키보드를 내린다.
        case mapTapped
        /// 부모가 보낸다: 이 부스를 지도에서 보여준다.
        case showBooth(CatalogGame)
        /// 안내 카드의 닫기. 강조를 끈다.
        case clearFocusButtonTapped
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
            case let .showBooth(game):
                state.isSearchFocused = false
                state.focusedGame = game
                return .none
            case .clearFocusButtonTapped:
                state.focusedGame = nil
                return .none
            }
        }
    }
}
