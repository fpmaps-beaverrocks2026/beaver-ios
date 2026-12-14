@testable import BEAVERROCKS

@MainActor
final class AnalyticsRecorder {
    private(set) var events: [AnalyticsEvent] = []

    var client: AnalyticsClient {
        AnalyticsClient(log: { self.events.append($0) }, setCollectionEnabled: { _ in })
    }
}
