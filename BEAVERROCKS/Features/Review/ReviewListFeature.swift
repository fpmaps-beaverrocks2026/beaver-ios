import ComposableArchitecture

@Reducer
struct ReviewListFeature {
    @ObservableState
    struct State: Equatable {
        var game: CatalogGame?
        var reviews: IdentifiedArrayOf<PublishedReview> = []
        var nextCursor: ReviewCursor?
        var isLoading = false
        var didLoad = false
        var loadFailed = false
    }

    enum Action {
        case refresh
        case loadMore
        case pageLoaded(ReviewPage, append: Bool)
        case loadFailed
    }

    @Dependency(\.reviewClient) var reviewClient

    nonisolated private enum CancelID: Hashable { case request(Int?) }

    var body: some Reducer<State, Action> {
        Reduce { state, action in
            switch action {
            case .refresh:
                return load(&state, after: nil)

            case .loadMore:
                guard !state.isLoading, let cursor = state.nextCursor else { return .none }
                return load(&state, after: cursor)

            case let .pageLoaded(page, append):
                state.isLoading = false
                state.didLoad = true
                state.nextCursor = page.nextCursor
                if !append { state.reviews.removeAll() }
                for review in page.reviews {
                    state.reviews.updateOrAppend(review)
                }
                return .none

            case .loadFailed:
                state.isLoading = false
                state.loadFailed = true
                return .none
            }
        }
    }

    private func load(_ state: inout State, after cursor: ReviewCursor?) -> Effect<Action> {
        state.isLoading = true
        state.loadFailed = false
        let gameNo = state.game?.no
        return .run { send in
            do {
                let page = try await reviewClient.fetchPage(gameNo, cursor)
                await send(.pageLoaded(page, append: cursor != nil))
            } catch {
                if !Task.isCancelled { await send(.loadFailed) }
            }
        }
        .cancellable(id: CancelID.request(gameNo), cancelInFlight: true)
    }
}
