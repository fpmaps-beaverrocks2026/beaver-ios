import ComposableArchitecture

@Reducer
struct ReviewTabFeature {
    nonisolated enum Sort: CaseIterable, Hashable, Sendable {
        case latest, highestRated

        var title: String {
            switch self {
            case .latest: "최신순"
            case .highestRated: "평점순"
            }
        }

        @MainActor
        func precedes(_ lhs: PublishedReview, _ rhs: PublishedReview) -> Bool {
            if self == .highestRated, lhs.review.stars != rhs.review.stars {
                return lhs.review.stars > rhs.review.stars
            }
            if lhs.review.date != rhs.review.date {
                return lhs.review.date > rhs.review.date
            }
            return lhs.id > rhs.id
        }
    }

    @ObservableState
    struct State: Equatable {
        var sort = Sort.latest
        var reviewList = ReviewListFeature.State()
        var selectedReviewID: PublishedReview.ID?
        @Presents var boothDetail: GameDetailFeature.State?
        @Presents var editor: ReviewEditorFeature.State?

        var sortedReviews: [PublishedReview] { reviewList.visibleReviews.sorted(by: sort.precedes) }
        var latestReview: PublishedReview? { reviewList.visibleReviews.min(by: Sort.latest.precedes) }

        func ownReview(for game: CatalogGame) -> Review? {
            reviewList.ownReview(for: game.no)
        }
    }

    enum Action: BindableAction {
        case binding(BindingAction<State>)
        case reviewList(ReviewListFeature.Action)
        case boothTapped(CatalogGame)
        case boothDetail(PresentationAction<GameDetailFeature.Action>)
        case writeReviewTapped(CatalogGame)
        case editor(PresentationAction<ReviewEditorFeature.Action>)
    }

    let onShowBooth: @MainActor @Sendable (CatalogGame) -> Void

    @Dependency(\.analytics) private var analytics

    var body: some Reducer<State, Action> {
        BindingReducer()
            .onChange(of: \.sort) { _, sort in
                Reduce { _, _ in
                    analytics.log(.reviewFeedSort(sort == .latest ? .latest : .highestRated))
                    return .none
                }
            }
        Scope(state: \.reviewList, action: \.reviewList) {
            ReviewListFeature()
        }
        Reduce { state, action in
            switch action {
            case let .boothTapped(game):
                state.boothDetail = GameDetailFeature.State(game: game)
                analytics.log(.boothView(game, source: .reviewFeed))
                return .none
            case let .boothDetail(.presented(.delegate(.showOnMapRequested(game)))):
                state.boothDetail = nil
                return .run { _ in await onShowBooth(game) }
            case let .writeReviewTapped(game):
                guard !state.reviewList.isDeletingReview else { return .none }
                let editor = ReviewEditorFeature.State(game: game, existingReview: state.ownReview(for: game))
                state.editor = editor
                analytics.log(.reviewEditorOpen(boothCode: game.displayBooth,
                                                mode: .init(isEditing: editor.isEditing), source: .reviewFeed))
                return .none
            case .editor(.presented(.delegate(.continueExploring))),
                 .editor(.presented(.delegate(.browseReviews))):
                state.editor = nil
                state.selectedReviewID = nil
                return .none
            case .binding, .reviewList, .boothDetail, .editor:
                return .none
            }
        }
        .ifLet(\.$boothDetail, action: \.boothDetail) { GameDetailFeature() }
        .ifLet(\.$editor, action: \.editor) { ReviewEditorFeature() }
    }
}
