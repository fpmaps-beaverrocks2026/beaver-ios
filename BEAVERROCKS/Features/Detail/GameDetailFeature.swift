import ComposableArchitecture
import Foundation

/// 부스 상세. 대표 카드 · 게임 소개 아래에 「비버들의 평론 · 내 평론 · 게임 안내」 탭을 둔다.
/// 방문은 「방문했어요」 버튼으로만 기록하고, 「방문 완료」를 다시 누르면 취소한다.
@Reducer
struct GameDetailFeature {
    /// 상세 화면 가운데 탭.
    nonisolated enum Tab: CaseIterable, Hashable, Sendable {
        case othersReviews, myReview, gameInfo

        var title: String {
            switch self {
            case .othersReviews: "비버들의 평론"
            case .myReview: "내 평론"
            case .gameInfo: "게임 안내"
            }
        }
    }

    @ObservableState
    struct State: Equatable {
        /// 보여줄 부스(게임).
        let game: CatalogGame
        /// 카메라 인식으로 열렸으면 그때의 간판 일치도 (0~100, 목록에서 열면 nil).
        var matchPercent: Int?
        /// 긴 설명을 펼쳤는지.
        var showsFullDescription = false
        /// 고른 탭.
        var selectedTab = Tab.othersReviews
        /// 다른 비버들이 이 부스에 남긴 평론.
        var reviewList: ReviewListFeature.State
        /// 평론 작성 화면.
        @Presents var reviewEditor: ReviewEditorFeature.State?
        /// 게임 안내 탭에서 소개 영상을 재생 중인지 (썸네일을 누르면 그 자리에서 재생한다).
        var isPlayingVideo = false
        var didLogTrailerPlayback = false
        /// 방문 여부 · 방문 순서를 읽는다.
        @Shared(.visitLog) var visitLog

        init(game: CatalogGame, matchPercent: Int? = nil) {
            self.game = game
            self.matchPercent = matchPercent
            self.reviewList = ReviewListFeature.State(game: game)
        }

        /// 게임 소개 영상을 화면 안에서 재생하는 주소. 카탈로그에 YouTube ID가 없으면 nil.
        var videoURL: URL? {
            game.youtubeId.flatMap {
                URL(string: "https://www.youtube.com/embed/\($0)?playsinline=1&autoplay=1&rel=0&modestbranding=1")
            }
        }

        /// 이 부스에 남긴 내 평론.
        var myReview: Review? { reviewList.ownReview(for: game.no) }
        var isDeletingReview: Bool { reviewList.isDeletingReview }
        var canOpenReviewEditor: Bool { !isDeletingReview && (myReview != nil || !reviewList.isLoading) }

        /// 방문한 부스인지.
        var isVisited: Bool { visitLog.isVisited(game) }
    }

    enum Action: BindableAction {
        case binding(BindingAction<State>)
        case closeButtonTapped
        case descriptionToggleButtonTapped
        case reviewButtonTapped
        case boothReviewsVisible
        case showOnMapButtonTapped
        case videoButtonTapped
        case trailerPlaybackStarted
        /// 「방문했어요」 / 「방문 완료」 (누를 때마다 방문 기록을 켜고 끈다).
        case visitedButtonTapped
        case reviewList(ReviewListFeature.Action)
        case reviewEditor(PresentationAction<ReviewEditorFeature.Action>)
        case delegate(Delegate)

        /// 부모가 처리할 일.
        @CasePathable
        enum Delegate: Equatable {
            /// 「지도에서 이 부스 보기」.
            case showOnMapRequested(CatalogGame)
        }
    }

    @Dependency(\.dismiss) var dismiss
    @Dependency(\.date.now) var now
    @Dependency(\.analytics) private var analytics

    var body: some Reducer<State, Action> {
        BindingReducer()
        Scope(state: \.reviewList, action: \.reviewList) {
            ReviewListFeature()
        }
        Reduce { state, action in
            switch action {
            case .binding, .reviewList:
                return .none
            case .visitedButtonTapped:
                guard !state.game.isPartnerBooth else { return .none }
                let now = now
                let game = state.game
                let visited = state.$visitLog.withLock { log in
                    if log.isVisited(game) {
                        log.unmarkVisited(game)
                        return false
                    }
                    return log.markVisited(game, at: now)
                }
                analytics.log(.boothVisited(boothCode: game.displayBooth, visited: visited))
                return .none
            case .closeButtonTapped:
                return .run { _ in await dismiss() }
            case .descriptionToggleButtonTapped:
                state.showsFullDescription.toggle()
                return .none
            case .reviewButtonTapped:
                guard state.canOpenReviewEditor else { return .none }
                let editor = ReviewEditorFeature.State(game: state.game, existingReview: state.myReview)
                state.reviewEditor = editor
                analytics.log(.reviewEditorOpen(boothCode: state.game.displayBooth,
                                                mode: .init(isEditing: editor.isEditing), source: .boothDetail))
                return .none
            case .boothReviewsVisible:
                guard !state.reviewList.isLoading,
                      state.selectedTab == .othersReviews
                        || (state.selectedTab == .myReview && !state.reviewList.didLoad && state.myReview == nil)
                else { return .none }
                return .send(.reviewList(.refresh))
            case .showOnMapButtonTapped:
                return .send(.delegate(.showOnMapRequested(state.game)))
            case .videoButtonTapped:
                guard state.videoURL != nil else { return .none }
                state.isPlayingVideo = true
                return .none
            case .trailerPlaybackStarted:
                guard state.isPlayingVideo, !state.didLogTrailerPlayback else { return .none }
                state.didLogTrailerPlayback = true
                analytics.log(.trailerPlay(gameNo: state.game.no))
                return .none
            case .reviewEditor(.presented(.delegate(.continueExploring))):
                state.reviewEditor = nil
                state.selectedTab = .myReview
                return .none
            case .reviewEditor(.presented(.delegate(.browseReviews))):
                state.reviewEditor = nil
                state.selectedTab = .othersReviews
                return .send(.reviewList(.refresh))
            case .reviewEditor, .delegate:
                return .none
            }
        }
        .ifLet(\.$reviewEditor, action: \.reviewEditor) {
            ReviewEditorFeature()
        }
    }
}
