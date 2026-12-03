import BeaverDesignSystem
import ComposableArchitecture
import SwiftUI

/// 탭 네 개(지도 · 평론 · 나의 기록 · 간판 스캔)를 담는 최상위 화면.
struct RootView: View {
    @Bindable var store: StoreOf<AppFeature>

    var body: some View {
        // iOS 기본 Liquid Glass 탭 바. `.search` 역할 탭은 오른쪽에 떨어진 원형 버튼으로 그려지므로
        // 카메라(간판 스캔) 버튼으로 쓴다.
        TabView(selection: $store.selectedTab.sending(\.tabSelected)) {
            Tab("지도", systemImage: "map", value: AppFeature.Tab.map) {
                MapHomeView(store: store.scope(state: \.map, action: \.map))
            }
            Tab("평론", systemImage: "pencil.tip", value: AppFeature.Tab.review) {
                ReviewTabView(onScan: { store.send(.tabSelected(.scan)) })
            }
            Tab("나의 기록", systemImage: "list.clipboard", value: AppFeature.Tab.records) {
                MyRecordsView(store: store.scope(state: \.records, action: \.records))
            }
            Tab("간판 스캔", systemImage: "camera.fill", value: AppFeature.Tab.scan, role: .search) {
                ScanView(store: store.scope(state: \.scan, action: \.scan))
            }
        }
        // 디자인은 어두운 바탕 전용이다.
        .preferredColorScheme(.dark)
        .tint(BeaverUI.ColorToken.primaryLight)
    }
}
