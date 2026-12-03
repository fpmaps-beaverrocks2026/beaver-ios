import Foundation
import Testing
@testable import BEAVERROCKS

/// `RetryGate`: 재시도를 언제 허용하고 얼마나 쉬는지.
@MainActor
@Suite("재시도 빈도 제한")
struct RetryGateTests {
    @Test func 두_번째_미확정_프레임부터_허용하고_실행된_경우에만_쿨다운을_적용한다() {
        var gate = RetryGate(minimumUnresolvedFrames: 2, cooldown: 1.0)
        let t0 = Date(timeIntervalSinceReferenceDate: 1_000)

        #expect(gate.shouldAllowRetry(at: t0) == false)

        #expect(gate.shouldAllowRetry(at: t0.addingTimeInterval(0.2)) == true)
        gate.recordRetry(executedRetries: 0, at: t0.addingTimeInterval(0.2))

        #expect(gate.shouldAllowRetry(at: t0.addingTimeInterval(0.4)) == true)
        gate.recordRetry(executedRetries: 2, at: t0.addingTimeInterval(0.4))

        #expect(gate.shouldAllowRetry(at: t0.addingTimeInterval(1.1)) == false)
        #expect(gate.shouldAllowRetry(at: t0.addingTimeInterval(1.4)) == true)
    }

    @Test func 부스가_확정되면_미확정_횟수만_비우고_초기화하면_쿨다운도_비운다() {
        var gate = RetryGate()
        let t0 = Date(timeIntervalSinceReferenceDate: 2_000)

        _ = gate.shouldAllowRetry(at: t0)
        #expect(gate.shouldAllowRetry(at: t0.addingTimeInterval(0.2)) == true)
        gate.recordRetry(executedRetries: 1, at: t0.addingTimeInterval(0.2))

        gate.markResolved()
        #expect(gate.unresolvedFrames == 0)
        #expect(gate.shouldAllowRetry(at: t0.addingTimeInterval(2.0)) == false)
        #expect(gate.shouldAllowRetry(at: t0.addingTimeInterval(2.2)) == true)

        gate.recordRetry(executedRetries: 3, at: t0.addingTimeInterval(2.2))
        gate.reset()
        _ = gate.shouldAllowRetry(at: t0.addingTimeInterval(2.3))
        #expect(gate.shouldAllowRetry(at: t0.addingTimeInterval(2.4)) == true)
    }
}
