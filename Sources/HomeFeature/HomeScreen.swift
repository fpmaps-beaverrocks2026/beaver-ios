import BeaverDesignSystem
import BottomSheetComponents
import IndoorMapComponents
import SwiftUI

/// 피그마 `홈(지도)` iOS 화면입니다.
///
/// 실내 지도 위에 검색창과 부스 촬영하기 버튼을 올리고, 아래에는 `부스 / 편의시설` 바텀시트와 탭 막대를 둡니다.
/// 검색, 촬영, 부스·편의시설 선택, 길안내 시작, 탭 이동처럼 다른 화면으로 넘어가는 일은 이 화면을 쓰는 곳에서 정합니다.
///
/// ```swift
/// HomeScreen(booths: booths, amenities: amenities, onSearch: showResults, onStartRoute: startRoute)
/// ```
public struct HomeScreen: View {
    /// 접었을 때는 시트 제목, 필터 칩과 첫 카드 윗부분까지 보입니다.
    private static let collapsedSheetHeight: CGFloat = 215
    /// 펼쳤을 때는 부스 카드 두 줄이 다 보입니다.
    private static let expandedSheetHeight: CGFloat = 450
    /// 상태 막대 아래의 검색창이 지도를 가리는 높이입니다.
    private static let headerHeight: CGFloat = 72

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var searchText = ""
    @State private var section = HomeSheetSection.booths
    @State private var boothKind: HomeBoothKind?
    @State private var amenityKind: HomeAmenityKind?
    @State private var isSheetExpanded = false

    private let booths: [HomeBooth]
    private let amenities: [HomeAmenity]
    private let onSearch: (String) -> Void
    private let onOpenCamera: () -> Void
    private let onSelectBooth: (HomeBooth) -> Void
    private let onStartRoute: (HomeBooth) -> Void
    private let onSelectAmenity: (HomeAmenity) -> Void
    private let onSelectTab: (HomeTab) -> Void

    public init(
        booths: [HomeBooth] = HomeBooth.samples,
        amenities: [HomeAmenity] = HomeAmenity.samples,
        onSearch: @escaping (String) -> Void = { _ in },
        onOpenCamera: @escaping () -> Void = {},
        onSelectBooth: @escaping (HomeBooth) -> Void = { _ in },
        onStartRoute: @escaping (HomeBooth) -> Void = { _ in },
        onSelectAmenity: @escaping (HomeAmenity) -> Void = { _ in },
        onSelectTab: @escaping (HomeTab) -> Void = { _ in }
    ) {
        self.booths = booths
        self.amenities = amenities
        self.onSearch = onSearch
        self.onOpenCamera = onOpenCamera
        self.onSelectBooth = onSelectBooth
        self.onStartRoute = onStartRoute
        self.onSelectAmenity = onSelectAmenity
        self.onSelectTab = onSelectTab
    }

    public var body: some View {
        VStack(spacing: 0) {
            mapArea
            HomeTabBar(selection: .map, onSelect: onSelectTab)
        }
        .background(HomePalette.background.ignoresSafeArea())
        .environment(\.colorScheme, .dark)
    }

    private var sheetHeight: CGFloat {
        isSheetExpanded ? Self.expandedSheetHeight : Self.collapsedSheetHeight
    }

    private var filteredBooths: [HomeBooth] {
        guard let boothKind else { return booths }
        return booths.filter { $0.kind == boothKind }
    }

    private var filteredAmenities: [HomeAmenity] {
        guard let amenityKind else { return amenities }
        return amenities.filter { $0.kind == amenityKind }
    }

    private var mapArea: some View {
        GeometryReader { geometry in
            SetecIndoorMapView(
                viewportInsets: UIEdgeInsets(
                    top: geometry.safeAreaInsets.top + Self.headerHeight,
                    left: 0,
                    bottom: Self.collapsedSheetHeight,
                    right: 0
                )
            )
            .ignoresSafeArea(.container, edges: .top)
            .overlay(alignment: .top) { header }
            .overlay(alignment: .bottomTrailing) {
                HomeCameraButton(action: onOpenCamera)
                    .padding(.trailing, BeaverUI.Spacing._16)
                    .padding(.bottom, sheetHeight + BeaverUI.Spacing._16)
                    .animation(reduceMotion ? nil : .easeInOut(duration: 0.25), value: isSheetExpanded)
            }
            .beaverBottomSheet(
                isExpanded: $isSheetExpanded,
                collapsedHeight: Self.collapsedSheetHeight,
                expandedHeight: Self.expandedSheetHeight,
                accessibilityIdentifier: "home-sheet"
            ) {
                sheetContent
            }
        }
    }

    private var header: some View {
        HomeSearchField(text: $searchText) {
            let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
            if !query.isEmpty { onSearch(query) }
        }
        .padding(.horizontal, BeaverUI.Spacing._16)
        .padding(.top, BeaverUI.Spacing._8)
    }

    // MARK: - 바텀시트

    private var sheetContent: some View {
        VStack(alignment: .leading, spacing: 0) {
            Picker("보기", selection: $section) {
                ForEach(HomeSheetSection.allCases) { section in
                    Text(section.rawValue).tag(section)
                }
            }
            .pickerStyle(.segmented)
            .padding(.horizontal, BeaverUI.Spacing._16)
            .padding(.top, BeaverUI.Spacing._4)
            .accessibilityIdentifier("home-sheet-section")

            HStack(alignment: .firstTextBaseline) {
                Text(section == .booths ? "놓치면 아쉬운 부스" : "필요한 편의시설 찾기")
                    .beaverTypography(.body2)
                    .foregroundStyle(HomePalette.textPrimary)
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                Text("총 \(section == .booths ? filteredBooths.count : filteredAmenities.count)개")
                    .beaverTypography(.caption1)
                    .foregroundStyle(HomePalette.textSecondary)
            }
            .padding(.horizontal, BeaverUI.Spacing._16)
            .padding(.top, BeaverUI.Spacing._20)

            switch section {
            case .booths:
                HomeFilterChips(options: HomeBoothKind.allCases, selection: $boothKind)
                    .padding(.top, BeaverUI.Spacing._12)
                boothGrid
                    .padding(.top, BeaverUI.Spacing._12)
            case .amenities:
                HomeFilterChips(options: HomeAmenityKind.allCases, selection: $amenityKind)
                    .padding(.top, BeaverUI.Spacing._12)
                amenityList
                    .padding(.top, BeaverUI.Spacing._12)
            }
        }
    }

    /// 카드를 두 줄로 놓고 옆으로 넘깁니다.
    private var boothGrid: some View {
        ScrollView(.horizontal) {
            LazyHGrid(
                rows: Array(repeating: GridItem(.fixed(HomeBoothCard.size.height), spacing: BeaverUI.Spacing._12), count: 2),
                spacing: BeaverUI.Spacing._8
            ) {
                ForEach(filteredBooths) { booth in
                    HomeBoothCard(
                        booth: booth,
                        onSelect: { onSelectBooth(booth) },
                        onStartRoute: { onStartRoute(booth) }
                    )
                }
            }
            .padding(.horizontal, BeaverUI.Spacing._16)
        }
        .scrollIndicators(.hidden)
        .overlay {
            if filteredBooths.isEmpty {
                emptyMessage("조건에 맞는 부스가 없어요")
            }
        }
    }

    /// 종류별로 제목을 달아 세로로 나열합니다.
    private var amenityList: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 31) {
                ForEach(HomeAmenityKind.allCases) { kind in
                    let items = filteredAmenities.filter { $0.kind == kind }
                    if !items.isEmpty {
                        VStack(alignment: .leading, spacing: 13) {
                            Text(kind.rawValue)
                                .beaverTypography(.body1)
                                .foregroundStyle(.white)
                                .accessibilityAddTraits(.isHeader)
                            ForEach(items) { amenity in
                                HomeAmenityRow(amenity: amenity) { onSelectAmenity(amenity) }
                            }
                        }
                    }
                }
            }
            .padding(.horizontal, BeaverUI.Spacing._16)
            .padding(.bottom, BeaverUI.Spacing._24)
        }
        .scrollIndicators(.hidden)
        .overlay {
            if filteredAmenities.isEmpty {
                emptyMessage("등록된 편의시설이 없어요")
            }
        }
    }

    private func emptyMessage(_ text: String) -> some View {
        Text(text)
            .beaverTypography(.caption1)
            .foregroundStyle(HomePalette.textSecondary)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .padding(.top, BeaverUI.Spacing._24)
    }
}

#Preview {
    HomeScreen()
}
