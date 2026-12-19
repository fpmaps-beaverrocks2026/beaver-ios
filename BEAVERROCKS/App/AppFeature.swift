import ComposableArchitecture

/// 앱 루트. 지금 선택된 탭을 들고 있고, 각 탭 기능을 자식으로 둔다.
@Reducer
struct AppFeature {
    /// 탭 식별자. 평론 탭의 「간판 찍으러 가기」처럼 코드에서 탭을 바꿀 때도 쓴다.
    enum Tab: Hashable {
        case map, review, records, scan
    }

    @ObservableState
    struct State: Equatable {
        /// 지금 선택된 탭. 앱을 켜면 지도부터 보여준다.
        var selectedTab = Tab.map
        /// 지도 홈.
        var map = MapHomeFeature.State()
        /// 간판 스캔. 카메라 세션과 매처 색인은 앱이 살아 있는 동안 하나만 쓴다.
        var scan = ScanFeature.State()
        /// 나의 기록.
        var records = MyRecordsFeature.State()
    }

    enum Action {
        /// 탭 바에서 탭을 골랐을 때.
        case tabSelected(Tab)
        case findBoothRequested(CatalogGame)
        case map(MapHomeFeature.Action)
        case scan(ScanFeature.Action)
        case records(MyRecordsFeature.Action)
    }

    var body: some Reducer<State, Action> {
        Scope(state: \.map, action: \.map) {
            MapHomeFeature()
        }
        Scope(state: \.scan, action: \.scan) {
            ScanFeature()
        }
        Scope(state: \.records, action: \.records) {
            MyRecordsFeature()
        }
        Reduce { state, action in
            switch action {
            case let .tabSelected(tab):
                state.selectedTab = tab
                return .none
            case let .findBoothRequested(game),
                 let .scan(.delegate(.showOnMapRequested(game))):
                state.selectedTab = .map
                return .send(.map(.boothDetailRouteRequested(game)))
            case let .records(.delegate(.showOnMapRequested(game))):
                state.selectedTab = .map
                return .send(.map(.showBooth(game)))
            case .scan(.delegate(.homeRequested)):
                state.selectedTab = .map
                return .none
            case .map, .scan, .records:
                return .none
            }
        }
    }
}
