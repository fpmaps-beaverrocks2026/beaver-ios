import ComposableArchitecture
import CoreGraphics
import Foundation
import UIKit

/// 간판 스캔. 카메라로 부스 간판을 비추면 간판 위치를 추적하고, 간판 하나만 잡혔을 때 부스 카드를 띄운다.
/// 카드의 「여기서 출발」은 지도에서 그 부스를 보여주고, 카드를 누르면 그 부스로 확정한다. 결과는 자동으로 띄우지 않는다.
///
/// 방문 기록 규칙: 카드로 확정하거나 「여기서 출발」을 누르거나 후보를 고르면 방문으로 기록한다.
/// 결과 시트의 「부스 정보 보기」, 목록 검색으로 연 부스는 기록하지 않는다.
@Reducer
struct ScanFeature {
    /// 스캔 단계. 화면은 이 값만 보고 무엇을 그릴지 정한다.
    enum Phase: Equatable {
        /// 카메라를 켜는 중.
        case starting
        /// 간판을 찾는 중 (추적 중인 간판이 있어도 확정 전이면 여기).
        case scanning
        /// 글자가 일부만 읽혀 비슷한 게임 후보(최대 3개)를 보여주는 중.
        case candidates([CatalogGame])
        /// 「간판으로 부스 찾기」로 확정한 게임.
        case recognized(CatalogGame)
        /// 카메라 권한이 없음.
        case cameraDenied
        /// 이 기기에 카메라가 없음 (시뮬레이터).
        case cameraUnavailable
    }

    @ObservableState
    struct State: Equatable {
        /// 지금 스캔 단계.
        var phase = Phase.starting
        /// 뷰파인더에 표시할 간판 제목 위치.
        var signs: [TrackedSign] = []
        /// 마지막으로 읽은 줄 (디버그 표시용).
        var ocrLines: [String] = []
        /// 게임별 마지막 간판 일치도 (0~100). 부스 상세에 보여준다.
        var matchPercents: [Int: Int] = [:]
        /// 폰이 계속 흔들려 「잠깐 멈춰주세요」를 보여줄지.
        var showsSteadyHint = false
        /// 카메라 확대 배율 (1×, 2×, 3×).
        var zoom = 1.0
        /// 플래시가 켜져 있는지. 카메라를 멈추면 꺼진다.
        var isTorchOn = false
        /// 뷰파인더 위에 읽은 글자(디버그)를 보여줄지.
        var showsOCR = false
        /// 스캔 화면이 지금 보이는지. 다른 탭에 있는 동안 앱이 다시 켜져도 카메라를 켜지 않기 위해 쓴다.
        var isOnScreen = false
        /// 카메라 세션이 돌고 있는지.
        var isRunning = false
        /// 「목록에서 찾기」 시트가 떠 있는지.
        var isSearchPresented = false
        /// 열려 있는 부스 상세.
        @Presents var detail: GameDetailFeature.State?
        /// 결과 시트에서 연 평론 작성 화면.
        @Presents var reviewEditor: ReviewEditorFeature.State?
        var reviewBoothToOpen: CatalogGame?
        /// 방문 기록. 간판을 확정하거나 후보를 고르면 여기에 남긴다.
        @Shared(.visitLog) var visitLog

        /// 지금 화면에서 추적 중인 간판의 게임. 같은 게임의 간판(A·B형)이 함께 보이면 하나로 센다.
        var trackedGames: [CatalogGame] {
            var seen = Set<Int>()
            return signs.map(\.game).filter { seen.insert($0.no).inserted }
        }

        /// 간판 하나만 단독으로 잡혀 있을 때 그 게임. 이때만 「간판으로 부스 찾기」가 켜진다.
        var soloGame: CatalogGame? {
            let games = trackedGames
            return games.count == 1 ? games[0] : nil
        }

        /// 아직 결과가 없는 단계 (제목과 주요 버튼을 보여준다).
        var isSearching: Bool {
            phase == .starting || phase == .scanning
        }

        /// 프레임 분석을 멈출지. 확정한 결과나 부스 상세를 보여주는 동안은 새 프레임을 읽지 않는다.
        var isAnalysisPaused: Bool {
            if case .recognized = phase { return true }
            return detail != nil || reviewEditor != nil
        }
    }

    enum Action: BindableAction {
        case binding(BindingAction<State>)
        /// 스캔 화면이 보이기 시작했을 때.
        case onAppear
        /// 스캔 화면이 사라졌을 때 (다른 탭으로 옮김).
        case onDisappear
        /// 앱이 다시 켜졌을 때.
        case sceneBecameActive
        /// 앱이 백그라운드로 갔을 때.
        case sceneEnteredBackground
        /// 카메라 Client가 보낸 사건.
        case scanEvent(ScanEvent)
        /// 「간판으로 부스 찾기」 (잡힌 부스 카드를 눌렀을 때).
        case findBoothButtonTapped
        /// 잡힌 부스 카드의 「여기서 출발」. 방문으로 기록하고 지도에서 그 부스를 보여준다.
        case startHereButtonTapped
        /// 「홈으로 돌아가기」.
        case homeButtonTapped
        /// 다시 스캔 · 다시 찍기.
        case restartButtonTapped
        /// 확대 배율을 골랐을 때.
        case zoomSelected(Double)
        /// 플래시 버튼.
        case torchButtonTapped
        /// 후보 목록에서 한 게임을 골랐을 때.
        case candidateSelected(CatalogGame)
        /// 결과 시트의 「부스 정보 보기」.
        case showRecognizedButtonTapped
        /// 결과 시트의 「이 부스 평론하기」.
        case reviewButtonTapped
        /// 「목록에서 찾기」.
        case searchButtonTapped
        /// 목록 검색에서 게임을 골랐을 때.
        case searchResultSelected(CatalogGame)
        /// 카메라 권한이 없을 때 「설정에서 카메라 허용하기」.
        case openSettingsButtonTapped
        case detail(PresentationAction<GameDetailFeature.Action>)
        case reviewEditor(PresentationAction<ReviewEditorFeature.Action>)
        case reviewEditorCoverDismissed
        case delegate(Delegate)

        /// 부모가 처리할 일.
        @CasePathable
        enum Delegate: Equatable {
            /// 부스 상세의 「부스 찾아가기」, 스캔 카드의 「여기서 출발」.
            case showOnMapRequested(CatalogGame)
            /// 「홈으로 돌아가기」. 지도 탭으로 옮긴다.
            case homeRequested
        }
    }

    nonisolated private enum CancelID {
        case session
    }

    @Dependency(\.cameraScanClient) var camera
    @Dependency(\.date.now) var now
    @Dependency(\.openURL) var openURL

    var body: some Reducer<State, Action> {
        BindingReducer()
        Reduce { state, action in
            switch action {
            case .binding:
                return .none

            case .onAppear:
                state.isOnScreen = true
                return start(&state)

            case .onDisappear:
                state.isOnScreen = false
                return stop(&state)

            case .sceneBecameActive:
                guard state.isOnScreen else { return .none }
                return start(&state)

            case .sceneEnteredBackground:
                return stop(&state)

            case .scanEvent(.accessDenied):
                state.phase = .cameraDenied
                state.isRunning = false
                return .none

            case .scanEvent(.started):
                if case .recognized = state.phase {} else {
                    state.phase = .scanning
                }
                return .none

            case let .scanEvent(.steadyHint(showsHint)):
                state.showsSteadyHint = showsHint
                return .none

            case let .scanEvent(.frame(update)):
                apply(update, to: &state)
                return .none

            case .findBoothButtonTapped:
                guard let game = state.soloGame else { return .none }
                state.signs = state.signs.filter { $0.game.no == game.no }
                state.phase = .recognized(game)
                // 스캔으로 찾은 것이므로 방문으로 기록한다 (상세는 열지 않는다).
                let now = now
                state.$visitLog.withLock { _ = $0.markVisited(game, at: now) }
                return .none

            case .startHereButtonTapped:
                guard let game = state.soloGame else { return .none }
                // 스캔으로 찾은 것이므로 방문으로 기록한다.
                let now = now
                state.$visitLog.withLock { _ = $0.markVisited(game, at: now) }
                return .send(.delegate(.showOnMapRequested(game)))

            case .homeButtonTapped:
                return .send(.delegate(.homeRequested))

            case .restartButtonTapped:
                state.signs = []
                state.ocrLines = []
                if state.isRunning { state.phase = .scanning }
                return .run { [camera] _ in camera.restart() }

            case let .zoomSelected(factor):
                state.zoom = factor
                return .run { [camera] _ in camera.setZoom(factor) }

            case .torchButtonTapped:
                guard state.isRunning else { return .none }
                state.isTorchOn.toggle()
                let isOn = state.isTorchOn
                return .run { [camera] _ in camera.setTorch(isOn) }

            case let .candidateSelected(game):
                // 후보를 고른 것도 스캔으로 찾은 것이므로 방문으로 기록한다.
                let now = now
                state.$visitLog.withLock { _ = $0.markVisited(game, at: now) }
                state.detail = GameDetailFeature.State(game: game, matchPercent: state.matchPercents[game.no])
                return .none

            case .showRecognizedButtonTapped:
                guard case let .recognized(game) = state.phase else { return .none }
                state.detail = GameDetailFeature.State(game: game, matchPercent: state.matchPercents[game.no])
                return .none

            case .reviewButtonTapped:
                guard case let .recognized(game) = state.phase else { return .none }
                state.reviewEditor = ReviewEditorFeature.State(game: game)
                return .none

            case .searchButtonTapped:
                state.isSearchPresented = true
                return .none

            case let .searchResultSelected(game):
                state.isSearchPresented = false
                state.detail = GameDetailFeature.State(game: game)
                return .none

            case .openSettingsButtonTapped:
                guard let url = URL(string: UIApplication.openSettingsURLString) else { return .none }
                return .run { _ in await openURL(url) }

            case let .detail(.presented(.delegate(.showOnMapRequested(game)))):
                state.detail = nil
                return .send(.delegate(.showOnMapRequested(game)))

            case .reviewEditor(.presented(.delegate(.continueExploring))):
                state.reviewEditor = nil
                return .send(.restartButtonTapped)

            case .reviewEditor(.presented(.delegate(.browseReviews))):
                state.reviewBoothToOpen = state.reviewEditor?.game
                state.reviewEditor = nil
                return .none

            case .reviewEditorCoverDismissed:
                guard let game = state.reviewBoothToOpen else { return .none }
                state.reviewBoothToOpen = nil
                state.detail = GameDetailFeature.State(game: game, matchPercent: state.matchPercents[game.no])
                return .none

            case .detail, .reviewEditor, .delegate:
                return .none
            }
        }
        .ifLet(\.$detail, action: \.detail) {
            GameDetailFeature()
        }
        .ifLet(\.$reviewEditor, action: \.reviewEditor) {
            ReviewEditorFeature()
        }
        .onChange(of: \.isAnalysisPaused) { _, isPaused in
            Reduce { _, _ in
                .run { [camera] _ in camera.setPaused(isPaused) }
            }
        }
    }

    /// 카메라 세션을 시작한다. 이미 돌고 있거나 카메라가 없으면 시작하지 않는다.
    private func start(_ state: inout State) -> Effect<Action> {
        guard !state.isRunning else { return .none }
        guard camera.hasCamera() else {
            state.phase = .cameraUnavailable
            return .none
        }
        state.isRunning = true
        if case .recognized = state.phase {} else {
            state.phase = .starting
            state.signs = []
        }
        let isPaused = state.isAnalysisPaused
        return .run { [camera] send in
            camera.setPaused(isPaused)
            for await event in camera.events() {
                await send(.scanEvent(event))
            }
        }
        .cancellable(id: CancelID.session, cancelInFlight: true)
    }

    /// 카메라 세션을 멈춘다 (화면을 떠나거나 앱이 백그라운드로 갈 때).
    private func stop(_ state: inout State) -> Effect<Action> {
        guard state.isRunning else { return .none }
        state.isRunning = false
        state.showsSteadyHint = false
        // 세션을 멈추면 플래시도 꺼진다.
        state.isTorchOn = false
        return .cancel(id: CancelID.session)
    }

    /// 프레임 결과를 반영한다. 확정한 결과는 「다시 찍기」 전까지 유지한다.
    /// - 간판이 보이면 추적 표시만 하고 스캔 단계로 둔다 (결과는 띄우지 않는다).
    /// - 「애매함」이 이어지면 후보를 보여주고, 3초가 지나면 스캔으로 돌아간다.
    private func apply(_ update: SignTracker.Update, to state: inout State) {
        if case .recognized = state.phase { return }
        state.ocrLines = update.lines
        state.matchPercents.merge(update.matchPercents) { _, new in new }
        state.signs = update.signs
        if !update.signs.isEmpty {
            state.phase = .scanning
        } else if let candidates = update.candidates {
            state.phase = .candidates(candidates)
        } else if update.candidatesExpired, case .candidates = state.phase {
            state.phase = .scanning
        }
    }
}
