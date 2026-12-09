import BeaverDesignSystem
import ComposableArchitecture
import IndoorMapComponents
import SwiftUI

/// 지도 홈. 패키지 `IndoorMapComponents`의 `SetecIndoorMapView`를 그대로 쓴다(좌표 보정 없음).
/// 화면 끝까지 지도를 그리고, 검색창과 아래쪽 시트에 가려지는 높이는 `viewportInsets`로 비운다.
/// 검색어가 있으면 검색창 아래에 결과 목록을, 부스를 고르면 안내 카드를 띄운다. 부스 상세는 밀어 넣어 연다.
struct MapHomeView: View {
    @Bindable var store: StoreOf<MapHomeFeature>
    /// 검색창 키보드 상태. 스토어의 `isSearchFocused`와 맞춘다.
    @FocusState private var isSearchFocused: Bool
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
                                              geometry.size.height - Theme.searchBarHeight - BeaverUI.Spacing._16 * 2)
                SetecIndoorMapView(
                    viewportInsets: .init(
                        top: searchTop(insets) + Theme.searchBarHeight,
                        left: 0,
                        bottom: insets.bottom + collapsedSheetHeight,
                        right: 0
                    ),
                    highlightedUnitID: store.focusedUnitID,
                    focusTrigger: store.focusRevision,
                    zoomRequest: zoomRequest
                )
                // 검색창 바깥(지도)을 누르면 키보드를 내린다. 지도 자체의 탭·이동은 그대로 둔다.
                .simultaneousGesture(TapGesture().onEnded { store.send(.mapTapped) }, isEnabled: store.isSearchFocused)
                .overlay(alignment: .bottomLeading) {
                    // 접힌 시트 바로 위 왼쪽에 확대 · 축소 버튼 (Hi-Fi: 시트와 20 띄움).
                    zoomControl
                        .padding(.leading, Theme.mapFloatingSide)
                        .padding(.bottom, insets.bottom + collapsedSheetHeight + BeaverUI.Spacing._20)
                        .opacity(isSheetExpanded || isSearchFocused ? 0 : 1)
                        .allowsHitTesting(!isSearchFocused)
                }
                .overlay(alignment: .bottom) {
                    MapBottomSheet(collapsedHeight: collapsedSheetHeight,
                                   expandedHeight: expandedSheetHeight,
                                   bottomInset: insets.bottom,
                                   allowsContentDrag: store.sheetTab == .booths,
                                   isExpanded: $isSheetExpanded) {
                        MapSheetContentView(store: store, isExpanded: isSheetExpanded)
                    }
                    // Hi-Fi: 시트는 화면 양옆 16씩 띄운 떠 있는 카드다.
                    .padding(.horizontal, Theme.mapFloatingSide)
                    // 검색어를 입력하는 동안에는 시트를 아래로 내려 숨긴다. 지도를 누르면 키보드와 함께 다시 올라온다.
                    .offset(y: isSearchFocused ? collapsedSheetHeight + insets.bottom : 0)
                    .opacity(isSearchFocused ? 0 : 1)
                    .allowsHitTesting(!isSearchFocused)
                }
                .overlay(alignment: .top) {
                    VStack(spacing: BeaverUI.Spacing._10) {
                        searchBar
                        if !store.searchResults.isEmpty {
                            searchResults
                                .transition(.opacity)
                        } else if let game = store.focusedGame {
                            focusCard(game)
                                .transition(.move(edge: .top).combined(with: .opacity))
                        }
                    }
                    // Hi-Fi: 좌우 16, 상태 막대 아래 16.
                    .padding(.horizontal, Theme.mapFloatingSide)
                    .padding(.top, searchTop(insets))
                    .animation(.snappy, value: store.focusedGame)
                    .animation(.snappy, value: store.searchResults.isEmpty)
                }
                .ignoresSafeArea(.container, edges: .vertical)
            }
            // 키보드가 올라와도 지도 크기가 바뀌지 않게 한다 (바뀌면 보이는 범위가 달라진다).
            .ignoresSafeArea(.keyboard)
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(item: $store.scope(state: \.detail, action: \.detail)) { detailStore in
                GameDetailView(store: detailStore)
            }
            .fullScreenCover(item: $store.scope(state: \.route, action: \.route)) { routeStore in
                RouteView(store: routeStore)
            }
        }
        .bind($store.isSearchFocused, to: $isSearchFocused)
        // 지도에서 부스를 고르면 시트를 접어 지도가 보이게 한다.
        .animation(.smooth(duration: 0.3), value: isSearchFocused)
        // 검색을 시작하면 펼쳐 둔 시트도 접어 둔다.
        .onChange(of: isSearchFocused) { _, focused in
            if focused { isSheetExpanded = false }
        }
        .onChange(of: store.focusRevision) {
            withAnimation(.smooth(duration: 0.35)) { isSheetExpanded = false }
        }
    }

    /// 지도 위에 떠 있는 유리 캡슐 검색창. 오른쪽 마이크는 검색창을 열어 키보드 받아쓰기를 쓰게 한다.
    private var searchBar: some View {
        HStack(spacing: 6) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 17, weight: .regular))
                .foregroundStyle(BeaverUI.ColorPrimitive.Grayscale._500)
            TextField("가고싶은 부스를 입력하세요", text: $store.query)
                .beaverTypography(.body1.size(17).weight(.regular))
                .foregroundStyle(BeaverUI.ColorToken.Text.primary)
                .submitLabel(.search)
                .focused($isSearchFocused)
                .onSubmit { store.send(.searchSubmitted) }
            if store.query.isEmpty {
                Button {
                    isSearchFocused = true
                } label: {
                    Image(systemName: "microphone")
                        .font(.system(size: 17, weight: .regular))
                        .foregroundStyle(BeaverUI.ColorPrimitive.Grayscale._500)
                        .frame(width: Theme.touchMinimum, height: Theme.touchMinimum)
                        .contentShape(.rect)
                }
                .buttonStyle(PressScaleButtonStyle())
                .accessibilityLabel("받아쓰기로 검색")
                .accessibilityHint("검색창을 열어요. 키보드의 마이크로 말해 보세요")
            } else {
                Button {
                    store.query = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 18))
                        .foregroundStyle(BeaverUI.ColorPrimitive.Grayscale._500)
                        .frame(width: Theme.touchMinimum, height: Theme.touchMinimum)
                        .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("검색어 지우기")
            }
        }
        // Hi-Fi: 왼쪽 12, 오른쪽 16. 오른쪽 버튼은 44 터치 영역 안에서 아이콘이 16 안쪽에 오게 줄인다.
        .padding(.leading, 12)
        .padding(.trailing, 2)
        .frame(height: Theme.searchBarHeight)
        .glassEffect(.regular.interactive(), in: .capsule)
    }

    /// 검색창 위쪽 위치: 상태 막대 아래 16 (Hi-Fi 78 = 62 + 16).
    private func searchTop(_ insets: EdgeInsets) -> CGFloat {
        insets.top + BeaverUI.Spacing._16
    }

    /// 지도 확대 · 축소 버튼 (Hi-Fi: 49 × 34 칸 두 개, 위 +, 아래 -, 모서리 12의 유리 상자).
    private var zoomControl: some View {
        VStack(spacing: 0) {
            zoomButton(systemImage: "plus", label: "확대", scale: 2)
            Rectangle()
                .fill(BeaverUI.ColorToken.Text.primary.opacity(0.25))
                .frame(width: 28, height: 1)
            zoomButton(systemImage: "minus", label: "축소", scale: 0.5)
        }
        .glassEffect(.regular.interactive(), in: .rect(cornerRadius: 12))
        .sensoryFeedback(.impact(weight: .light), trigger: zoomRequest)
    }

    private func zoomButton(systemImage: String, label: String, scale: Double) -> some View {
        Button {
            zoomRequest = IndoorMapZoomRequest(id: zoomRequest.id + 1, scale: scale)
        } label: {
            Image(systemName: systemImage)
                .font(.system(size: 14, weight: .regular))
                .foregroundStyle(BeaverUI.ColorToken.neutralPrimary)
                .frame(width: 49, height: 34)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }

    /// 검색창 아래 결과 목록. 길면 패널 안에서 스크롤한다.
    private var searchResults: some View {
        ScrollView {
            LazyVStack(spacing: 0) {
                ForEach(store.searchResults) { game in
                    Button {
                        store.send(.searchResultSelected(game))
                    } label: {
                        GameRowView(game: game) {
                            if store.visitLog.isVisited(game) {
                                Image(systemName: "checkmark.circle.fill")
                                    .foregroundStyle(BeaverUI.ColorToken.Button.primaryText, BeaverUI.ColorToken.primaryLight)
                                    .accessibilityLabel("방문함")
                            }
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 8)
                        .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.vertical, 6)
        }
        .frame(maxHeight: 360)
        .fixedSize(horizontal: false, vertical: true)
        .glassEffect(.regular, in: .rect(cornerRadius: Theme.cardRadius))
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
