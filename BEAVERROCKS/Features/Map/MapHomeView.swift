import BeaverDesignSystem
import ComposableArchitecture
import IndoorMapComponents
import SwiftUI

/// 지도 홈. 패키지 `IndoorMapComponents`의 `SetecIndoorMapView`를 그대로 쓴다(좌표 보정 없음).
/// 화면 끝까지 지도를 그리고, 검색창에 가려지는 높이는 `viewportInsets`로 비운다.
/// 검색어가 있으면 검색창 아래에 결과 목록을, 부스를 고르면 안내 카드를 띄운다.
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
                ),
                highlightedUnitID: store.focusedUnitID,
                focusTrigger: store.focusRevision
            )
            // 검색창 바깥(지도)을 누르면 키보드를 내린다. 지도 자체의 탭·이동은 그대로 둔다.
            .simultaneousGesture(TapGesture().onEnded { store.send(.mapTapped) }, isEnabled: store.isSearchFocused)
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
                // 좌우 여백은 기본 탭 바와 같게 맞춘다.
                .padding(.horizontal, Theme.floatingBarSide)
                .padding(.top, insets.top)
                .animation(.snappy, value: store.focusedGame)
                .animation(.snappy, value: store.searchResults.isEmpty)
            }
            .ignoresSafeArea(.container, edges: .vertical)
        }
        // 키보드가 올라와도 지도 크기가 바뀌지 않게 한다 (바뀌면 보이는 범위가 달라진다).
        .ignoresSafeArea(.keyboard)
        .bind($store.isSearchFocused, to: $isSearchFocused)
        .sheet(item: $store.scope(state: \.detail, action: \.detail)) { detailStore in
            GameDetailView(store: detailStore)
        }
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
                .onSubmit { store.send(.searchSubmitted) }
        }
        .padding(.horizontal, 18)
        .frame(height: Theme.searchBarHeight)
        .glassEffect(.regular.interactive(), in: .capsule)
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
