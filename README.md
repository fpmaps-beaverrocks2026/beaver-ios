# Beaver iOS

iOS 26 이상에서 사용할 수 있는 Swift 6.2 패키지입니다. Xcode의 **File → Add Package Dependencies → Add Local**에서 이 저장소를 선택한 뒤 필요한 제품을 앱 타깃에 추가합니다.

| 제품 | 컴포넌트 |
| --- | --- |
| `IndoorMapComponents` | IMDF 로더, 층별 실내 지도, 편의시설과 찜 마커, 층 선택기, 편의시설 토글, 찜 ID 저장소 |
| `BottomSheetComponents` | 길안내 스타일의 2단 바텀시트와 드래그에 따라 높이가 변하는 경로 미리보기 스타일의 바텀시트 |
| `BeaverDesignSystem` | 공통 색, 글자 크기와 간격, 둥근 모서리, 버튼, 제목 영역, 확인 카드 |

## 어느 화면에서 불러오나요?

현재 Beaver에는 앱 화면이 없으며, 이 문서의 `VenueGuideScreen`이 세 제품을 함께 쓰는 예제입니다. 앱에 연결할 때는 전시장 안내처럼 실제 화면을 그리는 Swift 파일에서 필요한 제품을 가져옵니다.

| 필요한 작업 | 화면에서 사용하는 기능 | 확인할 파일 |
| --- | --- | --- |
| 선택한 층과 찜을 지도에 표시 | `IndoorMapView` | [IndoorMapView.swift](Sources/IndoorMapComponents/IndoorMapView.swift) |
| 지도 위에 바텀시트를 배치 | `beaverBottomSheet` 또는 `beaverResizableBottomSheet` | [BottomSheet.swift](Sources/BottomSheetComponents/BottomSheet.swift), [ResizableBottomSheet.swift](Sources/BottomSheetComponents/ResizableBottomSheet.swift) |
| 공통 글자, 색과 버튼을 사용 | `beaverTypography`, `BeaverUI` | [BeaverUI.swift](Sources/BeaverDesignSystem/BeaverUI.swift) |

선택한 층, 편의시설 표시 여부, 시트가 열려 있는지는 사용하는 화면에서 관리합니다. 여러 화면에서 찜을 공유할 때는 상위 화면에서 `MapFavoritesStore(storageKey: "beaver.map.favorites")`를 한 번 만들고 각 화면에 전달합니다.

## 실내 지도

`IMDFMapLoader().load(directory:)`에 압축을 푼 IMDF 1.0.0 디렉터리를 전달합니다. 디렉터리에는 `manifest.json`과 `venue`, `level`, `footprint`, `unit`, `fixture`, `opening` GeoJSON 파일이 필요합니다. `amenity`, `section` 파일이 있으면 함께 읽습니다. 이미 구조화한 지도 데이터가 있다면 `IndoorMap`을 직접 만들 수 있습니다.

지도를 읽은 뒤 `IndoorMapContent(map: map, favoritePlacements: placements)`를 만들어 화면에 넘깁니다. 편의시설 아이콘 후보는 이때 한 번 준비됩니다. 찜할 항목의 위치는 `MapFavoritePlacement`로, 현재 찜 목록은 항목 ID 집합으로 전달합니다. 같은 층과 장소 ID에 있는 찜 항목은 하나의 마커로 표시되며, 마커를 누르면 그 장소의 항목 ID들을 받습니다. 마커를 직접 구성할 때는 `IndoorMapView(map:markers:)`를 쓸 수 있습니다.

```swift
import BeaverDesignSystem
import BottomSheetComponents
import IndoorMapComponents
import SwiftUI

struct VenueGuideScreen: View {
    let content: IndoorMapContent
    let favorites: MapFavoritesStore
    let onSelectFavoriteItems: (Set<String>) -> Void

    @State private var floorID: UUID?
    @State private var showsAmenities = false
    @State private var isSheetExpanded = false

    var body: some View {
        IndoorMapView(
            content: content,
            floorID: floorID,
            favoriteIDs: favorites.favoriteIDs,
            showsAmenities: showsAmenities,
            onSelectFavoriteItems: onSelectFavoriteItems
        )
        .overlay(alignment: .topLeading) {
            VStack(spacing: BeaverUI.Spacing._8) {
                IndoorMapAmenitiesToggle(showsAmenities: $showsAmenities)
                IndoorMapFloorPicker(floors: content.map.floors, selection: $floorID)
            }
            .padding(BeaverUI.Spacing._16)
        }
        .beaverBottomSheet(isExpanded: $isSheetExpanded) {
            Text("층별 시설을 둘러보세요.")
                .beaverTypography(.body2)
                .foregroundStyle(BeaverUI.ColorToken.neutralPrimary)
                .padding(BeaverUI.Spacing._16)
        }
    }
}
```

항목의 찜 버튼에는 `favorites.toggle(itemID)` 또는 `favorites.setFavorite(_:for:)`를 연결합니다. 앱에 자체 찜 목록이 있으면 지도에 그 목록의 항목 ID를 넘겨도 됩니다. 편의시설을 숨긴 상태에서도 계단, 엘리베이터, 찜은 표시됩니다. 지도 마커는 시설 종류별로 기본 SF Symbols를 사용합니다.

## 바텀시트

`beaverBottomSheet`를 지도에 붙이면 화면 아래에 시트를 배치합니다. 접힌 높이와 펼친 높이를 바꾸려면 `collapsedHeight`와 `expandedHeight`를 넘깁니다. 두 높이에는 손잡이 영역이 포함됩니다.

드래그와 함께 높이가 바뀌는 시트가 필요하면 아래처럼 `beaverResizableBottomSheet`를 붙입니다. 화면에 `@State private var presentation = BottomSheetPresentation()`을 두면 됩니다.

```swift
map.beaverResizableBottomSheet(presentation: $presentation) {
    Text("층별 시설을 둘러보세요.")
} actions: {
    Button("시설 보기", action: showFacilities)
}
```

시트의 너비와 최대 높이는 기능을 붙인 화면에서 구합니다. 본문을 스크롤할 수 있다면 맨 위가 보이는지 `presentation.isContentAtTop`에 기록합니다. 접힌 시트가 가리는 높이는 `onCoveredHeightChange`로 받을 수 있습니다. 홈 표시줄까지 시트를 늘리거나 위치를 직접 배치할 때는 `BottomSheet` 또는 `ResizableBottomSheet`를 사용합니다.

## 디자인 시스템

`import BeaverDesignSystem`으로 가져온 뒤 `BeaverUI`에서 색상, 글자, 간격과 모서리 값을 고릅니다. POSTECH Library의 `PobookUI`에서 쓰던 값과 이름을 유지해 `BeaverUI.ColorToken.primaryLight`, `BeaverUI.Spacing._16`처럼 사용할 수 있습니다.

`beaverTypography`는 글자 굵기와 크기, 글자 간격을 함께 적용하며 기기의 글자 크기 설정을 따릅니다. 앱에 Pretendard가 이미 등록되어 있으면 사용하고, 그 외에는 iOS 기본 글꼴로 표시합니다. 위치나 숫자를 좁은 지도 그림에 넣을 때는 `scaling: .fixed`로 크기를 고정할 수 있습니다.

```swift
import BeaverDesignSystem
import SwiftUI

struct VenueIntroduction: View {
    let onClose: () -> Void
    let onSkip: () -> Void

    var body: some View {
        VStack(spacing: BeaverUI.Spacing._16) {
            BeaverUI.DismissibleHeader(
                title: "전시장 안내",
                subtitle: "층별 시설을 둘러보세요.",
                onClose: onClose
            )
            Text("방문 전에 운영 시간을 확인해 주세요.")
                .beaverTypography(.body2)
            BeaverUI.UnderlinedButton("다음에 보기", action: onSkip)
        }
    }
}
```

`GlassIconButton`에는 버튼 이름과 SF Symbol을 넘깁니다. `HeaderBackground`는 지도 위의 제목 뒷부분을 흐리게 합니다. `ConfirmationCard`에는 안내 문구, 버튼 이름 두 개와 각 버튼을 눌렀을 때 할 일을 넘깁니다.

지도 표시, 마커 동작, 바텀시트와 디자인 시스템은 [POSTECH Library](https://github.com/adap-c6-fingerprint/postech-library/tree/c28a06e32434d0ccf8dccdc2a03ff1140757e379)의 구현을 기반으로 합니다.
