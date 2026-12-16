import ComposableArchitecture
import CoreGraphics
import Foundation
import Testing
@testable import BEAVERROCKS

/// `ScanFeature`: 카메라 세션 시작 조건, 추적 → 버튼 확정 → 방문 기록, 후보 선택, 다시 찍기.
/// 카메라 Client는 정해 둔 사건을 흘려보내는 가짜로 바꾼다.
@MainActor
@Suite("간판 스캔")
struct ScanFeatureTests {
    let games = Catalog.bundled.games
    let now = Date(timeIntervalSinceReferenceDate: 1_000)

    private func sign(_ number: Int, y: Double = 0.2) -> TrackedSign {
        TrackedSign(game: games[number - 1], box: CGRect(x: 0.1, y: y, width: 0.5, height: 0.1))
    }

    /// `events`가 주어진 사건을 보내고 끝나는 가짜 카메라. 멈춤 요청은 `paused`에 남긴다.
    private func makeStore(
        initialState: ScanFeature.State? = nil,
        events: [ScanEvent] = [],
        paused: LockIsolated<[Bool]> = LockIsolated([]),
        restarts: LockIsolated<Int> = LockIsolated(0),
        torch: LockIsolated<[Bool]> = LockIsolated([]),
        analytics: AnalyticsClient = .testValue
    ) -> TestStoreOf<ScanFeature> {
        TestStore(initialState: initialState ?? ScanFeature.State()) {
            ScanFeature()
        } withDependencies: {
            $0.date.now = now
            $0.analytics = analytics
            $0.cameraScanClient.hasCamera = { true }
            $0.cameraScanClient.events = {
                AsyncStream { continuation in
                    events.forEach { continuation.yield($0) }
                    continuation.finish()
                }
            }
            $0.cameraScanClient.setPaused = { isPaused in paused.withValue { $0.append(isPaused) } }
            $0.cameraScanClient.restart = { restarts.withValue { $0 += 1 } }
            $0.cameraScanClient.setTorch = { isOn in torch.withValue { $0.append(isOn) } }
        }
    }

    @Test func 카메라_권한이_거부되면_권한_안내_단계로_바뀐다() async {
        let store = makeStore(events: [.accessDenied])
        await store.send(.onAppear) {
            $0.isOnScreen = true
            $0.isRunning = true
        }
        await store.receive(\.scanEvent) {
            $0.phase = .cameraDenied
            $0.isRunning = false
        }
    }

    @Test func 카메라가_없으면_카메라_없음_단계를_보여준다() async {
        let store = TestStore(initialState: ScanFeature.State()) {
            ScanFeature()
        } withDependencies: {
            $0.cameraScanClient.hasCamera = { false }
        }
        await store.send(.onAppear) {
            $0.isOnScreen = true
            $0.phase = .cameraUnavailable
        }
    }

    @Test func 다른_탭에_있을_때_앱이_다시_켜져도_카메라를_켜지_않는다() async {
        let store = makeStore()
        await store.send(.sceneBecameActive)
    }

    @Test func 단독_간판을_확정하면_방문을_기록하고_내_평론을_연다() async throws {
        let paused = LockIsolated<[Bool]>([])
        let restarts = LockIsolated(0)
        let tracked = SignTracker.Update(lines: ["모듈 버서크"], matchPercents: [25: 100], signs: [sign(25)])
        let store = makeStore(events: [.started, .frame(tracked)], paused: paused, restarts: restarts)

        await store.send(.onAppear) {
            $0.isOnScreen = true
            $0.isRunning = true
        }
        await store.receive(\.scanEvent) { $0.phase = .scanning }
        await store.receive(\.scanEvent) {
            $0.ocrLines = ["모듈 버서크"]
            $0.matchPercents = [25: 100]
            $0.signs = [sign(25)]
        }
        #expect(store.state.soloGame?.no == 25)

        let game = games[24]
        await store.send(.confirmBoothButtonTapped) {
            $0.phase = .recognized(game)
            $0.didFindBooth = true
            $0.$visitLog.withLock { _ = $0.markVisited(game, at: now) }
            var detail = GameDetailFeature.State(game: game, matchPercent: 100)
            detail.selectedTab = .myReview
            $0.detail = detail
        }
        #expect(store.state.visitLog.visitDate(of: game) == now)

        // 확정한 뒤에 들어온 프레임은 결과를 바꾸지 않는다.
        await store.send(.scanEvent(.frame(SignTracker.Update())))

        await store.send(.detail(.dismiss)) {
            $0.detail = nil
        }
        await store.receive(\.restartButtonTapped) {
            $0.phase = .scanning
            $0.signs = []
            $0.ocrLines = []
        }
        #expect(restarts.value == 1)
        #expect(paused.value == [false, true, false])
    }

    @Test func 여러_게임의_간판이_함께_잡히면_버튼으로_확정하지_않는다() async {
        var state = ScanFeature.State()
        state.phase = .scanning
        state.signs = [sign(25), sign(4, y: 0.7)]
        let store = makeStore(initialState: state)
        #expect(store.state.soloGame == nil)
        await store.send(.confirmBoothButtonTapped)
    }

    @Test func 후보를_고르면_방문을_기록하고_상세를_연다() async {
        let game = games[6]
        var state = ScanFeature.State()
        state.phase = .candidates([game])
        let paused = LockIsolated<[Bool]>([])
        let recorder = AnalyticsRecorder()
        let store = makeStore(initialState: state, paused: paused, analytics: recorder.client)

        await store.send(.candidateSelected(game)) {
            $0.$visitLog.withLock { _ = $0.markVisited(game, at: now) }
            $0.phase = .recognized(game)
            $0.didFindBooth = true
            var detail = GameDetailFeature.State(game: game)
            detail.selectedTab = .myReview
            $0.detail = detail
        }
        // 상세가 떠 있는 동안 프레임 분석을 멈춘다.
        #expect(paused.value == [true])
        #expect(recorder.events == [
            .scanSuccess(boothCode: game.displayBooth),
            .boothView(game, source: .scan),
        ])
    }

    @Test func 목록에서_고르면_방문을_기록하지_않고_상세를_연다() async {
        let game = games[24]
        var state = ScanFeature.State()
        state.isSearchPresented = true
        let store = makeStore(initialState: state)

        await store.send(.searchResultSelected(game)) {
            $0.isSearchPresented = false
            $0.didFindBooth = true
            $0.detail = GameDetailFeature.State(game: game)
        }
        #expect(!store.state.visitLog.isVisited(game))
    }

    @Test func 애매함이_이어지면_후보를_보여주고_만료되면_스캔으로_돌아간다() async {
        var state = ScanFeature.State()
        state.phase = .scanning
        let store = makeStore(initialState: state)
        let candidate = games[6]

        await store.send(.scanEvent(.frame(SignTracker.Update(candidates: [candidate])))) {
            $0.phase = .candidates([candidate])
        }
        await store.send(.scanEvent(.frame(SignTracker.Update(candidatesExpired: true)))) {
            $0.phase = .scanning
        }
    }

    @Test func 백그라운드로_갔다가_돌아와도_확정한_부스_결과는_유지된다() async {
        let paused = LockIsolated<[Bool]>([])
        let torch = LockIsolated<[Bool]>([])
        let tracked = SignTracker.Update(lines: ["모듈 버서크"], matchPercents: [25: 100], signs: [sign(25)])
        let store = makeStore(events: [.started, .frame(tracked)], paused: paused, torch: torch)
        let game = games[24]

        await store.send(.onAppear) {
            $0.isOnScreen = true
            $0.isRunning = true
        }
        await store.receive(\.scanEvent) { $0.phase = .scanning }
        await store.receive(\.scanEvent) {
            $0.ocrLines = ["모듈 버서크"]
            $0.matchPercents = [25: 100]
            $0.signs = [sign(25)]
        }
        await store.send(.torchButtonTapped) { $0.isTorchOn = true }
        await store.send(.confirmBoothButtonTapped) {
            $0.phase = .recognized(game)
            $0.didFindBooth = true
            $0.$visitLog.withLock { _ = $0.markVisited(game, at: now) }
            var detail = GameDetailFeature.State(game: game, matchPercent: 100)
            detail.selectedTab = .myReview
            $0.detail = detail
        }

        await store.send(.sceneEnteredBackground) {
            $0.isRunning = false
            $0.isTorchOn = false
        }
        await store.send(.sceneBecameActive) {
            $0.isRunning = true
        }
        // 다시 켜진 카메라가 이벤트를 흘려보내도 확정 결과와 간판 박스는 그대로 남는다.
        await store.receive(\.scanEvent)
        await store.receive(\.scanEvent)
        #expect(store.state.phase == .recognized(game))
        #expect(store.state.signs == [sign(25)])
        #expect(paused.value == [false, true, true])
        #expect(torch.value == [true])
    }

    @Test func 화면을_떠나면_플래시와_흔들림_안내를_끄고_세션을_멈춘다() async {
        let torch = LockIsolated<[Bool]>([])
        let store = makeStore(events: [.started, .steadyHint(true)], torch: torch)

        await store.send(.onAppear) {
            $0.isOnScreen = true
            $0.isRunning = true
        }
        await store.receive(\.scanEvent) { $0.phase = .scanning }
        await store.receive(\.scanEvent) { $0.showsSteadyHint = true }
        await store.send(.torchButtonTapped) { $0.isTorchOn = true }

        await store.send(.onDisappear) {
            $0.isOnScreen = false
            $0.isRunning = false
            $0.isTorchOn = false
            $0.showsSteadyHint = false
        }
    }

    @Test func 길찾기_카메라에서_여기서_출발은_방문을_기록하고_출발_부스를_전달한다() async {
        var state = ScanFeature.State(purpose: .routeStart(.boothDetail))
        state.phase = .scanning
        state.signs = [sign(25)]
        let store = makeStore(initialState: state)
        let game = games[24]

        await store.send(.confirmBoothButtonTapped) {
            $0.phase = .recognized(game)
            $0.didFindBooth = true
            $0.$visitLog.withLock { _ = $0.markVisited(game, at: now) }
        }
        await store.receive(\.delegate.startLocated, game)
        #expect(store.state.detail == nil)
    }

    @Test func 길찾기_카메라의_목록에서_고르면_방문_기록_없이_출발_부스를_전달한다() async {
        var state = ScanFeature.State(purpose: .routeStart(.boothDetail))
        state.isSearchPresented = true
        let store = makeStore(initialState: state)
        let game = games[0]

        await store.send(.searchResultSelected(game)) {
            $0.isSearchPresented = false
            $0.didFindBooth = true
        }
        await store.receive(\.delegate.startPickedFromList, game)
        #expect(!store.state.visitLog.isVisited(game))
    }

    @Test func 홈으로_돌아가기는_부모에게_알린다() async {
        let store = makeStore()
        await store.send(.homeButtonTapped)
        await store.receive(\.delegate.homeRequested)
    }
}
