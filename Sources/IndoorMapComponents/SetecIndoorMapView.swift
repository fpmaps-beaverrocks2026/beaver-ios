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
    private let focusTrigger: Int
    private let zoomRequest: IndoorMapZoomRequest
    private let booths: [IndoorMapBooth]
    private let exhibitionHall: SetecExhibitionHall?
    private let hallZoomScale: Double
    private let route: IndoorMapRoute?
    private let onMapLoaded: ((IndoorMap) -> Void)?
    private let onSelectBooth: ((IndoorMapBooth) -> Void)?

    /// 헤더나 바텀시트가 지도를 덮을 때 지도 화면을 맞출 여백을 지정합니다.
    /// `highlightedUnitID`를 넘기면 그 공간을 강조하고 그곳으로 지도를 옮깁니다.
    /// 같은 공간을 다시 가운데로 맞추려면 `focusTrigger` 값을 바꿉니다.
    /// 확대 · 축소 버튼을 따로 두려면 누를 때마다 새 `zoomRequest`를 넘깁니다.
    public init(viewportInsets: UIEdgeInsets = .zero, highlightedUnitID: UUID? = nil, focusTrigger: Int = 0,
                zoomRequest: IndoorMapZoomRequest = .none, booths: [IndoorMapBooth] = [],
                exhibitionHall: SetecExhibitionHall? = nil, hallZoomScale: Double = 1,
                route: IndoorMapRoute? = nil,
                onMapLoaded: ((IndoorMap) -> Void)? = nil, onSelectBooth: ((IndoorMapBooth) -> Void)? = nil) {
        self.viewportInsets = viewportInsets
        self.highlightedUnitID = highlightedUnitID
        self.focusTrigger = focusTrigger
        self.zoomRequest = zoomRequest
        self.booths = booths
        self.exhibitionHall = exhibitionHall
        self.hallZoomScale = hallZoomScale
        self.route = route
        self.onMapLoaded = onMapLoaded
        self.onSelectBooth = onSelectBooth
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
                    viewportUnitID: exhibitionHall?.unitID,
                    heading: exhibitionHall?.heading,
                    viewportZoomScale: hallZoomScale,
                    route: route,
                    onSelectBooth: onSelectBooth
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
            #if SWIFT_PACKAGE
            let bundledDirectory = Bundle.module.url(forResource: "SETEC", withExtension: "bundle")
            #else
            let bundledDirectory = Bundle(for: ResourceAnchor.self).url(forResource: "SETEC", withExtension: "bundle")
                ?? Bundle.main.url(forResource: "SETEC", withExtension: "bundle")
            #endif
            guard let directory = bundledDirectory else {
                throw IndoorMapLoadError.missingResource("SETEC.bundle")
            }
            let map = try await IMDFMapLoader().load(
                directory: directory.appending(path: "IMDF", directoryHint: .isDirectory)
            )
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

    #if !SWIFT_PACKAGE
    private final class ResourceAnchor: NSObject {}
    #endif
}
