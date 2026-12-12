import ComposableArchitecture

@Reducer
struct ReviewSettingsFeature {
    @ObservableState
    struct State: Equatable {
        @Shared(.reviews) var reviews
        @Shared(.blockedReviewAuthors) var blockedAuthors
        @Shared(.reviewDeletionPending) var deletionPending
        @Shared(.reviewFeedRevision) var revision
        @Presents var notice: AlertState<Action.Notice>?
        var hasAccount = false
        var isDeleting = false
    }

    enum Action {
        case appeared
        case accountStatusLoaded(Bool)
        case unblockAuthor(String)
        case deleteConfirmed
        case deletionFinished(DeletionResult)
        case notice(PresentationAction<Notice>)

        @CasePathable
        enum Notice: Equatable {}
    }

    enum DeletionResult: Equatable {
        case completed, needsSupport, failed
    }

    @Dependency(\.reviewClient) var reviewClient

    var body: some Reducer<State, Action> {
        Reduce { state, action in
            switch action {
            case .appeared:
                return .run { send in
                    let hasAccount = await reviewClient.hasAnonymousAccount()
                    await send(.accountStatusLoaded(hasAccount))
                }

            case let .accountStatusLoaded(hasAccount):
                state.hasAccount = hasAccount
                return .none

            case let .unblockAuthor(id):
                state.$blockedAuthors.withLock { _ = $0.remove(id: id) }
                return .none

            case .deleteConfirmed:
                guard state.hasAccount || state.deletionPending, !state.isDeleting else { return .none }
                state.isDeleting = true
                state.$deletionPending.withLock { $0 = true }
                return .run { send in
                    do {
                        try await reviewClient.deleteAnonymousAccount()
                        await send(.deletionFinished(.completed))
                    } catch ReviewAccountDeletionError.requiresRecentLogin {
                        await send(.deletionFinished(.needsSupport))
                    } catch {
                        await send(.deletionFinished(.failed))
                    }
                }

            case let .deletionFinished(result):
                state.isDeleting = false
                if result == .completed {
                    state.hasAccount = false
                    state.$reviews.withLock { $0.removeAll() }
                    state.$blockedAuthors.withLock { $0.removeAll() }
                    state.$deletionPending.withLock { $0 = false }
                    state.$revision.withLock { $0 += 1 }
                }
                let message = switch result {
                case .completed: "지도와 부스 검색은 계속 이용할 수 있어요."
                case .needsSupport: "공개 평론을 삭제했어요. 익명 계정 삭제를 마치려면 평론 운영팀에 문의해 주세요."
                case .failed: "인터넷 연결을 확인한 뒤 다시 시도해 주세요."
                }
                state.notice = AlertState {
                    TextState(result == .completed ? "익명 계정과 평론을 삭제했어요" : "계정 삭제를 마치지 못했어요")
                } actions: {
                    ButtonState(role: .cancel) { TextState("확인") }
                } message: {
                    TextState(message)
                }
                return .none

            case .notice:
                return .none
            }
        }
        .ifLet(\.$notice, action: \.notice)
    }
}
