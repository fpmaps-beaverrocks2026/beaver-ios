import ComposableArchitecture

/// 나의 기록: 스탬프 북. 여기서 부스를 열어도 방문으로 기록하지 않는다.
@Reducer
struct MyRecordsFeature {
    /// 전체 · 방문 완료 · 방문 전 필터.
    nonisolated enum Filter: CaseIterable, Hashable, Sendable {
        case all, visited, remaining

        var title: String {
            switch self {
            case .all: "전체"
            case .visited: "방문 완료"
            case .remaining: "방문 전"
            }
        }
    }

    @ObservableState
    struct State: Equatable {
        /// 지금 고른 보기.
        var filter = Filter.all
        /// 눌러서 연 부스 상세.
        @Presents var reviewSettings: ReviewSettingsFeature.State?
        @Presents var detail: GameDetailFeature.State?
        /// 방문 기록. 방문이 늘면 화면이 바로 갱신된다.
        @Shared(.visitLog) var visitLog
    }

    enum Action: BindableAction {
        case binding(BindingAction<State>)
        /// 격자의 부스를 눌렀을 때.
        case gameTapped(CatalogGame)
        case detail(PresentationAction<GameDetailFeature.Action>)
        case reviewSettingsTapped
        case reviewSettings(PresentationAction<ReviewSettingsFeature.Action>)
        case delegate(GameDetailFeature.Action.Delegate)
    }

    @Dependency(\.analytics) private var analytics

    var body: some Reducer<State, Action> {
        BindingReducer()
        Reduce { state, action in
            switch action {
            case .binding:
                return .none
            case let .gameTapped(game):
                state.detail = GameDetailFeature.State(game: game)
                analytics.log(.boothView(game, source: .records))
                return .none
            case let .detail(.presented(.delegate(.showOnMapRequested(game)))):
                state.detail = nil
                return .send(.delegate(.showOnMapRequested(game)))
            case .reviewSettingsTapped:
                state.reviewSettings = ReviewSettingsFeature.State()
                return .none
            case .detail, .reviewSettings, .delegate:
                return .none
            }
        }
        .ifLet(\.$detail, action: \.detail) {
            GameDetailFeature()
        }
        .ifLet(\.$reviewSettings, action: \.reviewSettings) {
            ReviewSettingsFeature()
        }
    }
}
