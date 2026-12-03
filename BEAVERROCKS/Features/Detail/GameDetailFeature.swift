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
        /// 방문 여부 · 방문 순서를 읽는다.
        @Shared(.visitLog) var visitLog

        init(game: CatalogGame, matchPercent: Int? = nil) {
            self.game = game
            self.matchPercent = matchPercent
        }

        /// 게임 소개 영상 주소. 카탈로그에 YouTube ID가 없으면 nil.
        var videoURL: URL? {
            game.youtubeId.flatMap { URL(string: "https://www.youtube.com/watch?v=\($0)") }
        }
    }

    enum Action {
        case closeButtonTapped
        case descriptionToggleButtonTapped
        case reviewButtonTapped
        case showOnMapButtonTapped
        case videoButtonTapped
        case delegate(Delegate)

        /// 부모가 처리할 일.
        @CasePathable
        enum Delegate: Equatable {
            /// 「이 부스 평론하기」.
            case reviewRequested(CatalogGame)
            /// 「지도에서 이 부스 보기」.
            case showOnMapRequested(CatalogGame)
        }
    }

    @Dependency(\.dismiss) var dismiss
    @Dependency(\.openURL) var openURL

    var body: some Reducer<State, Action> {
        Reduce { state, action in
            switch action {
            case .closeButtonTapped:
                return .run { _ in await dismiss() }
            case .descriptionToggleButtonTapped:
                state.showsFullDescription.toggle()
                return .none
            case .reviewButtonTapped:
                return .send(.delegate(.reviewRequested(state.game)))
            case .showOnMapButtonTapped:
                return .send(.delegate(.showOnMapRequested(state.game)))
            case .videoButtonTapped:
                guard let url = state.videoURL else { return .none }
                return .run { _ in await openURL(url) }
            case .delegate:
                return .none
            }
        }
    }
}
