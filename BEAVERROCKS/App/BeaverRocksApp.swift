import ComposableArchitecture
import SwiftUI

/// 앱 진입점. 앱이 살아 있는 동안 루트 스토어를 하나만 만든다.
@main
struct BeaverRocksApp: App {
    /// 앱 전체 상태. 테스트 실행 중에는 앱 화면을 띄우지 않으므로 만들지 않는다.
    @MainActor static let store = Store(initialState: AppFeature.State()) {
        AppFeature()
    }

    var body: some Scene {
        WindowGroup {
            if isTesting {
                EmptyView()
            } else {
                RootView(store: Self.store)
            }
        }
    }
}
