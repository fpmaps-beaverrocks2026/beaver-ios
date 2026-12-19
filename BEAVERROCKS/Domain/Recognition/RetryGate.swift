import Foundation

/// 부스를 아직 확정하지 못한 동안 재시도 OCR(선명화·확대·중국어) 빈도를 제한한다.
///
/// 재시도는 한 프레임에 OCR을 최대 3번 더 돌리므로, 두 번째 미확정 프레임부터 허용하되
/// 실제로 재시도 OCR이 실행된 뒤에는 `cooldown`(기본 1초) 동안 건너뛴다.
nonisolated struct RetryGate: Sendable {
    /// 이만큼 연속으로 못 찾아야 재시도를 허용한다 (한 프레임 실패로는 재시도하지 않는다).
    var minimumUnresolvedFrames = 2
    /// 재시도를 실제로 한 뒤 다음 재시도까지 기다리는 시간(초).
    var cooldown: TimeInterval = 1.0

    /// 연속으로 못 찾은 프레임 수.
    private(set) var unresolvedFrames = 0
    /// 마지막으로 재시도 OCR을 실행한 시각.
    private var lastRetryAt = Date.distantPast

    /// 처음 상태로 돌린다 (다시 스캔할 때).
    mutating func reset() {
        unresolvedFrames = 0
        lastRetryAt = .distantPast
    }

    /// 게임을 찾았다. 못 찾은 프레임 수를 0으로 돌린다 (쿨다운은 유지).
    mutating func markResolved() {
        unresolvedFrames = 0
    }

    /// 이번 프레임에서 재시도를 허용할지 돌려준다.
    mutating func shouldAllowRetry(at now: Date) -> Bool {
        unresolvedFrames += 1
        return unresolvedFrames >= minimumUnresolvedFrames && now.timeIntervalSince(lastRetryAt) >= cooldown
    }

    /// 실제로 재시도 OCR이 실행되었으면 마지막 재시도 시각을 기록한다.
    mutating func recordRetry(executedRetries: Int, at now: Date) {
        if executedRetries > 0 {
            lastRetryAt = now
        }
    }
}
