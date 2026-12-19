import ComposableArchitecture
import CoreGraphics
import Foundation

/// 카메라 스캔 세션이 Reducer로 보내는 사건.
nonisolated enum ScanEvent: Equatable, Sendable {
    /// 카메라 권한이 없다. 스트림은 여기서 끝난다.
    case accessDenied
    /// 카메라를 켜고 프레임을 읽기 시작했다.
    case started
    /// 프레임 하나를 분석한 결과 (직전과 같으면 보내지 않는다).
    case frame(SignTracker.Update)
    /// 「잠깐 멈춰주세요」 안내를 보여줄지 (폰이 계속 흔들리는 중).
    case steadyHint(Bool)
}

/// 후면 카메라 · 움직임 감지 · Vision OCR · 간판 추적을 묶은 의존성.
///
/// 매 프레임의 OCR과 추적 계산(`SignTracker`)은 여기서 하고, Reducer에는 결과(`ScanEvent`)만 보낸다.
/// 카메라 미리보기는 같은 세션(`CameraService.shared.session`)을 그린다.
@DependencyClient
nonisolated struct CameraScanClient: Sendable {
    /// 이 기기에 카메라가 있는지 (시뮬레이터는 false).
    var hasCamera: @Sendable () -> Bool = { false }
    /// 권한을 확인하고 카메라를 켠 뒤 사건을 흘려보낸다. 구독을 끝내면(작업 취소) 카메라를 끈다.
    var events: @Sendable () -> AsyncStream<ScanEvent> = { .finished }
    /// 프레임 분석을 잠시 멈추거나 다시 한다 (결과 시트 · 부스 상세가 떠 있는 동안).
    var setPaused: @Sendable (_ isPaused: Bool) -> Void
    /// 다시 스캔: 추적 기록과 재시도 제한을 처음 상태로 돌린다.
    var restart: @Sendable () -> Void
    /// 화면 기준 확대 배율 (1×, 2×, 3×).
    var setZoom: @Sendable (_ factor: Double) -> Void
    /// 플래시(손전등)를 켜고 끈다.
    var setTorch: @Sendable (_ isOn: Bool) -> Void
}

extension CameraScanClient: DependencyKey {
    /// 실행기(`CameraScanEngine.shared`)는 매처 색인을 만드느라 느리므로 의존성을 읽을 때 만들지 않고,
    /// 실제로 쓸 때(대부분 메인 스레드 밖) 꺼낸다. 앱을 켤 때 `CameraScanEngine.prewarm()`이 미리 만든다.
    static var liveValue: CameraScanClient {
        CameraScanClient(
            hasCamera: { CameraService.hasCamera },
            events: { CameraScanEngine.shared.events() },
            setPaused: { CameraScanEngine.shared.setPaused($0) },
            restart: { CameraScanEngine.shared.restart() },
            setZoom: { CameraService.shared.setZoom(CGFloat($0)) },
            setTorch: { CameraService.shared.setTorch($0) }
        )
    }

    /// 미리보기: 카메라가 없는 기기처럼 동작한다.
    static let previewValue = CameraScanClient(
        hasCamera: { false },
        events: { .finished },
        setPaused: { _ in },
        restart: {},
        setZoom: { _ in },
        setTorch: { _ in }
    )
}

extension DependencyValues {
    var cameraScanClient: CameraScanClient {
        get { self[CameraScanClient.self] }
        set { self[CameraScanClient.self] = newValue }
    }
}

/// 실제 카메라 프레임을 받아 OCR · 매칭 · 추적을 돌리는 실행기.
/// 프레임 작업(백그라운드)과 Reducer 쪽 호출이 함께 상태를 만지므로 잠금으로 보호한다.
nonisolated final class CameraScanEngine: @unchecked Sendable {
    /// 매처 색인을 앱이 살아 있는 동안 한 번만 만든다.
    static let shared = CameraScanEngine(catalog: .bundled)

    /// 앱을 켤 때 메인 스레드 밖에서 매처 색인 · 카메라 장치 조회 · 세션 설정을 미리 해 둔다.
    /// 스캔 탭을 처음 열 때 이 작업들이 메인 스레드에서 돌며 화면이 멈추던 것을 막는다.
    static func prewarm() {
        Task.detached(priority: .utility) {
            _ = CameraService.hasCamera
            _ = CameraScanEngine.shared
            CameraService.shared.prewarm()
        }
    }

    /// 후면 카메라. 미리보기와 같은 세션을 쓴다.
    let camera = CameraService.shared
    /// 흔들리는 동안 프레임을 건너뛴다.
    private let motion = MotionMonitor()
    /// 프레임 하나를 OCR · 매칭한다.
    private let pipeline: RecognitionPipeline

    /// 프레임 사이에 이어지는 상태.
    private struct State {
        var isPaused = false
        /// 재시도(선명화 · 확대 · 중국어)가 너무 잦지 않게 막는다.
        var retryGate = RetryGate()
        /// 마지막으로 OCR을 돌린 시각.
        var lastAnalysisAt = Date.distantPast
        /// 여러 프레임 결과를 모아 화면의 간판을 정한다.
        var tracker: SignTracker
        /// 마지막으로 보낸 결과. 같으면 다시 보내지 않는다.
        var lastUpdate: SignTracker.Update?
    }

    private let state: LockIsolated<State>
    /// 직전 스캔 세션 작업. 새 세션을 열기 전에 이전 세션의 종료 정리가 끝나기를 기다린다.
    private let runningTask = LockIsolated<Task<Void, Never>?>(nil)

    init(catalog: Catalog) {
        var pipeline = RecognitionPipeline(catalog: catalog)
        // 뷰파인더는 세로 9:16 프레임의 가운데 정사각형만 보여준다. 보이는 부분만 읽는다.
        let size = CameraService.portraitFrameSize
        let visibleHeight = size.width / size.height
        let visible = CGRect(x: 0, y: (1 - visibleHeight) / 2, width: 1, height: visibleHeight)
        pipeline.configureRecognizers { $0.regionOfInterest = visible }
        self.pipeline = pipeline
        let tracker = SignTracker(matcher: pipeline.matcher, candidateScore: catalog.matching.candidateScore)
        self.state = LockIsolated(State(tracker: tracker))
    }

    /// 권한을 확인하고 카메라를 켠 뒤 프레임마다 분석 결과를 보낸다. 구독을 끝내면 카메라를 끈다.
    func events() -> AsyncStream<ScanEvent> {
        AsyncStream { continuation in
            let task = runningTask.withValue { current -> Task<Void, Never> in
                let previous = current
                previous?.cancel()
                let next = Task {
                    _ = await previous?.value
                    guard !Task.isCancelled else {
                        continuation.finish()
                        return
                    }
                    await self.run(continuation)
                    continuation.finish()
                }
                current = next
                return next
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    func setPaused(_ isPaused: Bool) {
        state.withValue { $0.isPaused = isPaused }
    }

    func restart() {
        state.withValue { state in
            state.tracker.reset()
            state.retryGate.reset()
            state.lastUpdate = nil
        }
    }

    private func run(_ continuation: AsyncStream<ScanEvent>.Continuation) async {
        guard await CameraService.requestAccess() else {
            continuation.yield(.accessDenied)
            return
        }
        let frames = camera.makeFrameStream()
        camera.start()
        motion.start { continuation.yield(.steadyHint($0)) }
        defer {
            camera.stop()
            motion.stop()
        }
        restart()
        continuation.yield(.started)

        for await frame in frames {
            if Task.isCancelled { break }
            let now = Date.now
            // 멈춘 동안이나 폰이 빠르게 움직이는 중(번진 프레임)이면 읽지 않는다.
            // OCR은 비싸므로 기기가 뜨거워지면 간격을 늘리고, 재시도는 못 찾는 동안 1초에 한 번만 한다.
            let isMoving = motion.isMoving
            let allowRetry: Bool? = state.withValue { state in
                guard !state.isPaused, !isMoving,
                      now.timeIntervalSince(state.lastAnalysisAt) >= Self.thermalInterval()
                else { return nil }
                state.lastAnalysisAt = now
                return state.retryGate.shouldAllowRetry(at: now)
            }
            guard let allowRetry,
                  let analysis = try? await pipeline.analyze(frame, orientation: .right, allowRetry: allowRetry),
                  !Task.isCancelled
            else { continue }

            let update: SignTracker.Update? = state.withValue { state in
                guard !state.isPaused else { return nil }
                state.retryGate.recordRetry(executedRetries: analysis.executedRetries, at: now)
                let update = state.tracker.apply(analysis, at: now)
                // 간판을 찾은 동안에는 재시도를 하지 않는다.
                if !update.signs.isEmpty { state.retryGate.markResolved() }
                guard update != state.lastUpdate else { return nil }
                state.lastUpdate = update
                return update
            }
            if let update { continuation.yield(.frame(update)) }
        }
    }

    /// 열 상태에 따른 OCR 최소 간격 (초).
    static func thermalInterval() -> TimeInterval {
        switch ProcessInfo.processInfo.thermalState {
        case .nominal: 0.15
        case .fair: 0.25
        case .serious: 0.5
        case .critical: 1.0
        @unknown default: 0.25
        }
    }
}
