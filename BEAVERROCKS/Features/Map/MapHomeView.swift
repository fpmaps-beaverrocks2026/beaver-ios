import BeaverDesignSystem
import ComposableArchitecture
import IndoorMapComponents
import SwiftUI

/// 지도 홈. 패키지 `IndoorMapComponents`의 `SetecIndoorMapView`를 그대로 쓴다(좌표 보정 없음).
/// 화면 끝까지 지도를 그리고, 검색창과 아래쪽 시트에 가려지는 높이는 `viewportInsets`로 비운다.
/// 검색창을 누르면 검색 화면을 덮어 열고, 부스를 고르면 안내 카드를 띄운다. 부스 상세는 밀어 넣어 연다.
struct MapHomeView: View {
    @Bindable var store: StoreOf<MapHomeFeature>
    /// 아래쪽 시트를 펼쳤는지.
    @State private var isSheetExpanded = false
    /// 확대 · 축소 버튼 요청.
    @State private var zoomRequest = IndoorMapZoomRequest.none

    /// 접힌 시트 높이 (탭 바 위로 보이는 부분).
    private let collapsedSheetHeight: CGFloat = 286

    var body: some View {
        NavigationStack {
            GeometryReader { geometry in
                let insets = geometry.safeAreaInsets
                let expandedSheetHeight = max(collapsedSheetHeight,
                                              geometry.size.height - Theme.searchBarHeight - BeaverUI.Spacing._16)
                SetecIndoorMapView(
                    viewportInsets: .init(
                        top: insets.top + Theme.searchBarHeight,
                        left: 0,
                        bottom: insets.bottom + collapsedSheetHeight,
                        right: 0
                    ),
                    highlightedUnitID: store.focusedUnitID,
                    focusTrigger: store.focusRevision,
                    zoomRequest: zoomRequest
                )
                .overlay(alignment: .bottomLeading) {
                    // 접힌 시트 바로 위 왼쪽에 확대 · 축소 버튼.
                    zoomControl
                        .padding(.leading, BeaverUI.Spacing._16)
                        .padding(.bottom, insets.bottom + collapsedSheetHeight + BeaverUI.Spacing._16)
                        .opacity(isSheetExpanded ? 0 : 1)
                }
                .overlay(alignment: .bottom) {
                    MapBottomSheet(collapsedHeight: collapsedSheetHeight,
                                   expandedHeight: expandedSheetHeight,
                                   bottomInset: insets.bottom,
                                   allowsContentDrag: store.sheetTab == .booths,
                                   isExpanded: $isSheetExpanded) {
                        MapSheetContentView(store: store, isExpanded: isSheetExpanded)
                    }
                }
                .overlay(alignment: .top) {
                    VStack(spacing: BeaverUI.Spacing._10) {
                        searchBar
                        if let game = store.focusedGame {
                            focusCard(game)
                                .transition(.move(edge: .top).combined(with: .opacity))
                        }
                    }
                    // 좌우 여백은 기본 탭 바와 같게 맞춘다.
                    .padding(.horizontal, Theme.floatingBarSide)
                    .padding(.top, insets.top)
                    .animation(.snappy, value: store.focusedGame)
                }
                .ignoresSafeArea(.container, edges: .vertical)
                .overlay {
                    // 검색 화면은 지도 전체를 덮는다 (Hi-Fi 「검색 시작」).
                    if let searchStore = store.scope(state: \.search, action: \.search.presented) {
                        SearchView(store: searchStore)
                            .transition(.opacity)
                    }
                }
                .animation(.smooth(duration: 0.25), value: store.search == nil)
            }
            // 키보드가 올라와도 지도 크기가 바뀌지 않게 한다 (바뀌면 보이는 범위가 달라진다).
            .ignoresSafeArea(.keyboard)
            .toolbar(.hidden, for: .navigationBar)
            // 검색하는 동안에는 탭 바를 숨긴다 (Hi-Fi 검색 화면에는 탭 바가 없다).
            .toolbar(store.search == nil ? .automatic : .hidden, for: .tabBar)
            .navigationDestination(item: $store.scope(state: \.detail, action: \.detail)) { detailStore in
                GameDetailView(store: detailStore)
            }
        }
        // 지도에서 부스를 고르면 시트를 접어 지도가 보이게 한다.
        .onChange(of: store.focusRevision) {
            withAnimation(.smooth(duration: 0.35)) { isSheetExpanded = false }
        }
    }

    /// 지도 위에 떠 있는 유리 캡슐 검색창. 누르면 검색 화면을 연다 (마이크도 같은 화면을 열어 키보드 받아쓰기를 쓰게 한다).
    private var searchBar: some View {
        Button {
            store.send(.searchBarTapped)
        } label: {
            HStack(spacing: BeaverUI.Spacing._10) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 20, weight: .regular))
                    .foregroundStyle(BeaverUI.ColorPrimitive.Grayscale._500)
                Text("가고싶은 부스를 입력하세요")
                    .beaverTypography(.body1.weight(.regular))
                    .foregroundStyle(BeaverUI.ColorPrimitive.Grayscale._500)
                    .lineLimit(1)
                Spacer(minLength: 0)
                Image(systemName: "mic")
                    .font(.system(size: 20, weight: .regular))
                    .foregroundStyle(BeaverUI.ColorPrimitive.Grayscale._500)
                    .frame(width: Theme.touchMinimum, height: Theme.touchMinimum)
            }
            .padding(.leading, 18)
            .padding(.trailing, 6)
            .frame(height: Theme.searchBarHeight)
            .contentShape(.capsule)
        }
        .buttonStyle(.plain)
        .glassEffect(.regular.interactive(), in: .capsule)
        .accessibilityLabel("부스 검색")
        .accessibilityHint("검색 화면을 엽니다")
    }

    /// 지도 확대 · 축소 버튼 (Hi-Fi: 위 +, 아래 -, 가운데 구분선의 유리 상자).
    private var zoomControl: some View {
        VStack(spacing: 0) {
            zoomButton(systemImage: "plus", label: "확대", scale: 2)
            Rectangle()
                .fill(BeaverUI.ColorToken.Text.primary.opacity(0.25))
                .frame(width: 28, height: 1)
            zoomButton(systemImage: "minus", label: "축소", scale: 0.5)
        }
        .glassEffect(.regular.interactive(), in: .rect(cornerRadius: 14))
        .sensoryFeedback(.impact(weight: .light), trigger: zoomRequest)
    }

    private func zoomButton(systemImage: String, label: String, scale: Double) -> some View {
        Button {
            zoomRequest = IndoorMapZoomRequest(id: zoomRequest.id + 1, scale: scale)
        } label: {
            Image(systemName: systemImage)
                .font(.system(size: 18, weight: .regular))
                .foregroundStyle(BeaverUI.ColorToken.Text.primary)
                .frame(width: 48, height: 40)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }

    /// 지도에서 보여주는 부스 안내. 누르면 부스 상세를 연다. 부스 자리가 아직 지도에 없으면 그렇게 알린다.
    private func focusCard(_ game: CatalogGame) -> some View {
        HStack(spacing: 12) {
            Button {
                store.send(.focusCardTapped)
            } label: {
                focusCardLabel(game)
            }
            .buttonStyle(.plain)
            .accessibilityHint("부스 정보를 엽니다")
            Button {
                store.send(.clearFocusButtonTapped)
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(BeaverUI.ColorToken.neutralPrimary)
                    .frame(width: Theme.touchMinimum, height: Theme.touchMinimum)
            }
            .accessibilityLabel("부스 표시 끄기")
        }
        .padding(.leading, 12)
        .padding(.vertical, 6)
        .glassEffect(.regular, in: .rect(cornerRadius: Theme.panelRadius))
    }

    private func focusCardLabel(_ game: CatalogGame) -> some View {
        HStack(spacing: 12) {
            GameArtThumbnailView(art: game.art, size: 40)
            VStack(alignment: .leading, spacing: 2) {
                Text("\(game.booth) · \(game.titleKo)")
                    .beaverTypography(.body2.weight(.semibold))
                    .foregroundStyle(BeaverUI.ColorToken.neutralPrimary)
                    .lineLimit(1)
                Text(store.focusedUnitID == nil ? "지도에 부스 자리를 아직 표시할 수 없어요" : "지도에 표시한 부스예요")
                    .beaverTypography(.caption1)
                    .foregroundStyle(BeaverUI.ColorPrimitive.Grayscale._300)
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
        }
        .contentShape(.rect)
    }
}

#Preview {
    MapHomeView(store: Store(initialState: MapHomeFeature.State()) { MapHomeFeature() })
        .preferredColorScheme(.dark)
}
