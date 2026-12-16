import BeaverDesignSystem
import ComposableArchitecture
import SwiftUI

/// 지도 시트 내용: 부스 · 편의시설 토글 아래에 고른 목록을 보여준다.
///
/// 필터를 바꾸면 목록을 처음으로 되돌리고 새 카드가 살짝 밀려 들어오며 나타난다 (App Store · 지도 앱의 필터 전환과 같은 방식).
/// 개수는 숫자가 굴러가듯 바뀐다.
struct MapSheetContentView: View {
    @Bindable var store: StoreOf<MapHomeFeature>
    /// 시트를 펼쳤는지. 접힌 동안에는 세로 목록이 스크롤되지 않고 시트가 끌린다.
    let isExpanded: Bool
    let availableFacilities: [MapFacility]
    /// 부스 카드 목록에 쓸 수 있는 세로 공간. 펼친 시트 높이 기준이다.
    @State private var gridAreaHeight: CGFloat = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(alignment: .leading, spacing: BeaverUI.Spacing._20) {
            Picker("지도 목록", selection: $store.sheetTab.animation(Motion.resolved(Motion.settle, reduceMotion: reduceMotion))) {
                ForEach(MapHomeFeature.SheetTab.allCases, id: \.self) { tab in
                    Text(tab.title).tag(tab)
                }
            }
            .pickerStyle(.segmented)
            .padding(.horizontal, BeaverUI.Spacing._16)

            ZStack(alignment: .top) {
                switch store.sheetTab {
                case .booths:
                    booths.transition(.swapFade)
                case .facilities:
                    facilities.transition(.swapFade)
                }
            }
        }
        .padding(.top, BeaverUI.Spacing._8)
    }

    // MARK: - 부스

    private var booths: some View {
        let games = store.filteredGames
        return VStack(alignment: .leading, spacing: BeaverUI.Spacing._12) {
            SheetSectionHeader(title: "놓치면 아쉬운 부스", count: games.count)
            FilterChipRow(options: MapHomeFeature.BoothFilter.options, title: \.title, selection: $store.boothFilter) {
                sortMenu
            }
            .padding(.horizontal, BeaverUI.Spacing._16)

            // 카드 여러 줄을 가로로 넘겨 본다. 필터 · 정렬이 바뀌면 처음부터 다시 보여준다.
            // 시트는 높이를 바꾸지 않고 위치만 옮기므로, 펼친 높이에 들어가는 만큼 줄을 깔아 두면
            // 접혔을 때는 위 두 줄만 보이고 끌어올리면 아래 줄이 이어서 드러난다.
            let rowCount = Self.rowCount(fitting: gridAreaHeight)
            ScrollView(.horizontal) {
                LazyHGrid(rows: Array(repeating: GridItem(.fixed(Self.cardHeight), spacing: Self.rowSpacing),
                                      count: rowCount),
                          spacing: BeaverUI.Spacing._8) {
                    ForEach(games) { game in
                        BoothBannerCard(game: game, height: Self.cardHeight) {
                            BoothCardButton(kind: .findBooth) { store.send(.findBoothButtonTapped(game)) }
                        }
                        .onTap(hint: "부스 정보를 엽니다") { store.send(.boothCardTapped(game)) }
                        .frame(width: Self.cardWidth)
                    }
                }
                .scrollTargetLayout()
                .padding(.horizontal, BeaverUI.Spacing._16)
            }
            .scrollIndicators(.hidden)
            .scrollTargetBehavior(.viewAligned)
            // 가로 스크롤은 세로로 늘어나므로 카드 줄 높이로 고정한다.
            .frame(height: Self.gridHeight(rows: rowCount))
            // 남은 세로 공간을 재서 몇 줄이 들어가는지 정한다.
            .frame(maxHeight: .infinity, alignment: .top)
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { gridAreaHeight = $0 }
            .padding(.top, BeaverUI.Spacing._4)
            .id(ListIdentity(filter: store.boothFilter, sort: store.boothSort))
            .transition(listChange)
        }
    }

    /// 필터 · 정렬이 바뀔 때 목록 교체. 새 카드는 오른쪽에서 살짝 밀려 들어오고, 이전 카드는 더 빨리 흐려진다.
    /// 동작 줄이기에서는 밀려 들어오지 않고 페이드만 한다.
    private var listChange: AnyTransition {
        guard !reduceMotion else { return .opacity.animation(Motion.reduced) }
        return .asymmetric(insertion: .opacity.combined(with: .offset(x: 32)).animation(Motion.present),
                           removal: .opacity.animation(Motion.exit))
    }

    /// Hi-Fi 부스 카드 크기 (278 × 120).
    private static let cardWidth: CGFloat = 278
    private static let cardHeight: CGFloat = 120
    /// 카드 줄 사이 간격.
    private static let rowSpacing: CGFloat = BeaverUI.Spacing._12

    /// 주어진 높이에 온전히 들어가는 카드 줄 수. 최소 두 줄.
    private static func rowCount(fitting height: CGFloat) -> Int {
        max(2, Int((height + rowSpacing) / (cardHeight + rowSpacing)))
    }

    private static func gridHeight(rows: Int) -> CGFloat {
        CGFloat(rows) * cardHeight + CGFloat(rows - 1) * rowSpacing
    }

    /// 칩 앞 원형 정렬 버튼 (Hi-Fi의 필터 아이콘).
    private var sortMenu: some View {
        Menu {
            Picker("정렬", selection: $store.boothSort.animation(Motion.resolved(Motion.settle, reduceMotion: reduceMotion))) {
                ForEach(MapHomeFeature.BoothSort.allCases, id: \.self) { sort in
                    Text(sort.title).tag(sort)
                }
            }
        } label: {
            Image(systemName: "line.3.horizontal.decrease")
                .font(.system(size: 15))
                .foregroundStyle(BeaverUI.ColorToken.Text.onOverlay)
                .frame(width: FilterChipLabel.height, height: FilterChipLabel.height)
                .background(FilterChipLabel.background, in: .circle)
                .contentShape(.circle)
        }
        .accessibilityLabel("정렬")
    }

    /// 필터 · 정렬이 바뀌면 목록을 새로 만든다 (스크롤 위치 초기화 + 전환 효과).
    private struct ListIdentity: Hashable {
        let filter: MapHomeFeature.BoothFilter
        let sort: MapHomeFeature.BoothSort
    }

    // MARK: - 편의시설

    private var facilities: some View {
        let items = availableFacilities.filter { store.facilityFilter == .all || $0.category == store.facilityFilter }
        let sections = MapFacility.Category.allCases.filter { $0 != .all }
            .compactMap { category -> (MapFacility.Category, [MapFacility])? in
                let rows = items.filter { $0.category == category }
                return rows.isEmpty ? nil : (category, rows)
            }
        return VStack(alignment: .leading, spacing: BeaverUI.Spacing._12) {
            SheetSectionHeader(title: "필요한 편의시설 찾기", count: items.count)
            FilterChipRow(options: MapFacility.Category.allCases, title: \.title, selection: $store.facilityFilter)
                .padding(.horizontal, BeaverUI.Spacing._16)
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 31) {
                    if sections.isEmpty {
                        Text("편의시설 정보를 준비하고 있어요")
                            .beaverTypography(.body2.weight(.regular))
                            .foregroundStyle(BeaverUI.ColorToken.Text.secondary)
                            .frame(maxWidth: .infinity, minHeight: 80)
                    }
                    ForEach(sections, id: \.0) { category, rows in
                        VStack(alignment: .leading, spacing: 13) {
                            Text(category.title)
                                .beaverTypography(.body1)
                                .foregroundStyle(.white)
                                .accessibilityAddTraits(.isHeader)
                            ForEach(rows) { FacilityRowView(facility: $0) }
                        }
                    }
                }
                .padding(.horizontal, BeaverUI.Spacing._16)
                .padding(.bottom, BeaverUI.Spacing._16)
            }
            .padding(.top, BeaverUI.Spacing._4)
            .scrollIndicators(.hidden)
            // 접힌 동안에는 목록 대신 시트가 끌리게 한다.
            .scrollDisabled(!isExpanded)
            .id(store.facilityFilter)
            .transition(.swapFade)
        }
    }
}

/// 시트 구역 제목과 오른쪽 「총 n개」.
private struct SheetSectionHeader: View {
    let title: String
    let count: Int

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            // Hi-Fi: 제목 Body 2(16 Medium), 개수 Caption 1(14 Regular).
            Text(title)
                .beaverTypography(.body2)
                .foregroundStyle(BeaverUI.ColorToken.Text.onOverlay)
                .accessibilityAddTraits(.isHeader)
            Spacer()
            Text("총 \(count)개")
                .beaverTypography(.caption1)
                .foregroundStyle(BeaverUI.ColorToken.Text.onOverlaySecondary)
                .contentTransition(.numericText(value: Double(count)))
        }
        .padding(.horizontal, BeaverUI.Spacing._16)
    }
}

/// 편의시설 한 줄: 테두리 상자 안에 이름 + 찾아가는 길.
struct FacilityRowView: View {
    let facility: MapFacility

    var body: some View {
        HStack(spacing: BeaverUI.Spacing._4) {
            Text(facility.name)
                .beaverTypography(.body2)
                .foregroundStyle(BeaverUI.ColorToken.Text.onOverlay)
            if let location = facility.location {
                Text(location)
                    .beaverTypography(.caption2)
                    .foregroundStyle(BeaverUI.ColorToken.Text.onOverlaySecondary)
            }
            Spacer(minLength: 0)
        }
        .lineLimit(1)
        .padding(.horizontal, BeaverUI.Spacing._16)
        .padding(.vertical, BeaverUI.Spacing._10)
        .frame(minHeight: 45)
        .overlay {
            RoundedRectangle(cornerRadius: BeaverUI.Radius.floorAmenitiesToggle)
                .strokeBorder(BeaverUI.ColorToken.Surface.outline, lineWidth: 1)
        }
        .accessibilityElement(children: .combine)
    }
}
