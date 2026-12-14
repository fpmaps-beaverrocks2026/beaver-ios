@testable import BEAVERROCKS

@MainActor
final class AnalyticsRecorder {
    private(set) var events: [AnalyticsEvent] = []

    var client: AnalyticsClient {
        AnalyticsClient { self.events.append($0) }
    }
}
