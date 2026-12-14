import BeaverDesignSystem
import ComposableArchitecture
import SwiftUI

/// 탭 세 개(지도 · 평론 · 나의 기록)와 오른쪽에 따로 떨어진 카메라(간판 스캔) 버튼을 담는 최상위 화면.
struct RootView: View {
    @Bindable var store: StoreOf<AppFeature>

    var body: some View {
        // iOS 기본 Liquid Glass 탭 바. 카메라 탭은 기본 역할(`cameraTabRole`)을 줘서
        // 탭 바 오른쪽에 떨어진 원형 버튼으로 그린다.
        TabView(selection: $store.selectedTab.sending(\.tabSelected)) {
            Tab("지도", systemImage: "map.fill", value: AppFeature.Tab.map) {
                MapHomeView(store: store.scope(state: \.map, action: \.map))
            }
            Tab("평론", systemImage: "long.text.page.and.pencil.fill", value: AppFeature.Tab.review) {
                ReviewTabView(
                    onScan: { store.send(.tabSelected(.scan)) },
                    onShowBooth: { game in
                        store.send(.tabSelected(.map))
                        store.send(.map(.showBooth(game)))
                    }
                )
            }
            Tab("나의 기록", systemImage: "quote.bubble.fill", value: AppFeature.Tab.records) {
                MyRecordsView(store: store.scope(state: \.records, action: \.records))
            }
            Tab("카메라", systemImage: "camera.fill", value: AppFeature.Tab.scan, role: Self.cameraTabRole) {
                ScanView(store: store.scope(state: \.scan, action: \.scan))
            }
        }
        // 디자인은 어두운 바탕 전용이다.
        .preferredColorScheme(.dark)
        .tint(BeaverUI.ColorToken.primaryLight)
    }

    /// 탭 바와 떨어진 오른쪽 원형 버튼으로 그리는 기본 탭 역할.
    /// iOS 27부터는 주요 동작용 `.prominent`를 쓰고, iOS 26에서는 같은 자리에 그려지는 `.search`를 쓴다.
    private static var cameraTabRole: TabRole {
        if #available(iOS 27.0, *) { .prominent } else { .search }
    }
}
