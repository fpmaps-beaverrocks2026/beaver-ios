import ComposableArchitecture

nonisolated struct AnalyticsClient: Sendable {
    static let collectionEnabledKey = "analyticsCollectionEnabled"

    var log: @MainActor @Sendable (AnalyticsEvent) -> Void
    var setCollectionEnabled: @MainActor @Sendable (Bool) -> Void

    @MainActor
    func logSearch(term: String?, method: AnalyticsEvent.SearchMethod, resultCount: Int) {
        log(.search(term: term, method: method, resultCount: resultCount))
        if resultCount == 0 { log(.searchNoResult(term: term, method: method)) }
    }
}

extension AnalyticsClient: TestDependencyKey {
    nonisolated static let testValue = Self(log: { _ in }, setCollectionEnabled: { _ in })
    nonisolated static let previewValue = testValue
}

extension DependencyValues {
    var analytics: AnalyticsClient {
        get { self[AnalyticsClient.self] }
        set { self[AnalyticsClient.self] = newValue }
    }
}
