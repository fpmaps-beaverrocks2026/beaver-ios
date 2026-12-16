import BeaverDesignSystem
import ComposableArchitecture
import IndoorMapComponents
import SwiftUI

/// 지도 홈. SETEC 도면 위에 행사 부스를 올리고 부스를 탭하면 아래쪽에 정보를 보여준다.
/// 화면 끝까지 지도를 그리고, 검색창과 아래쪽 시트에 가려지는 높이는 `viewportInsets`로 비운다.
/// 검색창을 누르면 검색 화면을 덮어 열고, 부스를 고르면 아래에 선택 카드를 띄운다. 부스 상세는 밀어 넣어 연다.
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
                ZStack {
                    SetecIndoorMapView(
                        viewportInsets: .init(
                            top: searchTop(insets) + Theme.searchBarHeight + BeaverUI.Spacing._12,
                            left: 0,
                            bottom: insets.bottom + collapsedSheetHeight,
                            right: 0
                        ),
                        highlightedUnitID: store.selectedMapBooth?.unitID,
                        focusTrigger: store.focusRevision,
                        zoomRequest: zoomRequest,
                        booths: EventBooth.mapBooths,
                        adaptsBoothLabelsToZoom: true,
                        exhibitionHall: store.selectedHall,
                        hallZoomScale: 1.13,
                        placePins: facilityPins,
                        selectedArea: store.selectedArea,
                        onMapLoaded: { facilities = MapFacility.from($0) },
                        onSelectBooth: { booth in
                            store.send(.mapBoothTapped(booth.code))
                        },
                        onSelectArea: { area in
                            store.send(.mapAreaTapped(area))
                        },
                        onTapEmptySpace: {
                            store.send(.mapEmptySpaceTapped)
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
                            if store.focusedUnitID != nil {
                                Group {
                                    if let booth = store.selectedMapBooth {
                                        MapBoothSelectionSheet(booth: booth) {
                                            store.send(.mapBoothSheetClosed)
                                        } openGame: { game in
                                            store.send(.boothCardTapped(game))
                                        }
                                    } else if let area = store.selectedArea {
                                        MapAreaSelectionSheet(area: area) {
                                            store.send(.mapAreaSheetClosed)
                                        }
                                    }
                                }
                                .padding(.bottom, insets.bottom + BeaverUI.Spacing._12)
                                .transition(reduceMotion ? .opacity : .move(edge: .bottom).combined(with: .opacity))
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
                        .motion(Motion.settle, value: store.focusedUnitID)
                    }
                    .overlay(alignment: .top) {
                        searchBar
                            .padding(.horizontal, Theme.mapFloatingSide)
                            .padding(.top, searchTop(insets))
                    }
                    .ignoresSafeArea(.container, edges: .vertical)
                    .opacity(store.search == nil ? 1 : 0)
                    .accessibilityHidden(store.search != nil)
                    .allowsHitTesting(store.search == nil)

                    // 검색 화면은 지도 전체를 덮는다 (Hi-Fi 「검색 시작」).
                    if let searchStore = store.scope(state: \.search, action: \.search.presented) {
                        SearchView(store: searchStore)
                            .zIndex(1)
                    }
                }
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
        }
        // 검색 화면이 지도와 시트를 덮는다. 검색을 열면 펼쳐 둔 시트는 접어 둔다.
        .onChange(of: store.search == nil) { _, closed in
            if !closed { isSheetExpanded = false }
        }
        // 지도에서 부스나 구역을 고르면 목록 시트를 접는다.
        .onChange(of: store.focusRevision) {
            withAnimation(Motion.resolved(Motion.morph, reduceMotion: reduceMotion)) { isSheetExpanded = false }
        }
        .onChange(of: store.focusedUnitID) { _, unitID in
            if unitID != nil { isSheetExpanded = false }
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
        BoothSearchBar {
            Button {
                store.send(.searchBarTapped)
            } label: {
                BoothSearchBarField {
                    Text("가고싶은 부스를 입력하세요")
                        .lineLimit(1)
                }
            }
            .buttonStyle(GlassContentButtonStyle())
            .accessibilityLabel("부스 검색")
            .accessibilityHint("검색 화면을 엽니다")
        } buttons: {
            BoothSearchBarButton(symbol: "mic", title: "음성으로 검색") {
                store.send(.searchMicrophoneTapped)
            }
        }
    }

    /// 검색창 위쪽 위치: 상태 막대 아래 16 (Hi-Fi 78 = 62 + 16).
    private func searchTop(_ insets: EdgeInsets) -> CGFloat {
        insets.top + BeaverUI.Spacing._16
    }
}

#Preview {
    MapHomeView(store: Store(initialState: MapHomeFeature.State()) { MapHomeFeature() })
        .preferredColorScheme(.dark)
}
