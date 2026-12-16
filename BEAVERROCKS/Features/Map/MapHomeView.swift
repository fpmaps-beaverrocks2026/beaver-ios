import BeaverDesignSystem
import ComposableArchitecture
import IndoorMapComponents
import SwiftUI

/// 지도 홈. SETEC 도면 위에 행사 부스를 올리고 부스를 탭하면 아래쪽에 정보를 보여준다.
/// 화면 끝까지 지도를 그리고, 검색창과 아래쪽 시트에 가려지는 높이는 `viewportInsets`로 비운다.
/// 검색창을 누르면 검색 화면을 덮어 열고, 부스를 고르면 안내 카드를 띄운다. 부스 상세는 밀어 넣어 연다.
struct MapHomeView: View {
    @Bindable var store: StoreOf<MapHomeFeature>
    /// 아래쪽 시트를 펼쳤는지.
    @State private var isSheetExpanded = false
    @State private var zoomRequest = IndoorMapZoomRequest.none
    @State private var facilities: [MapFacility] = []
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// 접힌 시트 높이 (탭 바 위로 보이는 부분). Hi-Fi(iPhone 17)에서 시트 윗변이 화면 아래 415pt에 온다.
    private let collapsedSheetHeight: CGFloat = 332

    var body: some View {
        NavigationStack {
            GeometryReader { geometry in
                let insets = geometry.safeAreaInsets
                let expandedSheetHeight = max(collapsedSheetHeight,
                                              geometry.size.height - Theme.searchBarHeight - BeaverUI.Spacing._16 * 2)
                SetecIndoorMapView(
                    viewportInsets: .init(
                        top: searchTop(insets) + Theme.searchBarHeight + BeaverUI.Spacing._12,
                        left: 0,
                        bottom: insets.bottom + collapsedSheetHeight,
                        right: 0
                    ),
                    highlightedUnitID: store.focusedUnitID,
                    focusTrigger: store.focusRevision,
                    zoomRequest: zoomRequest,
                    booths: EventBooth.mapBooths,
                    adaptsBoothLabelsToZoom: true,
                    exhibitionHall: store.displayedHall,
                    hallZoomScale: 1.13,
                    placePins: facilityPins,
                    onMapLoaded: { facilities = MapFacility.from($0) },
                    onSelectBooth: { booth in
                        withAnimation(Motion.resolved(Motion.settle, reduceMotion: reduceMotion)) { store.send(.mapBoothTapped(booth.code)) }
                    },
                    onTapEmptySpace: {
                        store.send(.mapEmptySpaceTapped, animation: Motion.resolved(Motion.settle, reduceMotion: reduceMotion))
                    }
                )
                .overlay(alignment: .bottomLeading) {
                    if store.search == nil, !isSheetExpanded {
                        MapZoomButtons(request: $zoomRequest)
                            .padding(.leading, Theme.mapFloatingSide)
                            .padding(.bottom, insets.bottom + collapsedSheetHeight + BeaverUI.Spacing._20)
                    }
                }
                .overlay(alignment: .bottom) {
                    Group {
                        if let booth = store.selectedMapBooth {
                            MapBoothSelectionSheet(booth: booth) {
                                withAnimation(Motion.resolved(Motion.settle, reduceMotion: reduceMotion)) { store.send(.mapBoothSheetClosed) }
                            } openGame: { game in
                                store.send(.boothCardTapped(game))
                            }
                            .padding(.bottom, insets.bottom + BeaverUI.Spacing._12)
                            .transition(.move(edge: .bottom).combined(with: .opacity))
                        } else {
                            MapBottomSheet(collapsedHeight: collapsedSheetHeight,
                                           expandedHeight: expandedSheetHeight,
                                           bottomInset: insets.bottom,
                                           // 부스 탭은 접힌 상태에서도 4행 그리드를 세로로 스크롤한다.
                                           scrollsContentWhenCollapsed: store.sheetTab == .booths,
                                           isExpanded: $isSheetExpanded) {
                                MapSheetContentView(store: store, isExpanded: isSheetExpanded, availableFacilities: facilities)
                            }
                            .transition(.opacity)
                        }
                    }
                    .padding(.horizontal, MapBottomSheet<EmptyView>.sideGap)
                }
                .overlay(alignment: .top) {
                    VStack(spacing: BeaverUI.Spacing._10) {
                        searchBar
                        if let game = store.focusedGame {
                            focusCard(game)
                                // 검색창 아래에서 내려오듯 나타나고, 사라질 때는 더 빨리 흐려진다.
                                .transition(.arrive(from: .top, reduceMotion: reduceMotion))
                        }
                    }
                    // Hi-Fi: 좌우 16, 상태 막대 아래 16.
                    .padding(.horizontal, Theme.mapFloatingSide)
                    .padding(.top, searchTop(insets))
                    // 다른 부스로 바뀌면 카드 내용만 바꾼다 (튀지 않게).
                    .motion(Motion.settle, value: store.focusedGame)
                }
                .ignoresSafeArea(.container, edges: .vertical)
                .overlay {
                    // 검색 화면은 지도 전체를 덮는다 (Hi-Fi 「검색 시작」).
                    if let searchStore = store.scope(state: \.search, action: \.search.presented) {
                        SearchView(store: searchStore)
                            .transition(.swapFade)
                    }
                }
                .motion(Motion.swap, value: store.search == nil)
            }
            // 키보드가 올라와도 지도 크기가 바뀌지 않게 한다 (바뀌면 보이는 범위가 달라진다).
            .ignoresSafeArea(.keyboard)
            .analyticsScreen(store.search == nil ? .map : nil)
            .toolbar(.hidden, for: .navigationBar)
            // 검색하는 동안에는 탭 바를 숨긴다 (Hi-Fi 검색 화면에는 탭 바가 없다).
            .toolbar(store.search == nil ? .automatic : .hidden, for: .tabBar)
            .navigationDestination(item: $store.scope(state: \.detail, action: \.detail)) { detailStore in
                GameDetailView(store: detailStore)
            }
            .fullScreenCover(item: $store.scope(state: \.route, action: \.route)) { routeStore in
                RouteView(store: routeStore)
            }
        }
        // 검색 화면이 지도와 시트를 덮는다. 검색을 열면 펼쳐 둔 시트는 접어 둔다.
        .onChange(of: store.search == nil) { _, closed in
            if !closed { isSheetExpanded = false }
        }
        // 지도에서 부스를 고르면 시트를 접어 지도가 보이게 한다.
        .onChange(of: store.focusRevision) {
            withAnimation(Motion.resolved(Motion.morph, reduceMotion: reduceMotion)) { isSheetExpanded = false }
        }
        .onChange(of: store.selectedMapBooth) { _, booth in
            if booth != nil { isSheetExpanded = false }
        }
    }

    private var facilityPins: [IndoorMapPlacePin] {
        guard store.sheetTab == .facilities else { return [] }
        return MapFacility.pinGroups(facilities, filter: store.facilityFilter).compactMap { group in
            guard let iconName = group.category.mapIconName else { return nil }
            return IndoorMapPlacePin(
                id: iconName,
                unitIDs: group.unitIDs,
                title: group.category.title,
                icon: UIImage(named: iconName),
                fillColor: UIColor(BeaverUI.ColorToken.Pin.facilityBackgroundFill),
                strokeColor: UIColor(BeaverUI.ColorToken.Pin.facilityStroke),
                iconColor: UIColor(BeaverUI.ColorToken.Pin.facilityIcon)
            )
        }
    }

    /// 지도 위에 떠 있는 유리 캡슐 검색창. 마이크를 누르면 검색 화면을 열고 음성 입력을 시작한다.
    private var searchBar: some View {
        HStack(spacing: 0) {
            Button {
                store.send(.searchBarTapped)
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 17, weight: .regular))
                        .foregroundStyle(BeaverUI.ColorToken.SearchBar.icon)
                    Text("가고싶은 부스를 입력하세요")
                        .font(.system(size: 17))
                        .foregroundStyle(BeaverUI.ColorToken.Text.onOverlay)
                        .lineLimit(1)
                    Spacer(minLength: 0)
                }
                .padding(.leading, 12)
                .frame(height: Theme.searchBarHeight)
                .contentShape(.rect)
            }
            .buttonStyle(GlassContentButtonStyle())
            .accessibilityLabel("부스 검색")
            .accessibilityHint("검색 화면을 엽니다")

            Button {
                store.send(.searchMicrophoneTapped)
            } label: {
                Image(systemName: "microphone")
                    .font(.system(size: 17, weight: .regular))
                    .foregroundStyle(BeaverUI.ColorToken.SearchBar.icon)
                    .frame(width: Theme.touchMinimum, height: Theme.touchMinimum)
                    .contentShape(.rect)
            }
            .buttonStyle(PressScaleButtonStyle())
            .accessibilityLabel("음성으로 검색")
        }
        .padding(.trailing, 2)
        .glassEffect(.regular.tint(BeaverUI.ColorToken.glassBackground).interactive(), in: .capsule)
    }

    /// 검색창 위쪽 위치: 상태 막대 아래 16 (Hi-Fi 78 = 62 + 16).
    private func searchTop(_ insets: EdgeInsets) -> CGFloat {
        insets.top + BeaverUI.Spacing._16
    }

    /// 지도에서 보여주는 부스 안내. 누르면 부스 상세를 연다. 부스 자리가 아직 지도에 없으면 그렇게 알린다.
    private func focusCard(_ game: CatalogGame) -> some View {
        HStack(spacing: 12) {
            Button {
                store.send(.focusCardTapped)
            } label: {
                focusCardLabel(game)
            }
            // 넓은 카드는 조금만 줄인다.
            .buttonStyle(PressScaleButtonStyle(pressedScale: 0.98))
            .accessibilityHint("부스 정보를 엽니다")
            Button {
                store.send(.clearFocusButtonTapped)
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(BeaverUI.ColorToken.neutralPrimary)
                    .frame(width: Theme.touchMinimum, height: Theme.touchMinimum)
                    .contentShape(.rect)
            }
            .buttonStyle(PressScaleButtonStyle())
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
                Text("\(game.displayBooth) · \(game.titleKo)")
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
