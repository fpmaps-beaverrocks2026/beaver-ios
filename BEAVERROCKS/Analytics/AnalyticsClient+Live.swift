import ComposableArchitecture
import FirebaseAnalytics
import FirebaseCore
import Foundation

extension AnalyticsClient: DependencyKey {
    @MainActor private static var collectionEnabled = false

    static let liveValue = Self(
        log: { event in
            guard collectionEnabled, FirebaseApp.app() != nil else { return }
            let payload = event.payload
            Analytics.logEvent(payload.name, parameters: payload.parameters.mapValues(\.firebaseValue))
        },
        setCollectionEnabled: { enabled in
            updateCollection(userEnabled: enabled, resetData: !enabled)
        }
    )

    @MainActor
    static func configureAtLaunch() {
        let arguments = ProcessInfo.processInfo.arguments
        let userEnabled = UserDefaults.standard.object(forKey: collectionEnabledKey) as? Bool ?? true
        defer { updateCollection(userEnabled: userEnabled) }

        guard !arguments.contains("-ReviewFirebaseEmulator"),
              let url = Bundle.main.url(forResource: "GoogleService-Info", withExtension: "plist"),
              let data = try? Data(contentsOf: url),
              let config = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any],
              config["PROJECT_ID"] as? String == "beaver-rocks",
              let bundleID = config["BUNDLE_ID"] as? String, bundleID == Bundle.main.bundleIdentifier,
              let senderID = config["GCM_SENDER_ID"] as? String, Int64(senderID) != nil,
              let appID = config["GOOGLE_APP_ID"] as? String,
              appID.range(of: "^1:[0-9]+:ios:[0-9a-fA-F]+$", options: .regularExpression) == appID.startIndex..<appID.endIndex,
              appID.split(separator: ":")[1] == senderID,
              let options = FirebaseOptions(contentsOfFile: url.path)
        else { return }

        FirebaseApp.configure(options: options)
    }

    nonisolated static func shouldCollect(userEnabled: Bool, isDebug: Bool, arguments: [String]) -> Bool {
        userEnabled && (!isDebug || arguments.contains("-FIRDebugEnabled"))
    }

    @MainActor
    private static func updateCollection(userEnabled: Bool, resetData: Bool = false) {
        #if DEBUG
        let isDebug = true
        #else
        let isDebug = false
        #endif
        collectionEnabled = shouldCollect(
            userEnabled: userEnabled, isDebug: isDebug, arguments: ProcessInfo.processInfo.arguments
        )
        guard FirebaseApp.app() != nil else { return }
        Analytics.setAnalyticsCollectionEnabled(collectionEnabled)
        if resetData { Analytics.resetAnalyticsData() }
    }
}
