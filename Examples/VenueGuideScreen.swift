import BeaverDesignSystem
import BottomSheetComponents
import IndoorMapComponents
import SwiftUI

/// 실내 지도, 바텀시트, 공통 버튼과 글자 모양을 한 화면에서 불러오는 예제입니다.
///
/// 앱에서 쓸 때는 위의 세 패키지 제품을 앱에 추가하고 이 파일을 화면 코드와 함께 둡니다.
/// 상위 화면에서 지도 폴더를 읽고 항목의 위치를 준비한 뒤 이 화면을 엽니다.
///
/// ```swift
/// let map = try await IMDFMapLoader().load(directory: mapFolder)
/// let content = IndoorMapContent(map: map, favoritePlacements: placements)
/// ```
///
/// 찜 목록은 상위 화면이 만든 `MapFavoritesStore`를 전달합니다. 여러 화면에 같은 목록을 보여 주려면
/// `MapFavoritesStore(storageKey: "beaver.map.favorites")`를 한 번만 만들고 함께 사용합니다.
///
/// ```swift
/// VenueGuideScreen(
///     content: content,
///     favorites: favorites,
///     sheetStyle: .resizable,
///     onSelectFavoriteItems: showFavoriteItems,
///     onShowFacilities: showFacilities
/// )
/// ```
struct VenueGuideScreen: View {
    /// 접힘과 펼침 두 높이만 쓸지, 손가락을 따라 높이가 바뀌게 할지 고릅니다.
    enum SheetStyle {
        case twoHeights
        case resizable
    }

    private let content: IndoorMapContent
    private let favorites: MapFavoritesStore
    private let sheetStyle: SheetStyle
    private let onSelectFavoriteItems: (Set<String>) -> Void
    private let onShowFacilities: () -> Void

    // 사용자가 이 화면에서 바꿀 수 있는 층, 편의시설 표시, 시트 열림 상태를 여기서 기억합니다.
    @State private var floorID: UUID?
    @State private var showsAmenities = false
    @State private var isSheetExpanded = false
    @State private var presentation = BottomSheetPresentation()

    init(
        content: IndoorMapContent,
        favorites: MapFavoritesStore,
        sheetStyle: SheetStyle = .twoHeights,
        onSelectFavoriteItems: @escaping (Set<String>) -> Void,
        onShowFacilities: @escaping () -> Void
    ) {
        self.content = content
        self.favorites = favorites
        self.sheetStyle = sheetStyle
        self.onSelectFavoriteItems = onSelectFavoriteItems
        self.onShowFacilities = onShowFacilities
    }

    var body: some View {
        switch sheetStyle {
        case .twoHeights:
            // 두 가지 높이로 접고 펼칠 때는 이 방법을 씁니다. 높이는 필요에 맞게 바꿀 수 있습니다.
            mapView.beaverBottomSheet(isExpanded: $isSheetExpanded, collapsedHeight: 120, expandedHeight: 340) {
                VStack(alignment: .leading, spacing: BeaverUI.Spacing._8) {
                    sheetText.foregroundStyle(BeaverUI.ColorToken.neutralPrimary)
                    if isSheetExpanded {
                        facilitiesButton
                    }
                }
                .padding(BeaverUI.Spacing._16)
                .environment(\.colorScheme, .dark)
            }
        case .resizable:
            // 드래그에 따라 높이를 바꿀 때는 본문과 아래쪽 버튼을 따로 넘깁니다.
            mapView.beaverResizableBottomSheet(presentation: $presentation, collapsedHeight: 140) {
                sheetText
                    .padding(BeaverUI.Spacing._16)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            } actions: {
                facilitiesButton
            }
        }
    }

    private var mapView: some View {
        // 지도와 현재 찜 목록을 넘깁니다. 찜 표시를 누르면 그 위치의 항목 번호들이 돌아옵니다.
        IndoorMapView(
            content: content,
            floorID: floorID,
            favoriteIDs: favorites.favoriteIDs,
            showsAmenities: showsAmenities,
            onSelectFavoriteItems: onSelectFavoriteItems
        )
        .overlay(alignment: .topLeading) {
            // 지도와 이 버튼들에 같은 값을 넘기면, 버튼을 눌렀을 때 지도가 바로 바뀝니다.
            VStack(spacing: BeaverUI.Spacing._8) {
                IndoorMapAmenitiesToggle(showsAmenities: $showsAmenities)
                IndoorMapFloorPicker(floors: content.map.floors, selection: $floorID)
            }
            .padding(BeaverUI.Spacing._16)
        }
    }

    private var sheetText: some View {
        // 공통 글자 모양을 적용하면 기기에서 글자 크기를 바꿀 때 함께 바뀝니다.
        Text("층별 시설을 둘러보세요.")
            .beaverTypography(.body2)
    }

    private var facilitiesButton: some View {
        // 디자인 시스템 버튼에 보일 이름과 눌렀을 때 할 일을 전달합니다.
        BeaverUI.UnderlinedButton("시설 목록 보기", action: onShowFacilities)
    }
}
