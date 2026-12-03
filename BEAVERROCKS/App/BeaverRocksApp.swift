import BeaverDesignSystem
import ComposableArchitecture
import IndoorMapComponents
import SwiftUI

/// 앱 진입점.
@main
struct BeaverRocksApp: App {
    var body: some Scene {
        WindowGroup {
            Text("BEAVERROCKS")
                .preferredColorScheme(.dark)
        }
    }
}
