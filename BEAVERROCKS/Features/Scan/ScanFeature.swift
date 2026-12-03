import ComposableArchitecture
import CoreGraphics
import Foundation

/// 간판 스캔. 카메라로 부스 간판을 비추면 간판 위치를 추적하고, 간판 하나만 잡혔을 때
/// 「간판으로 부스 찾기」로 그 부스를 확정한다. 결과는 자동으로 띄우지 않는다.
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
        /// 뷰파인더 위에 읽은 글자(디버그)를 보여줄지.
        var showsOCR = false
        /// 스캔 화면이 지금 보이는지. 다른 탭에 있는 동안 앱이 다시 켜져도 카메라를 켜지 않기 위해 쓴다.
        var isOnScreen = false
        /// 카메라 세션이 돌고 있는지.
        var isRunning = false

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

        /// 프레임 분석을 멈출지. 확정한 결과를 보여주는 동안은 새 프레임을 읽지 않는다.
        var isAnalysisPaused: Bool {
            if case .recognized = phase { true } else { false }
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
        /// 「간판으로 부스 찾기」.
        case findBoothButtonTapped
        /// 다시 스캔 · 다시 찍기.
        case restartButtonTapped
        /// 확대 배율을 골랐을 때.
        case zoomSelected(Double)
    }

    nonisolated private enum CancelID {
        case session
    }

    @Dependency(\.cameraScanClient) var camera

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
                state.phase = .scanning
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
                return .none

            case .restartButtonTapped:
                state.signs = []
                state.ocrLines = []
                if state.isRunning { state.phase = .scanning }
                return .run { [camera] _ in camera.restart() }

            case let .zoomSelected(factor):
                state.zoom = factor
                return .run { [camera] _ in camera.setZoom(factor) }
            }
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
        state.phase = .starting
        state.signs = []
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
