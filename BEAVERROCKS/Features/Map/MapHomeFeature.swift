import ComposableArchitecture

/// 지도 홈. SETEC 실내 지도 위에 검색창이 떠 있다.
@Reducer
struct MapHomeFeature {
    @ObservableState
    struct State: Equatable {
        /// 검색창에 입력한 글자.
        var query = ""
        /// 검색창에 키보드가 올라와 있는지.
        var isSearchFocused = false
    }

    enum Action: BindableAction {
        case binding(BindingAction<State>)
        /// 검색창 바깥(지도)을 눌렀을 때. 키보드를 내린다.
        case mapTapped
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
            }
        }
    }
}
