import ConcurrencyExtras
import CoreMotion
import Foundation

/// 폰이 빠르게 돌아가는 중인지 자이로로 확인한다.
/// 움직이는 동안 찍힌 프레임은 번져서 OCR이 실패하거나 엉뚱하게 읽으므로 건너뛴다.
/// 카메라 프레임 작업(백그라운드)에서 읽으므로 상태는 잠금으로 보호한다.
nonisolated final class MotionMonitor: @unchecked Sendable {
    /// 초당 회전 속도(rad/s)가 이보다 크면 움직이는 중으로 본다.
    let threshold = 0.9

    /// 움직임 상태와 안내 여부.
    private struct State {
        var isMoving = false
        var showsSteadyHint = false
        var movingSince: Date?
    }

    /// 자이로 값을 받는 Core Motion 관리자.
    private let manager = CMMotionManager()
    /// 자이로 콜백을 받는 큐.
    private let queue = OperationQueue()
    private let state = LockIsolated(State())
    /// 「잠깐 멈춰주세요」 안내가 바뀔 때 알린다.
    private let onSteadyHintChange = LockIsolated<(@Sendable (Bool) -> Void)?>(nil)

    /// 지금 빠르게 움직이는 중인지.
    var isMoving: Bool { state.value.isMoving }

    /// 초당 20번 회전 속도를 받기 시작한다. 계속 움직이면 `onSteadyHint(true)`를 부른다.
    func start(onSteadyHint: @escaping @Sendable (Bool) -> Void) {
        onSteadyHintChange.setValue(onSteadyHint)
        guard manager.isDeviceMotionAvailable, !manager.isDeviceMotionActive else { return }
        manager.deviceMotionUpdateInterval = 1.0 / 20
        manager.startDeviceMotionUpdates(to: queue) { [weak self] motion, _ in
            guard let rate = motion?.rotationRate else { return }
            self?.update(speed: (rate.x * rate.x + rate.y * rate.y + rate.z * rate.z).squareRoot())
        }
    }

    /// 감지를 멈추고 상태를 처음으로 돌린다.
    func stop() {
        manager.stopDeviceMotionUpdates()
        let hadHint = state.withValue { state in
            defer { state = State() }
            return state.showsSteadyHint
        }
        if hadHint { onSteadyHintChange.value?(false) }
        onSteadyHintChange.setValue(nil)
    }

    /// 회전 속도로 움직임 상태를 바꾼다. 0.6초 넘게 계속 움직이면 안내를 띄운다.
    private func update(speed: Double) {
        let now = Date.now
        let changedHint: Bool? = state.withValue { state in
            let moving = speed > threshold
            state.isMoving = moving
            state.movingSince = moving ? (state.movingSince ?? now) : nil
            let hint = state.movingSince.map { now.timeIntervalSince($0) > 0.6 } ?? false
            guard hint != state.showsSteadyHint else { return nil }
            state.showsSteadyHint = hint
            return hint
        }
        if let changedHint { onSteadyHintChange.value?(changedHint) }
    }
}
