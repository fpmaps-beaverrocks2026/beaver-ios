import ComposableArchitecture
import Foundation

/// 부스 상세 (모달 시트). 상세 화면은 방문을 기록하지 않는다.
@Reducer
struct GameDetailFeature {
    @ObservableState
    struct State: Equatable {
        /// 보여줄 부스(게임).
        let game: CatalogGame
        /// 카메라 인식으로 열렸으면 그때의 간판 일치도 (0~100, 목록에서 열면 nil).
        var matchPercent: Int?
        /// 긴 설명을 펼쳤는지.
        var showsFullDescription = false
        /// 평론 작성 화면.
        @Presents var reviewEditor: ReviewEditorFeature.State?
        /// 잠깐 띄우는 알림 (평론 등록).
        var toastMessage: String?
        /// 방문 여부 · 방문 순서를 읽는다.
        @Shared(.visitLog) var visitLog
        /// 내가 남긴 평론.
        @Shared(.reviews) var reviews

        init(game: CatalogGame, matchPercent: Int? = nil) {
            self.game = game
            self.matchPercent = matchPercent
        }

        /// 게임 소개 영상 주소. 카탈로그에 YouTube ID가 없으면 nil.
        var videoURL: URL? {
            game.youtubeId.flatMap { URL(string: "https://www.youtube.com/watch?v=\($0)") }
        }

        /// 이 부스에 남긴 내 평론.
        var myReview: Review? { reviews[id: game.no] }
    }

    enum Action {
        case closeButtonTapped
        case descriptionToggleButtonTapped
        case reviewButtonTapped
        case showOnMapButtonTapped
        case videoButtonTapped
        case toastDismissed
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
    @Dependency(\.openURL) var openURL
    @Dependency(\.continuousClock) var clock

    nonisolated private enum CancelID {
        case toast
    }

    var body: some Reducer<State, Action> {
        Reduce { state, action in
            switch action {
            case .closeButtonTapped:
                return .run { _ in await dismiss() }
            case .descriptionToggleButtonTapped:
                state.showsFullDescription.toggle()
                return .none
            case .reviewButtonTapped:
                state.reviewEditor = ReviewEditorFeature.State(game: state.game)
                return .none
            case .showOnMapButtonTapped:
                return .send(.delegate(.showOnMapRequested(state.game)))
            case .videoButtonTapped:
                guard let url = state.videoURL else { return .none }
                return .run { _ in await openURL(url) }
            case .reviewEditor(.presented(.delegate(.submitted))):
                state.toastMessage = "평론을 등록했어요"
                return .run { [clock] send in
                    try await clock.sleep(for: .seconds(2))
                    await send(.toastDismissed)
                }
                .cancellable(id: CancelID.toast, cancelInFlight: true)
            case .toastDismissed:
                state.toastMessage = nil
                return .none
            case .reviewEditor, .delegate:
                return .none
            }
        }
        .ifLet(\.$reviewEditor, action: \.reviewEditor) {
            ReviewEditorFeature()
        }
    }
}
