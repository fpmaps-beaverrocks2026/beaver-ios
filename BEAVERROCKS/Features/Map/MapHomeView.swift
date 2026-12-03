import BeaverDesignSystem
import ComposableArchitecture
import IndoorMapComponents
import SwiftUI

/// 지도 홈. 패키지 `IndoorMapComponents`의 `SetecIndoorMapView`를 그대로 쓴다(좌표 보정 없음).
/// 화면 끝까지 지도를 그리고, 검색창에 가려지는 높이는 `viewportInsets`로 비운다.
struct MapHomeView: View {
    @Bindable var store: StoreOf<MapHomeFeature>
    /// 검색창 키보드 상태. 스토어의 `isSearchFocused`와 맞춘다.
    @FocusState private var isSearchFocused: Bool

    var body: some View {
        GeometryReader { geometry in
            let insets = geometry.safeAreaInsets
            SetecIndoorMapView(
                viewportInsets: .init(
                    top: insets.top + Theme.searchBarHeight,
                    left: 0,
                    bottom: insets.bottom,
                    right: 0
                )
            )
            // 검색창 바깥(지도)을 누르면 키보드를 내린다. 지도 자체의 탭·이동은 그대로 둔다.
            .simultaneousGesture(TapGesture().onEnded { store.send(.mapTapped) }, isEnabled: store.isSearchFocused)
            .overlay(alignment: .top) {
                searchBar
                    // 좌우 여백은 기본 탭 바와 같게 맞춘다.
                    .padding(.horizontal, Theme.floatingBarSide)
                    .padding(.top, insets.top)
            }
            .ignoresSafeArea(.container, edges: .vertical)
        }
        // 키보드가 올라와도 지도 크기가 바뀌지 않게 한다 (바뀌면 보이는 범위가 달라진다).
        .ignoresSafeArea(.keyboard)
        .bind($store.isSearchFocused, to: $isSearchFocused)
    }

    /// 지도 위에 떠 있는 유리 캡슐 검색창.
    private var searchBar: some View {
        HStack(spacing: BeaverUI.Spacing._10) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 17, weight: .medium))
                .foregroundStyle(BeaverUI.ColorPrimitive.Grayscale._300)
            TextField("게임, 부스 이름 검색", text: $store.query)
                .beaverTypography(.body1.weight(.regular))
                .foregroundStyle(BeaverUI.ColorToken.neutralPrimary)
                .submitLabel(.search)
                .focused($isSearchFocused)
        }
        .padding(.horizontal, 18)
        .frame(height: Theme.searchBarHeight)
        .glassEffect(.regular.interactive(), in: .capsule)
    }
}

#Preview {
    MapHomeView(store: Store(initialState: MapHomeFeature.State()) { MapHomeFeature() })
        .preferredColorScheme(.dark)
}
