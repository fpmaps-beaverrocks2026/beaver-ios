import SwiftUI

/// 컴포넌트에 포함된 SETEC 1층 IMDF 지도를 표시합니다.
///
/// Xcode에서 BeaverComponents 패키지의 `IndoorMapComponents` 제품을 iOS 앱 타깃에 추가합니다.
/// 지도 데이터는 패키지가 리소스로 제공합니다.
///
/// ```swift
/// import IndoorMapComponents
///
/// SetecIndoorMapView()
/// ```
///
/// 부스 하나를 보여 주려면 그 부스 공간(IMDF unit)의 id를 넘깁니다.
///
/// ```swift
/// SetecIndoorMapView(highlightedUnitID: boothUnitID)
/// ```
@MainActor
public struct SetecIndoorMapView: View {
    @State private var loadState = LoadState.loading

    private let viewportInsets: UIEdgeInsets
    private let highlightedUnitID: UUID?
    private let selectedArea: SetecMapArea?
    private let focusTrigger: Int
    private let zoomRequest: IndoorMapZoomRequest
    private let booths: [IndoorMapBooth]
    private let adaptsBoothLabelsToZoom: Bool
    private let exhibitionHall: SetecExhibitionHall?
    private let orientationHall: SetecExhibitionHall?
    private let hallZoomScale: Double
    private let route: IndoorMapRoute?
    private let placePins: [IndoorMapPlacePin]
    private let onMapLoaded: ((IndoorMap) -> Void)?
    private let onSelectBooth: ((IndoorMapBooth) -> Void)?
    private let onSelectArea: ((SetecMapArea) -> Void)?
    private let onTapEmptySpace: (() -> Void)?

    /// 헤더나 바텀시트가 지도를 덮을 때 지도 화면을 맞출 여백을 지정합니다.
    /// `highlightedUnitID`를 넘기면 그 공간을 강조하고 그곳으로 지도를 옮깁니다.
    /// 같은 공간을 다시 가운데로 맞추려면 `focusTrigger` 값을 바꿉니다.
    /// 확대 · 축소 버튼을 따로 두려면 누를 때마다 새 `zoomRequest`를 넘깁니다.
    /// `adaptsBoothLabelsToZoom`을 켜면 축척에 따라 번호 범위와 개별 번호를 표시합니다.
    /// `orientationHall`을 넘기면 다른 전시관을 보여줄 때도 지도의 방향을 고정합니다.
    /// 부스를 먼저 찾고, 행사 구역 또는 빈 지도 탭을 알립니다.
    public init(viewportInsets: UIEdgeInsets = .zero, highlightedUnitID: UUID? = nil, focusTrigger: Int = 0,
                zoomRequest: IndoorMapZoomRequest = .none, booths: [IndoorMapBooth] = [],
                adaptsBoothLabelsToZoom: Bool = false,
                exhibitionHall: SetecExhibitionHall? = nil, orientationHall: SetecExhibitionHall? = nil,
                hallZoomScale: Double = 1,
                route: IndoorMapRoute? = nil, placePins: [IndoorMapPlacePin] = [], selectedArea: SetecMapArea? = nil,
                onMapLoaded: ((IndoorMap) -> Void)? = nil, onSelectBooth: ((IndoorMapBooth) -> Void)? = nil,
                onSelectArea: ((SetecMapArea) -> Void)? = nil,
                onTapEmptySpace: (() -> Void)? = nil) {
        self.viewportInsets = viewportInsets
        self.highlightedUnitID = highlightedUnitID
        self.selectedArea = selectedArea
        self.focusTrigger = focusTrigger
        self.zoomRequest = zoomRequest
        self.booths = booths
        self.adaptsBoothLabelsToZoom = adaptsBoothLabelsToZoom
        self.exhibitionHall = exhibitionHall
        self.orientationHall = orientationHall
        self.hallZoomScale = hallZoomScale
        self.route = route
        self.placePins = placePins
        self.onMapLoaded = onMapLoaded
        self.onSelectBooth = onSelectBooth
        self.onSelectArea = onSelectArea
        self.onTapEmptySpace = onTapEmptySpace
    }

    public var body: some View {
        Group {
            switch loadState {
            case .loading:
                ProgressView("세텍 지도 불러오는 중")
            case .loaded(let map):
                IndoorMapView(
                    map: map,
                    markers: [],
                    viewportInsets: viewportInsets,
                    highlightedUnitID: highlightedUnitID,
                    focusTrigger: focusTrigger,
                    zoomRequest: zoomRequest,
                    booths: booths,
                    adaptsBoothLabelsToZoom: adaptsBoothLabelsToZoom,
                    viewportUnitID: exhibitionHall?.unitID,
                    heading: (orientationHall ?? exhibitionHall)?.heading,
                    viewportZoomScale: hallZoomScale,
                    route: route,
                    placePins: placePins,
                    selectedArea: selectedArea,
                    onSelectBooth: onSelectBooth,
                    onSelectArea: onSelectArea,
                    onTapEmptySpace: onTapEmptySpace
                )
            case .failed(let message):
                ContentUnavailableView("세텍 지도를 열 수 없습니다", systemImage: "map", description: Text(message))
            }
        }
        .task { await loadMap() }
    }

    private func loadMap() async {
        guard case .loading = loadState else { return }
        do {
            let map = try await IndoorMap.loadSetec()
            try Task.checkCancellation()
            loadState = .loaded(map)
            onMapLoaded?(map)
        } catch is CancellationError {
            return
        } catch {
            loadState = .failed(error.localizedDescription)
        }
    }

    private enum LoadState {
        case loading
        case loaded(IndoorMap)
        case failed(String)
    }
}
