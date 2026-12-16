import BeaverDesignSystem
import ComposableArchitecture
import SwiftUI
import UIKit

/// 탭 세 개(지도 · 평론 · 나의 기록)와 오른쪽에 따로 떨어진 카메라(간판 스캔) 버튼을 담는 최상위 화면.
struct RootView: View {
    @Bindable var store: StoreOf<AppFeature>

    var body: some View {
        @Bindable var map = store.scope(state: \.map, action: \.map)
        // iOS 기본 Liquid Glass 탭 바. 카메라 탭은 기본 역할(`cameraTabRole`)을 줘서
        // 탭 바 오른쪽에 떨어진 원형 버튼으로 그린다.
        TabView(selection: $store.selectedTab.sending(\.tabSelected)) {
            Tab("지도", systemImage: "map.fill", value: AppFeature.Tab.map) {
                MapHomeView(store: map)
            }
            Tab("평론", systemImage: "long.text.page.and.pencil.fill", value: AppFeature.Tab.review) {
                ReviewTabView(
                    onScan: { store.send(.tabSelected(.scan)) },
                    onShowBooth: { game in
                        store.send(.findBoothRequested(game))
                    }
                )
            }
            Tab(value: AppFeature.Tab.records) {
                MyRecordsView(store: store.scope(state: \.records, action: \.records))
            } label: {
                Label { Text("방문 기록") } icon: { Image(uiImage: Self.recordsTabIcon) }
            }
            Tab("카메라", systemImage: "camera.fill", value: AppFeature.Tab.scan, role: Self.cameraTabRole) {
                ScanView(store: store.scope(state: \.scan, action: \.scan))
            }
        }
        // 상세 화면이 닫히는 탭과 별도로 길안내를 표시한다.
        .fullScreenCover(item: $map.scope(state: \.route, action: \.route)) { routeStore in
            RouteView(store: routeStore)
        }
        // 디자인은 어두운 바탕 전용이다.
        .preferredColorScheme(.dark)
        .tint(BeaverUI.ColorToken.primaryLight)
    }

    /// 따옴표와 밑줄을 뚫은 문서 아이콘. 색은 시스템 탭 바가 입힌다.
    private static let recordsTabIcon: UIImage = {
        let size = CGSize(width: 20, height: 25)
        let quotes = UIImage(systemName: "quote.opening", withConfiguration: UIImage.SymbolConfiguration(pointSize: 11))
        return UIGraphicsImageRenderer(size: size).image { context in
            UIColor.white.setFill()
            UIBezierPath(roundedRect: CGRect(origin: .zero, size: size), cornerRadius: 4).fill()
            quotes?.draw(in: CGRect(x: 4, y: 4, width: 12, height: 7), blendMode: .destinationOut, alpha: 1)
            context.cgContext.setBlendMode(.clear)
            UIBezierPath(roundedRect: CGRect(x: 5, y: 14, width: 10, height: 1.5), cornerRadius: 0.75).fill()
            UIBezierPath(roundedRect: CGRect(x: 5, y: 18, width: 6, height: 1.5), cornerRadius: 0.75).fill()
        }.withRenderingMode(.alwaysTemplate)
    }()

    /// 탭 바와 떨어진 오른쪽 원형 버튼으로 그리는 기본 탭 역할.
    /// iOS 27부터는 주요 동작용 `.prominent`를 쓰고, iOS 26에서는 같은 자리에 그려지는 `.search`를 쓴다.
    private static var cameraTabRole: TabRole {
        if #available(iOS 27.0, *) { .prominent } else { .search }
    }
}
