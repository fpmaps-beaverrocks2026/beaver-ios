import ComposableArchitecture

@Reducer
struct ReviewSettingsFeature {
    @ObservableState
    struct State: Equatable {
        @Shared(.blockedReviewAuthors) var blockedAuthors
        @Shared(.appStorage(AnalyticsClient.collectionEnabledKey)) var analyticsCollectionEnabled = true
        @Presents var notice: AlertState<Action.Notice>?
        var isDeleting = false
    }

    enum Action {
        case unblockAuthor(String)
        case analyticsCollectionChanged(Bool)
        case deleteConfirmed
        case deletionFinished(succeeded: Bool)
        case notice(PresentationAction<Notice>)

        @CasePathable
        enum Notice: Equatable {}
    }

    @Dependency(\.reviewClient) var reviewClient
    @Dependency(\.analytics) private var analytics

    var body: some Reducer<State, Action> {
        Reduce { state, action in
            switch action {
            case let .unblockAuthor(id):
                let removed = state.$blockedAuthors.withLock { $0.remove(id: id) }
                if removed != nil { analytics.log(.authorUnblock) }
                return .none

            case let .analyticsCollectionChanged(enabled):
                state.$analyticsCollectionEnabled.withLock { $0 = enabled }
                analytics.setCollectionEnabled(enabled)
                return .none

            case .deleteConfirmed:
                guard !state.isDeleting else { return .none }
                state.isDeleting = true
                return .run { send in
                    do {
                        let count = try await reviewClient.deleteAllReviews()
                        await analytics.log(.reviewDeleteAll(count: count))
                        await send(.deletionFinished(succeeded: true))
                    } catch {
                        await send(.deletionFinished(succeeded: false))
                    }
                }

            case let .deletionFinished(succeeded):
                state.isDeleting = false
                state.notice = AlertState {
                    TextState(succeeded ? "내 평론을 모두 삭제했어요" : "내 평론을 모두 삭제하지 못했어요")
                } actions: {
                    ButtonState(role: .cancel) { TextState("확인") }
                } message: {
                    TextState(succeeded ? "이 기기에서 관리할 수 있는 평론을 정리했어요."
                                        : "잠시 후 다시 시도해 주세요.")
                }
                return .none

            case .notice:
                return .none
            }
        }
        .ifLet(\.$notice, action: \.notice)
    }
}
