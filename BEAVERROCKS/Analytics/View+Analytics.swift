import ComposableArchitecture
import SwiftUI

extension View {
    func analyticsScreen(_ screen: AnalyticsEvent.Screen?) -> some View {
        modifier(AnalyticsScreenModifier(screen: screen))
    }

    func analyticsLink(_ target: AnalyticsEvent.LinkTarget) -> some View {
        modifier(AnalyticsLinkModifier(target: target))
    }
}

private struct AnalyticsScreenModifier: ViewModifier {
    let screen: AnalyticsEvent.Screen?
    @Dependency(\.analytics) private var analytics

    func body(content: Content) -> some View {
        content
            .onAppear { log(screen) }
            .onChange(of: screen) { _, screen in log(screen) }
    }

    private func log(_ screen: AnalyticsEvent.Screen?) {
        if let screen { analytics.log(.screenView(screen)) }
    }
}

private struct AnalyticsLinkModifier: ViewModifier {
    let target: AnalyticsEvent.LinkTarget
    @Dependency(\.analytics) private var analytics
    @Environment(\.openURL) private var openURL

    func body(content: Content) -> some View {
        content.environment(\.openURL, OpenURLAction { url in
            analytics.log(.externalLinkOpen(target))
            openURL(url)
            return .handled
        })
    }
}
