import IndoorMapComponents
import SwiftUI

@main
struct BoothReviewDemoApp: App {
    var body: some Scene {
        WindowGroup {
            GeometryReader { geometry in
                let insets = geometry.safeAreaInsets
                SetecIndoorMapView(
                    viewportInsets: .init(
                        top: insets.top,
                        left: 0,
                        bottom: insets.bottom,
                        right: 0
                    )
                )
                .ignoresSafeArea(.container, edges: .vertical)
            }
            .preferredColorScheme(.dark)
        }
    }
}
