import MapKit
import SwiftUI

/// 도면에 그릴 통로 좌표, 부스 공간과 표시 색.
public struct IndoorMapRoute: Equatable {
    public let startUnitID: UUID?
    public let destinationUnitID: UUID?
    public let polyline: [IndoorMapCoordinate]?
    let startLabel: String
    let lineColor: UIColor
    let startColor: UIColor
    let destinationColor: UIColor
    let startStrokeColor: UIColor
    let destinationStrokeColor: UIColor
    let pinTextColor: UIColor
    let showsCurrentLocation: Bool

    public init(startUnitID: UUID?, destinationUnitID: UUID?,
                polyline: [IndoorMapCoordinate]? = nil,
                startLabel: String, lineColor: UIColor, startColor: UIColor, destinationColor: UIColor,
                startStrokeColor: UIColor? = nil, destinationStrokeColor: UIColor? = nil,
                pinTextColor: UIColor = .white, showsCurrentLocation: Bool = false) {
        self.startUnitID = startUnitID
        self.destinationUnitID = destinationUnitID
        self.polyline = polyline
        self.startLabel = startLabel
        self.lineColor = lineColor
        self.startColor = startColor
        self.destinationColor = destinationColor
        self.startStrokeColor = startStrokeColor ?? startColor
        self.destinationStrokeColor = destinationStrokeColor ?? destinationColor
        self.pinTextColor = pinTextColor
        self.showsCurrentLocation = showsCurrentLocation
    }

    func drawingPath(from start: IndoorMapCoordinate?, to destination: IndoorMapCoordinate?)
        -> (points: [IndoorMapCoordinate], cameraGeometry: IndoorMapGeometry)? {
        if let polyline, !polyline.isEmpty {
            // 통로와 부스 중심의 핀이 모두 보이도록 화면을 맞춘다.
            let cameraPoints = polyline + [start, destination].compactMap { $0 }
            return (polyline, .lineString(cameraPoints))
        }
        guard let start, let destination else { return nil }
        let points = [start, destination]
        return (points, .lineString(points))
    }
}

/// 선택한 층의 실내 지도와 시설, 찜 표시를 보여 줍니다.
/// 편의시설을 숨겨도 계단, 엘리베이터와 찜은 표시합니다.
/// 강조할 공간(`highlightedUnitID`)을 넘기면 그 공간이 있는 층을 열고, 공간을 강조색으로 칠한 뒤 그곳으로 지도를 옮깁니다.
///
/// 준비한 지도와 표시 목록을 넘기고, 찜 표시를 눌렀을 때 어떤 항목을 보여 줄지 정합니다.
/// 아래 예제의 `floorID`에는 현재 선택한 층을 넣습니다. 층을 정하지 않으면 목록의 첫 층을 엽니다.
///
/// ```swift
/// IndoorMapView(map: map, floorID: floorID, markers: markers) { marker in
///     showFavorites(marker.favoriteIDs)
/// }
/// ```
@MainActor
public struct IndoorMapView: View {
    private let map: IndoorMap
    private let floorID: UUID?
    private let markers: [IndoorMapMarker]
    private let showsAmenities: Bool
    private let hiddenFavoriteMarkerIDs: Set<String>
    private let viewportInsets: UIEdgeInsets
    private let highlightedUnitID: UUID?
    private let focusTrigger: Int
    private let zoomRequest: IndoorMapZoomRequest
    private let booths: [IndoorMapBooth]
    private let adaptsBoothLabelsToZoom: Bool
    private let viewportUnitID: UUID?
    private let heading: Double?
    private let viewportZoomScale: Double
    private let route: IndoorMapRoute?
    private let placePins: [IndoorMapPlacePin]
    private let selectedArea: SetecMapArea?
    private let onSelectBooth: ((IndoorMapBooth) -> Void)?
    private let onSelectArea: ((SetecMapArea) -> Void)?
    private let onTapEmptySpace: (() -> Void)?
    private let onSelectFavorite: (IndoorMapMarker) -> Void

    /// 미리 준비한 지도와 현재 찜 목록을 넘깁니다.
    /// 찜 표시를 누르면 그곳에 있는 찜 항목의 번호를 받습니다.
    ///
    /// ```swift
    /// IndoorMapView(content: content, floorID: floorID, favoriteIDs: favorites.favoriteIDs) { ids in
    ///     showFavorites(ids)
    /// }
    /// ```
    public init(
        content: IndoorMapContent,
        floorID: UUID? = nil,
        favoriteIDs: Set<String> = [],
        showsAmenities: Bool = false,
        hiddenFavoriteMarkerIDs: Set<String> = [],
        viewportInsets: UIEdgeInsets = .zero,
        highlightedUnitID: UUID? = nil,
        focusTrigger: Int = 0,
        zoomRequest: IndoorMapZoomRequest = .none,
        onTapEmptySpace: (() -> Void)? = nil,
        onSelectFavoriteItems: @escaping (Set<String>) -> Void = { _ in }
    ) {
        self.init(
            map: content.map,
            floorID: floorID,
            markers: content.markers(favoriteIDs: favoriteIDs),
            showsAmenities: showsAmenities,
            hiddenFavoriteMarkerIDs: hiddenFavoriteMarkerIDs,
            viewportInsets: viewportInsets,
            highlightedUnitID: highlightedUnitID,
            focusTrigger: focusTrigger,
            zoomRequest: zoomRequest,
            onTapEmptySpace: onTapEmptySpace,
            onSelectFavorite: { onSelectFavoriteItems($0.favoriteIDs) }
        )
    }

    /// 지도, 보여 줄 층, 지도에 표시할 항목을 넘깁니다.
    /// 찜 표시를 눌렀을 때 할 일과 화면 아래 창처럼 지도를 가리는 부분의 여백도 정할 수 있습니다.
    /// `highlightedUnitID`에는 강조할 공간(IMDF unit)의 id를 넣습니다. 지도에 없는 id면 강조하지 않습니다.
    /// `placePins`가 바뀌면 현재 층의 핀이 한 화면에 들어오도록 맞춥니다.
    /// `adaptsBoothLabelsToZoom`을 켜면 축척에 따라 번호 범위와 개별 번호를 표시합니다.
    /// 부스나 행사 구역이 없는 곳을 한 번 누르면 `onTapEmptySpace`를 호출합니다.
    public init(
        map: IndoorMap,
        floorID: UUID? = nil,
        markers: [IndoorMapMarker],
        showsAmenities: Bool = false,
        hiddenFavoriteMarkerIDs: Set<String> = [],
        viewportInsets: UIEdgeInsets = .zero,
        highlightedUnitID: UUID? = nil,
        focusTrigger: Int = 0,
        zoomRequest: IndoorMapZoomRequest = .none,
        booths: [IndoorMapBooth] = [],
        adaptsBoothLabelsToZoom: Bool = false,
        viewportUnitID: UUID? = nil,
        heading: Double? = nil,
        viewportZoomScale: Double = 1,
        route: IndoorMapRoute? = nil,
        placePins: [IndoorMapPlacePin] = [],
        selectedArea: SetecMapArea? = nil,
        onSelectBooth: ((IndoorMapBooth) -> Void)? = nil,
        onSelectArea: ((SetecMapArea) -> Void)? = nil,
        onTapEmptySpace: (() -> Void)? = nil,
        onSelectFavorite: @escaping (IndoorMapMarker) -> Void = { _ in }
    ) {
        self.map = map
        self.floorID = floorID
        self.markers = markers
        self.showsAmenities = showsAmenities
        self.hiddenFavoriteMarkerIDs = hiddenFavoriteMarkerIDs
        self.viewportInsets = viewportInsets
        self.highlightedUnitID = highlightedUnitID
        self.focusTrigger = focusTrigger
        self.zoomRequest = zoomRequest
        self.booths = booths
        self.adaptsBoothLabelsToZoom = adaptsBoothLabelsToZoom
        self.viewportUnitID = viewportUnitID
        self.heading = heading
        self.viewportZoomScale = viewportZoomScale
        self.route = route
        self.placePins = placePins
        self.selectedArea = selectedArea
        self.onSelectBooth = onSelectBooth
        self.onSelectArea = onSelectArea
        self.onTapEmptySpace = onTapEmptySpace
        self.onSelectFavorite = onSelectFavorite
    }

    public var body: some View {
        let highlightedUnit = (highlightedUnitID ?? selectedArea?.unitID).flatMap { id in
            map.features.first { $0.kind == .unit && $0.sourceID == id }
        }
        // 강조할 공간이 있으면 그 공간의 층을 연다.
        let floor = map.floors.first { $0.id == highlightedUnit?.floorID }
            ?? map.floors.first { $0.id == floorID } ?? map.floors.first
        let visibleMarkers = markers.filter { marker in
            marker.floorID == floor?.id && marker.coordinate.isValid
                && (showsAmenities || marker.kind.isAlwaysVisible)
                && (marker.kind != .favorite || !hiddenFavoriteMarkerIDs.contains(marker.id))
        }
        let viewportUnit = viewportUnitID.flatMap { id in
            map.features.first { $0.kind == .unit && $0.sourceID == id && $0.floorID == floor?.id }
        }
        MapSurface(map: map, floor: floor, markers: visibleMarkers, highlightedUnit: highlightedUnit,
                   focusTrigger: focusTrigger, zoomRequest: zoomRequest, viewportInsets: viewportInsets,
                   booths: booths, adaptsBoothLabelsToZoom: adaptsBoothLabelsToZoom, viewportUnit: viewportUnit,
                   heading: heading, viewportZoomScale: viewportZoomScale,
                   route: route, placePins: placePins, selectedArea: selectedArea,
                   onSelectBooth: onSelectBooth, onSelectArea: onSelectArea,
                   onTapEmptySpace: onTapEmptySpace, onSelectFavorite: onSelectFavorite)
    }
}

/// 화면에 지도를 올리고 층이나 표시가 바뀌면 지도에 반영합니다.
private struct MapSurface: UIViewRepresentable {
    let map: IndoorMap
    let floor: IndoorMapFloor?
    let markers: [IndoorMapMarker]
    let highlightedUnit: IndoorMapElement?
    let focusTrigger: Int
    let zoomRequest: IndoorMapZoomRequest
    let viewportInsets: UIEdgeInsets
    let booths: [IndoorMapBooth]
    let adaptsBoothLabelsToZoom: Bool
    let viewportUnit: IndoorMapElement?
    let heading: Double?
    let viewportZoomScale: Double
    let route: IndoorMapRoute?
    let placePins: [IndoorMapPlacePin]
    let selectedArea: SetecMapArea?
    let onSelectBooth: ((IndoorMapBooth) -> Void)?
    let onSelectArea: ((SetecMapArea) -> Void)?
    let onTapEmptySpace: (() -> Void)?
    let onSelectFavorite: (IndoorMapMarker) -> Void

    /// 지도를 옮길 수 있는 범위. 건물 바깥으로 이만큼(미터)까지만 나갈 수 있습니다.
    static let cameraBoundaryMarginMeters = 30.0
    /// 가장 멀리 축소했을 때 카메라 거리. 건물의 긴 변에 이 배수를 곱합니다.
    static let maxZoomOutBuildingRatio = 4.0
    /// 강조한 공간으로 옮길 때 화면에 담을 최소 너비(미터). 주변 부스가 함께 보이게 합니다.
    static let highlightFocusMeters = 40.0

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> LayoutMapView {
        let view = LayoutMapView()
        view.delegate = context.coordinator
        context.coordinator.installSelectionGesture(in: view)
        view.onLayout = { [weak coordinator = context.coordinator] view in
            coordinator?.layout(in: view)
            coordinator?.refreshRoutePath(in: view)
        }
        view.overrideUserInterfaceStyle = .dark
        let configuration = MKStandardMapConfiguration(elevationStyle: .flat)
        configuration.pointOfInterestFilter = .excludingAll
        view.preferredConfiguration = configuration
        view.isScrollEnabled = true
        view.isZoomEnabled = true
        view.showsCompass = false
        view.showsScale = false
        view.setCameraZoomRange(
            MKMapView.CameraZoomRange(minCenterCoordinateDistance: 5, maxCenterCoordinateDistance: 5_000),
            animated: false
        )
        view.accessibilityIdentifier = "indoor-map"
        return view
    }

    func updateUIView(_ view: LayoutMapView, context: Context) {
        context.coordinator.update(self, in: view)
    }

    static func dismantleUIView(_ view: LayoutMapView, coordinator: Coordinator) {
        view.delegate = nil
        view.onLayout = nil
    }

    @MainActor
    final class Coordinator: NSObject, MKMapViewDelegate, UIGestureRecognizerDelegate {
        private let annotations = IndoorMapAnnotationController()
        private var renderedMap: IndoorMap?
        private var renderedFloorID: UUID?
        private var renderedHighlightID: UUID?
        private var renderedArea: SetecMapArea?
        private var renderedFocusTrigger = 0
        private var renderedViewportUnitID: UUID?
        private var renderedRoute: IndoorMapRoute?
        private var routeCoordinates: [CLLocationCoordinate2D] = []
        private var routePins: [IndoorMapRoutePin] = []
        private var routeGeometry: IndoorMapGeometry?
        private var renderedPlacePins: [IndoorMapPlacePin] = []
        private var placePinAnnotations: [IndoorMapPlacePinAnnotation] = []
        private var pinnedUnitIDs: Set<UUID> = []
        private var renderedBooths: [IndoorMapBooth] = []
        private var boothAnnotations: [IndoorMapBoothAnnotation] = []
        private var boothLabelLayout: IndoorMapBoothLabelLayout?
        private var boothLabelScale = 0.0
        private var lastLayoutSize = CGSize.zero
        private var areaLabels: [IndoorMapAreaLabel] = []
        private var selectableAreas: [(area: SetecMapArea, geometry: IndoorMapGeometry)] = []
        private var backgroundTiles: IndoorMapBackgroundTiles?
        private var renderedZoomRequestID = IndoorMapZoomRequest.none.id
        private var animatesPendingCamera = false
        private var viewportInsets = UIEdgeInsets.zero
        private var pendingCameraGeometry: IndoorMapGeometry?
        private var pendingFocus = false
        private var pendingPlacePinFit = false
        private var pendingHeading: Double?
        private var viewportZoomScale = 1.0
        private var styles: [ObjectIdentifier: IndoorOverlayStyle] = [:]
        private var onSelectFavorite: ((IndoorMapMarker) -> Void)?
        private var onSelectBooth: ((IndoorMapBooth) -> Void)?
        private var onSelectArea: ((SetecMapArea) -> Void)?
        private var onTapEmptySpace: (() -> Void)?

        func update(_ surface: MapSurface, in view: LayoutMapView) {
            onSelectFavorite = surface.onSelectFavorite
            onSelectBooth = surface.onSelectBooth
            onSelectArea = surface.onSelectArea
            onTapEmptySpace = surface.onTapEmptySpace
            viewportInsets = surface.viewportInsets
            viewportZoomScale = surface.viewportZoomScale
            let mapChanged = renderedMap != surface.map
            let floorChanged = renderedFloorID != surface.floor?.id
            let highlightChanged = renderedHighlightID != surface.highlightedUnit?.sourceID
            let areaChanged = renderedArea != surface.selectedArea
            renderedArea = surface.selectedArea
            let focusTriggered = renderedFocusTrigger != surface.focusTrigger
            let viewportChanged = renderedViewportUnitID != surface.viewportUnit?.sourceID
            let boothsChanged = renderedBooths != surface.booths
            let routeChanged = renderedRoute != surface.route
            let placePinsChanged = mapChanged || floorChanged || renderedPlacePins != surface.placePins
            let boothGeometryChanged = mapChanged || floorChanged || boothsChanged
            let labelModeChanged = surface.adaptsBoothLabelsToZoom != (boothLabelLayout != nil)
            if boothGeometryChanged { updateBooths(surface, in: view) }
            if labelModeChanged || (surface.adaptsBoothLabelsToZoom && boothGeometryChanged) {
                let oldGroups = boothLabelLayout?.groups ?? []
                boothLabelLayout = surface.adaptsBoothLabelsToZoom ? .init(booths: boothAnnotations) : nil
                updateBoothLabelScale(in: view)
                view.removeAnnotations(oldGroups)
                view.addAnnotations(boothLabelLayout?.groups ?? [])
                refreshBoothLabels(in: view, configure: labelModeChanged)
            }
            let redraw = boothGeometryChanged || highlightChanged || areaChanged
            if redraw { render(surface, in: view) }
            if redraw || routeChanged { updateRoute(surface, in: view) }
            let placePinGeometry = placePinsChanged ? updatePlacePins(surface, in: view) : nil
            let cameraInputsChanged = redraw || focusTriggered || viewportChanged || routeChanged
            if cameraInputsChanged || placePinsChanged {
                if mapChanged { applyCameraLimits(for: surface.map, in: view) }
                let highlightedBooth = boothAnnotations.contains { $0.booth.unitID == surface.highlightedUnit?.sourceID }
                if cameraInputsChanged, let routeGeometry {
                    requestCameraFit(to: routeGeometry, focus: true, animated: renderedMap != nil)
                } else if let unit = surface.highlightedUnit,
                   focusTriggered || mapChanged || viewportChanged
                    || (highlightChanged && !highlightedBooth && surface.selectedArea == nil) {
                    // 이미 보던 지도면 강조한 공간으로 부드럽게 옮긴다.
                    requestCameraFit(to: unit.geometry, focus: true, animated: renderedMap != nil)
                } else if let placePinGeometry, surface.route == nil, surface.highlightedUnit == nil {
                    requestCameraFit(to: placePinGeometry, focus: true, animated: true, fitsPlacePins: true)
                } else if mapChanged || floorChanged || viewportChanged || routeChanged {
                    requestCameraFit(to: surface.viewportUnit?.geometry ?? surface.floor?.geometry
                                     ?? surface.map.venue.geometry)
                } else if pendingPlacePinFit, placePinsChanged || highlightChanged {
                    pendingCameraGeometry = nil
                    pendingPlacePinFit = false
                }
                pendingHeading = surface.heading
                renderedMap = surface.map
                renderedFloorID = surface.floor?.id
                renderedHighlightID = surface.highlightedUnit?.sourceID
                renderedFocusTrigger = surface.focusTrigger
                renderedViewportUnitID = surface.viewportUnit?.sourceID
                renderedBooths = surface.booths
                if highlightChanged { refreshBoothLabels(in: view, configure: true) }
                if areaChanged {
                    for area in areaLabels {
                        guard let label = view.view(for: area) as? IndoorMapAreaLabelView else { continue }
                        configureArea(label, annotation: area, in: view)
                    }
                }
                view.setNeedsLayout()
            }
            if surface.zoomRequest.id != renderedZoomRequestID {
                renderedZoomRequestID = surface.zoomRequest.id
                // 카메라 거리를 배율만큼 줄이거나 늘린다 (확대 범위 제한은 지도가 지킨다).
                let camera = view.camera.copy() as! MKMapCamera
                camera.centerCoordinateDistance /= max(surface.zoomRequest.scale, 0.01)
                view.setCamera(camera, animated: true)
            }
            annotations.update(surface.markers, in: view)
            if redraw || placePinsChanged { refreshAreaLabels(in: view) }
        }

        private func updatePlacePins(_ surface: MapSurface, in view: MKMapView) -> IndoorMapGeometry? {
            renderedPlacePins = surface.placePins
            view.removeAnnotations(placePinAnnotations)
            placePinAnnotations = surface.placePins.flatMap { pin in
                pin.anchors(in: surface.map, floorID: surface.floor?.id).map {
                    IndoorMapPlacePinAnnotation(anchor: $0, pin: pin)
                }
            }
            pinnedUnitIDs = Set(placePinAnnotations.flatMap { $0.pin.unitIDs })
            view.addAnnotations(placePinAnnotations)

            let anchors = placePinAnnotations.map(\.anchor)
            guard let first = anchors.first else { return nil }
            return anchors.count == 1 ? .point(first) : .lineString(anchors)
        }

        private func updateRoute(_ surface: MapSurface, in view: LayoutMapView) {
            view.removeAnnotations(routePins)
            routeCoordinates = []
            routePins = []
            routeGeometry = nil
            renderedRoute = surface.route
            guard let route = surface.route else {
                view.routePath.removeFromSuperview()
                return
            }

            let units = Dictionary(uniqueKeysWithValues: surface.map.features.lazy
                .filter { $0.kind == .unit && $0.floorID == surface.floor?.id }
                .map { ($0.sourceID, $0.geometry) })

            func center(of id: UUID) -> IndoorMapCoordinate? {
                guard let geometry = units[id] else { return nil }
                let rect = MapKitGeometry.mapRect(for: geometry)
                guard !rect.isNull else { return nil }
                let center = MKMapPoint(x: rect.midX, y: rect.midY).coordinate
                return IndoorMapCoordinate(latitude: center.latitude, longitude: center.longitude)
            }

            let start = route.startUnitID.flatMap(center)
            let destination = route.destinationUnitID.flatMap(center)
            if let start {
                routePins.append(IndoorMapRoutePin(coordinate: start.clCoordinate,
                                                   label: route.startLabel,
                                                   kind: route.showsCurrentLocation ? .currentLocation : .endpoint,
                                                   fillColor: route.startColor,
                                                   strokeColor: route.startStrokeColor,
                                                   textColor: route.pinTextColor))
            }
            if let destination {
                routePins.append(IndoorMapRoutePin(coordinate: destination.clCoordinate,
                                                   label: "도착", kind: .endpoint,
                                                   fillColor: route.destinationColor,
                                                   strokeColor: route.destinationStrokeColor,
                                                   textColor: route.pinTextColor))
            }
            if let path = route.drawingPath(from: start, to: destination) {
                routeGeometry = path.cameraGeometry
                routeCoordinates = path.points.map(\.clCoordinate)
            }
            view.addAnnotations(routePins)
            refreshRoutePath(in: view)
        }

        func refreshRoutePath(in view: LayoutMapView) {
            let path = view.routePath
            guard routeCoordinates.count >= 2, let route = renderedRoute else {
                path.removeFromSuperview()
                return
            }
            if path.superview == nil { view.addSubview(path) }
            path.frame = view.bounds
            let points = routeCoordinates.map { view.convert($0, toPointTo: view) }
            let pins = routePins.compactMap { pin -> CGRect? in
                guard let pinView = view.view(for: pin) else { return nil }
                return pinView.convert(pinView.bounds, to: view).insetBy(dx: -3, dy: -3)
            }
            path.update(points: points, color: route.lineColor, avoiding: pins)
        }

        func installSelectionGesture(in view: MKMapView) {
            let tap = UITapGestureRecognizer(target: self, action: #selector(mapTapped(_:)))
            tap.cancelsTouchesInView = false
            tap.delegate = self
            for case let recognizer as UITapGestureRecognizer in view.gestureRecognizers ?? []
                where recognizer.numberOfTapsRequired > 1 {
                tap.require(toFail: recognizer)
            }
            view.addGestureRecognizer(tap)
        }

        func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
            onSelectBooth != nil || onSelectArea != nil || onTapEmptySpace != nil
        }

        func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer,
                               shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer) -> Bool {
            true
        }

        @objc private func mapTapped(_ recognizer: UITapGestureRecognizer) {
            guard let view = recognizer.view as? MKMapView else { return }
            let location = recognizer.location(in: view)
            let point = view.convert(location, toCoordinateFrom: view)
            let coordinate = IndoorMapCoordinate(latitude: point.latitude, longitude: point.longitude)
            if let annotation = boothAnnotations.first(where: { $0.geometry.contains(coordinate) }) {
                onSelectBooth?(annotation.booth)
            } else if let onSelectArea,
                      let area = selectableAreas.first(where: { $0.geometry.contains(coordinate) })?.area
                        ?? areaLabel(at: location, in: view) {
                onSelectArea(area)
            } else {
                onTapEmptySpace?()
            }
        }

        private func areaLabel(at location: CGPoint, in mapView: MKMapView) -> SetecMapArea? {
            areaLabels.first { annotation in
                guard annotation.area != nil, let label = mapView.view(for: annotation) as? IndoorMapAreaLabelView else {
                    return false
                }
                return label.containsLabel(at: location, in: mapView)
            }?.area
        }

        private func updateBooths(_ surface: MapSurface, in view: MKMapView) {
            if surface.booths.isEmpty {
                if let backgroundTiles { view.removeOverlay(backgroundTiles) }
                backgroundTiles = nil
            } else if backgroundTiles == nil {
                let tiles = IndoorMapBackgroundTiles()
                view.addOverlay(tiles, level: .aboveLabels)
                backgroundTiles = tiles
            }
            let floorFeatures = surface.map.features.filter { $0.floorID == surface.floor?.id }
            let units = Dictionary(uniqueKeysWithValues: floorFeatures.lazy
                .filter { $0.kind == .unit }.map { ($0.sourceID, $0) })
            view.removeAnnotations(boothAnnotations)
            view.removeAnnotations(areaLabels)
            boothAnnotations = surface.booths.compactMap { booth in
                units[booth.unitID].flatMap { IndoorMapBoothAnnotation(booth: booth, geometry: $0.geometry) }
            }
            selectableAreas = SetecMapArea.allCases.compactMap { area in
                units[area.unitID].map { (area, area.selectionGeometry(for: $0.geometry, on: floorFeatures)) }
            }
            areaLabels = surface.booths.isEmpty ? [] : IndoorMapAreaLabel.labels(
                for: selectableAreas, units: units, booths: boothAnnotations
            )
            view.addAnnotations(boothAnnotations)
            view.addAnnotations(areaLabels)
        }

        /// 건물에서 너무 멀리 옮기거나 축소하지 않도록 지도를 움직일 수 있는 범위를 정합니다.
        /// 모든 층을 합친 범위 바깥으로 `cameraBoundaryMarginMeters`까지만 옮길 수 있고,
        /// 건물의 긴 변의 `maxZoomOutBuildingRatio`배(최소 100m)보다 멀리 축소할 수 없습니다.
        private func applyCameraLimits(for map: IndoorMap, in view: MKMapView) {
            let buildingRect = map.floors
                .map { MapKitGeometry.mapRect(for: $0.geometry) }
                .reduce(MKMapRect.null) { $0.union($1) }
            guard !buildingRect.isNull, buildingRect.width > 0, buildingRect.height > 0 else { return }
            let pointsPerMeter = MKMapPointsPerMeterAtLatitude(
                MKMapPoint(x: buildingRect.midX, y: buildingRect.midY).coordinate.latitude)
            let margin = MapSurface.cameraBoundaryMarginMeters * pointsPerMeter
            view.setCameraBoundary(
                MKMapView.CameraBoundary(mapRect: buildingRect.insetBy(dx: -margin, dy: -margin)), animated: false)
            let longestMeters = max(buildingRect.width, buildingRect.height) / pointsPerMeter
            let maxDistance = max(longestMeters * MapSurface.maxZoomOutBuildingRatio, 100)
            view.setCameraZoomRange(
                MKMapView.CameraZoomRange(minCenterCoordinateDistance: 5, maxCenterCoordinateDistance: maxDistance),
                animated: false)
        }

        /// 강조한 공간을 가운데 두고, 주변이 `highlightFocusMeters`만큼 함께 보이는 범위.
        private static func focusRect(for geometry: IndoorMapGeometry) -> MKMapRect {
            let rect = MapKitGeometry.mapRect(for: geometry)
            guard !rect.isNull else { return rect }
            let center = MKMapPoint(x: rect.midX, y: rect.midY).coordinate
            let span = MapSurface.highlightFocusMeters * MKMapPointsPerMeterAtLatitude(center.latitude)
            return rect.insetBy(dx: -max(0, span - rect.width) / 2, dy: -max(0, span - rect.height) / 2)
        }

        private func render(_ surface: MapSurface, in view: MKMapView) {
            view.removeOverlays(view.overlays.filter { !($0 is IndoorMapBackgroundTiles) })
            styles.removeAll()
            guard let floor = surface.floor else { return }

            func style(for feature: IndoorMapElement?) -> IndoorOverlayStyle {
                var style = IndoorOverlayStyle(fillColor: UIColor(white: 0.23, alpha: 1), lineWidth: 0.8)
                if feature?.kind == .fixture { style.fillColor = UIColor(white: 0.09, alpha: 1) }
                IndoorMapPalette.apply(to: &style, feature: feature)
                return style
            }

            var batcher = IndoorOverlayBatcher()
            batcher.append(floor.geometry, style: style(for: nil))
            let features = surface.map.features.filter { $0.floorID == floor.id }
            let kinds: [IndoorMapElement.Kind] = [.unit, .section, .fixture, .opening]
            for kind in kinds {
                for feature in features where feature.kind == kind {
                    batcher.append(feature.geometry, style: style(for: feature))
                }
            }
            for annotation in boothAnnotations {
                batcher.append(annotation.geometry, style: IndoorOverlayStyle(
                    fillColor: annotation.booth.zone.fill,
                    strokeColor: IndoorMapPalette.wallOutline,
                    lineWidth: 0.75
                ))
            }
            // 강조한 공간은 다른 공간 위에 한 번 더 칠한다.
            if let unit = surface.highlightedUnit, unit.floorID == floor.id {
                if unit.sourceID == surface.selectedArea?.unitID {
                    let outline = selectableAreas.first { $0.area == surface.selectedArea }?.geometry ?? unit.geometry
                    batcher.append(outline, style: IndoorOverlayStyle(
                        strokeColor: IndoorMapPalette.areaSelection, lineWidth: 1
                    ))
                } else {
                    let booth = boothAnnotations.first { $0.booth.unitID == unit.sourceID }?.booth
                    batcher.append(unit.geometry, style: IndoorOverlayStyle(
                        fillColor: booth?.zone.fill ?? IndoorMapPalette.highlight.withAlphaComponent(0.85),
                        strokeColor: booth == nil ? IndoorMapPalette.highlight : IndoorMapBoothAnnotationView.selectionColor,
                        lineWidth: 2
                    ))
                }
            }
            let batches = batcher.finish()
            for batch in batches {
                styles[ObjectIdentifier(batch.overlay)] = batch.style
            }
            view.addOverlays(batches.map(\.overlay), level: backgroundTiles == nil ? .aboveRoads : .aboveLabels)
        }

        private func requestCameraFit(to geometry: IndoorMapGeometry, focus: Bool = false,
                                      animated: Bool = false, fitsPlacePins: Bool = false) {
            pendingCameraGeometry = geometry
            pendingFocus = focus
            animatesPendingCamera = animated
            pendingPlacePinFit = fitsPlacePins
        }

        func layout(in view: MKMapView) {
            let resized = lastLayoutSize != view.bounds.size
            lastLayoutSize = view.bounds.size
            fitCamera(in: view)
            if resized, boothLabelLayout != nil { mapViewDidChangeVisibleRegion(view) }
        }

        /// 가려지는 부분을 피해 층이나 강조한 공간, 경로, 장소 핀이 화면에 들어오게 맞춥니다.
        private func fitCamera(in view: MKMapView) {
            guard let geometry = pendingCameraGeometry, !view.bounds.isEmpty else { return }
            let pinTopPadding = pendingPlacePinFit ? IndoorMapPlacePinView.pinHeight : 0
            let pinSidePadding: CGFloat = if pendingPlacePinFit {
                placePinAnnotations.map { IndoorMapPlacePinView.halfWidth(for: $0.pin.title) }.max() ?? 0
            } else {
                0
            }
            let padding = UIEdgeInsets(
                top: 24 + max(0, viewportInsets.top) + pinTopPadding,
                left: 24 + max(0, viewportInsets.left) + pinSidePadding,
                bottom: 24 + max(0, viewportInsets.bottom),
                right: 24 + max(0, viewportInsets.right) + pinSidePadding
            )
            let fits = padding.left + padding.right < view.bounds.width
                && padding.top + padding.bottom < view.bounds.height
            pendingCameraGeometry = nil
            defer {
                animatesPendingCamera = false
                pendingPlacePinFit = false
            }
            if let heading = pendingHeading ?? (pendingPlacePinFit ? view.camera.heading : nil),
               let camera = IndoorMapCamera.fitted(
                to: geometry, in: view, padding: fits ? padding : .zero,
                heading: heading, minimumSpan: pendingFocus ? MapSurface.highlightFocusMeters : 12,
                zoomScale: pendingFocus ? 1 : viewportZoomScale
            ) {
                view.setCamera(camera, animated: animatesPendingCamera)
                return
            }
            let rect = pendingFocus ? Self.focusRect(for: geometry) : MapKitGeometry.mapRect(for: geometry)
            guard !rect.isNull else { return }
            let center = MKMapPoint(x: rect.midX, y: rect.midY).coordinate
            let minimumSpan = 12 * MKMapPointsPerMeterAtLatitude(center.latitude)
            let focus = rect.insetBy(dx: -max(0, minimumSpan - rect.width) / 2,
                                     dy: -max(0, minimumSpan - rect.height) / 2)
            view.setVisibleMapRect(focus, edgePadding: fits ? padding : .zero, animated: animatesPendingCamera)
        }

        func mapView(_ mapView: MKMapView, rendererFor overlay: any MKOverlay) -> MKOverlayRenderer {
            if let tiles = overlay as? IndoorMapBackgroundTiles { return MKTileOverlayRenderer(tileOverlay: tiles) }
            let renderer: MKOverlayPathRenderer
            switch overlay {
            case let polygon as MKPolygon: renderer = MKPolygonRenderer(polygon: polygon)
            case let polygons as MKMultiPolygon: renderer = MKMultiPolygonRenderer(multiPolygon: polygons)
            case let line as MKPolyline: renderer = MKPolylineRenderer(polyline: line)
            case let lines as MKMultiPolyline: renderer = MKMultiPolylineRenderer(multiPolyline: lines)
            default: return MKOverlayRenderer(overlay: overlay)
            }
            styles[ObjectIdentifier(overlay)]?.apply(to: renderer)
            return renderer
        }

        func mapView(_ mapView: MKMapView, viewFor annotation: any MKAnnotation) -> MKAnnotationView? {
            if let group = annotation as? IndoorMapBoothGroupAnnotation {
                let reuseID = IndoorMapBoothGroupAnnotationView.reuseID
                let view = mapView.dequeueReusableAnnotationView(withIdentifier: reuseID) as? IndoorMapBoothGroupAnnotationView
                    ?? IndoorMapBoothGroupAnnotationView(annotation: group, reuseIdentifier: reuseID)
                view.configure(group)
                return view
            }
            if let pin = annotation as? IndoorMapRoutePin {
                let reuseID = IndoorMapRoutePinView.reuseID
                let view = mapView.dequeueReusableAnnotationView(withIdentifier: reuseID) as? IndoorMapRoutePinView
                    ?? IndoorMapRoutePinView(annotation: pin, reuseIdentifier: reuseID)
                view.configure(pin)
                return view
            }
            if let pin = annotation as? IndoorMapPlacePinAnnotation {
                let reuseID = IndoorMapPlacePinView.reuseID
                let view = mapView.dequeueReusableAnnotationView(withIdentifier: reuseID) as? IndoorMapPlacePinView
                    ?? IndoorMapPlacePinView(annotation: pin, reuseIdentifier: reuseID)
                view.configure(pin)
                return view
            }
            if let area = annotation as? IndoorMapAreaLabel {
                let reuseID = IndoorMapAreaLabelView.reuseID
                let view = mapView.dequeueReusableAnnotationView(withIdentifier: reuseID) as? IndoorMapAreaLabelView
                    ?? IndoorMapAreaLabelView(annotation: area, reuseIdentifier: reuseID)
                configureArea(view, annotation: area, in: mapView)
                return view
            }
            if let booth = annotation as? IndoorMapBoothAnnotation {
                let reuseID = IndoorMapBoothAnnotationView.reuseID
                let view = mapView.dequeueReusableAnnotationView(withIdentifier: reuseID) as? IndoorMapBoothAnnotationView
                    ?? IndoorMapBoothAnnotationView(annotation: booth, reuseIdentifier: reuseID)
                configureBooth(view, annotation: booth, in: mapView)
                return view
            }
            guard let annotation = annotation as? IndoorMapPointAnnotation else { return nil }
            let reuseID = IndoorMapAnnotationView.reuseID
            let view = mapView.dequeueReusableAnnotationView(withIdentifier: reuseID) as? IndoorMapAnnotationView
                ?? IndoorMapAnnotationView(annotation: annotation, reuseIdentifier: reuseID)
            let activate: (() -> Void)? = annotation.marker.kind == .favorite
                ? { [weak self] in self?.onSelectFavorite?(annotation.marker) }
                : nil
            view.configure(annotation, onActivate: activate)
            return view
        }

        func mapViewDidChangeVisibleRegion(_ mapView: MKMapView) {
            updateBoothLabelScale(in: mapView)
            if let layout = mapView as? LayoutMapView { refreshRoutePath(in: layout) }
            refreshBoothLabels(in: mapView, configure: false)
            refreshAreaLabels(in: mapView)
        }

        func mapView(_ mapView: MKMapView, didAdd views: [MKAnnotationView]) {
            if views.contains(where: { $0 is IndoorMapBoothGroupAnnotationView }) {
                refreshGroupLabels(in: mapView)
            }
            refreshAreaLabels(in: mapView)
        }

        private func refreshAreaLabels(in mapView: MKMapView) {
            guard !areaLabels.isEmpty else { return }
            var occupied = boothAnnotations.compactMap {
                (mapView.view(for: $0) as? IndoorMapBoothAnnotationView)?.visibleLabelBounds(in: mapView)
            }
            occupied += placePinAnnotations.compactMap {
                (mapView.view(for: $0) as? IndoorMapPlacePinView)?.visibleBounds(in: mapView)
            }
            let selected = renderedArea.flatMap { selection in areaLabels.first { $0.area == selection } }
            if let selected, let label = mapView.view(for: selected) as? IndoorMapAreaLabelView,
               let frame = label.resize(in: mapView) {
                occupied.append(frame)
            }

            for area in areaLabels {
                guard area !== selected, let label = mapView.view(for: area) as? IndoorMapAreaLabelView,
                      let frame = label.resize(in: mapView) else { continue }
                if area.unitID.map(pinnedUnitIDs.contains) == true
                    || occupied.contains(where: { $0.intersects(frame.insetBy(dx: -2, dy: -2)) }) {
                    label.setLabelVisible(false)
                } else {
                    occupied.append(frame)
                }
            }
        }

        private func configureArea(_ view: IndoorMapAreaLabelView, annotation: IndoorMapAreaLabel, in mapView: MKMapView) {
            let activate: (() -> Void)?
            if let area = annotation.area, onSelectArea != nil {
                activate = { [weak self] in self?.onSelectArea?(area) }
            } else {
                activate = nil
            }
            view.configure(annotation, in: mapView,
                           selected: annotation.area != nil && annotation.area == renderedArea, activate: activate)
        }


        private func updateBoothLabelScale(in mapView: MKMapView) {
            guard boothLabelLayout != nil, !mapView.bounds.isEmpty else { return }
            let center = CGPoint(x: mapView.bounds.midX, y: mapView.bounds.midY)
            let sample = min(40, mapView.bounds.width / 4)
            let a = MKMapPoint(mapView.convert(center, toCoordinateFrom: mapView))
            let b = MKMapPoint(mapView.convert(CGPoint(x: center.x + sample, y: center.y), toCoordinateFrom: mapView))
            let width = hypot(a.x - b.x, a.y - b.y)
            guard width.isFinite, width > 0 else { return }
            boothLabelScale = sample / width
        }

        private func configureBooth(_ view: IndoorMapBoothAnnotationView, annotation: IndoorMapBoothAnnotation,
                                    in mapView: MKMapView) {
            let selected = annotation.booth.unitID == renderedHighlightID
            let activate: (() -> Void)? = onSelectBooth == nil ? nil : { [weak self] in
                self?.onSelectBooth?(annotation.booth)
            }
            view.configure(annotation, selected: selected, activate: activate)
            resizeBooth(view, annotation: annotation, in: mapView)
        }

        private func resizeBooth(_ view: IndoorMapBoothAnnotationView, annotation: IndoorMapBoothAnnotation,
                                 in mapView: MKMapView) {
            let selected = annotation.booth.unitID == renderedHighlightID
            if let layout = boothLabelLayout {
                let level = layout.level(at: boothLabelScale)
                view.applyLabel(level.label(for: annotation.booth, selected: selected),
                                projectedWidth: annotation.widthInMapPoints * boothLabelScale, selected: selected)
            } else {
                view.resize(in: mapView, selected: selected)
            }
        }

        private func refreshBoothLabels(in view: MKMapView, configure: Bool) {
            let visibleBooths = if boothLabelLayout != nil, !configure {
                view.annotations(in: view.visibleMapRect).compactMap { $0.base as? IndoorMapBoothAnnotation }
            } else {
                boothAnnotations
            }
            for annotation in visibleBooths {
                guard let label = view.view(for: annotation) as? IndoorMapBoothAnnotationView else { continue }
                if configure {
                    configureBooth(label, annotation: annotation, in: view)
                } else {
                    resizeBooth(label, annotation: annotation, in: view)
                }
            }
            refreshGroupLabels(in: view)
        }

        private func refreshGroupLabels(in mapView: MKMapView) {
            guard let layout = boothLabelLayout else { return }
            let level = layout.level(at: boothLabelScale)
            var occupied: [CGRect] = []
            if let selected = boothAnnotations.first(where: { $0.booth.unitID == renderedHighlightID }),
               let view = mapView.view(for: selected) {
                occupied.append(view.convert(view.bounds, to: mapView).insetBy(dx: -2, dy: -2))
            }
            for group in layout.groups {
                guard let view = mapView.view(for: group) as? IndoorMapBoothGroupAnnotationView else { continue }
                guard level.showsGroup(group.zone) else {
                    view.setLabelVisible(false)
                    continue
                }
                let anchor = mapView.convert(group.coordinate, toPointTo: mapView)
                let frame = view.bounds.offsetBy(dx: anchor.x - view.bounds.midX, dy: anchor.y - view.bounds.midY)
                guard mapView.bounds.intersects(frame) else {
                    view.setLabelVisible(false)
                    continue
                }
                let offset = if occupied.contains(where: { $0.intersects(frame) }) {
                    group.alternatives.lazy.map { coordinate in
                        let point = mapView.convert(coordinate, toPointTo: mapView)
                        return CGPoint(x: point.x - anchor.x, y: point.y - anchor.y)
                    }.first { offset in
                        let alternative = frame.offsetBy(dx: offset.x, dy: offset.y)
                        return mapView.bounds.contains(alternative) && !occupied.contains { $0.intersects(alternative) }
                    }
                } else {
                    Optional(CGPoint.zero)
                }
                view.setLabelVisible(offset != nil)
                if let offset {
                    if view.centerOffset != offset { view.centerOffset = offset }
                    occupied.append(frame.offsetBy(dx: offset.x, dy: offset.y))
                }
            }
        }

        func mapView(_ mapView: MKMapView, didSelect view: MKAnnotationView) {
            guard let annotation = view.annotation as? IndoorMapPointAnnotation,
                  annotation.marker.kind == .favorite else { return }
            mapView.deselectAnnotation(annotation, animated: false)
            onSelectFavorite?(annotation.marker)
        }
    }
}

private final class LayoutMapView: MKMapView {
    let routePath = IndoorMapRoutePathView()
    var onLayout: ((LayoutMapView) -> Void)?

    override func layoutSubviews() {
        super.layoutSubviews()
        onLayout?(self)
    }
}
