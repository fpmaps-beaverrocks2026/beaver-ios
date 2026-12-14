import ComposableArchitecture
import Foundation
import Testing
@testable import BEAVERROCKS

@MainActor
@Suite("평론 설정")
struct ReviewSettingsFeatureTests {
    @Test func 사용_통계는_기본으로_켜지고_토글_값을_저장한다() async {
        let defaults = UserDefaults.inMemory
        let key = AnalyticsClient.collectionEnabledKey
        var collectionChanges: [Bool] = []
        let store = TestStore(initialState: ReviewSettingsFeature.State()) {
            ReviewSettingsFeature()
        } withDependencies: {
            $0.defaultAppStorage = defaults
            $0.analytics.log = { _ in Issue.record("사용 통계 설정 변경을 이벤트로 남겼어요.") }
            $0.analytics.setCollectionEnabled = { collectionChanges.append($0) }
        }

        #expect(store.state.analyticsCollectionEnabled)
        #expect(collectionChanges.isEmpty)

        await store.send(.analyticsCollectionChanged(false)) {
            $0.$analyticsCollectionEnabled.withLock { $0 = false }
        }
        #expect(defaults.object(forKey: key) as? Bool == false)
        #expect(collectionChanges == [false])

        await store.send(.analyticsCollectionChanged(true)) {
            $0.$analyticsCollectionEnabled.withLock { $0 = true }
        }
        #expect(defaults.object(forKey: key) as? Bool == true)
        #expect(collectionChanges == [false, true])
    }

    @Test(arguments: [
        (true, false, [], true),
        (true, true, [], false),
        (true, true, ["-FIRDebugEnabled"], true),
        (true, true, ["-FIRAnalyticsDebugEnabled"], false),
        (false, false, [], false),
        (false, true, ["-FIRDebugEnabled"], false),
    ] as [(Bool, Bool, [String], Bool)])
    func 수집하려면_사용자가_허용하고_릴리스_빌드이거나_디버그_인자가_있어야_한다(
        userEnabled: Bool, isDebug: Bool, arguments: [String], expected: Bool
    ) {
        #expect(AnalyticsClient.shouldCollect(userEnabled: userEnabled, isDebug: isDebug, arguments: arguments) == expected)
    }
}
