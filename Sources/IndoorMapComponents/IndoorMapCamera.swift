import MapKit

enum IndoorMapCamera {
    /// Fits the geometry in the screen axes so the map can keep a hall's drawing aligned to the screen.
    @MainActor
    static func fitted(to geometry: IndoorMapGeometry, in mapView: MKMapView,
                       padding: UIEdgeInsets, heading: Double, minimumSpan: Double,
                       zoomScale: Double = 1) -> MKMapCamera? {
        let mapRect = MapKitGeometry.mapRect(for: geometry)
        guard !mapRect.isNull else { return nil }
        let area = mapView.bounds.inset(by: padding)
        guard area.width > 0, area.height > 0 else { return nil }
        let origin = MKMapPoint(x: mapRect.midX, y: mapRect.midY)
        let radians = heading * .pi / 180
        let cosine = cos(radians)
        let sine = sin(radians)
        let points = geometry.coordinates.filter(\.isValid).map { coordinate in
            let point = MKMapPoint(coordinate.clCoordinate)
            let x = point.x - origin.x
            let y = point.y - origin.y
            return CGPoint(x: x * cosine + y * sine, y: -x * sine + y * cosine)
        }
        guard let minX = points.map(\.x).min(), let maxX = points.map(\.x).max(),
              let minY = points.map(\.y).min(), let maxY = points.map(\.y).max() else { return nil }

        let pointsPerMeter = MKMapPointsPerMeterAtLatitude(origin.coordinate.latitude)
        let minimumPoints = minimumSpan * pointsPerMeter
        let scale = max(max(maxX - minX, minimumPoints) / area.width,
                        max(maxY - minY, minimumPoints) / area.height) / zoomScale
        let x = (minX + maxX) / 2 - (area.midX - mapView.bounds.midX) * scale
        let y = (minY + maxY) / 2 - (area.midY - mapView.bounds.midY) * scale
        let target = MKMapPoint(x: origin.x + x * cosine - y * sine,
                                y: origin.y + x * sine + y * cosine)

        // Infer the ground scale from MapKit's current camera and projection.
        let sampleWidth: CGFloat = min(50, mapView.bounds.width / 4)
        let a = mapView.convert(CGPoint(x: mapView.bounds.midX, y: mapView.bounds.midY), toCoordinateFrom: mapView)
        let b = mapView.convert(CGPoint(x: mapView.bounds.midX + sampleWidth, y: mapView.bounds.midY), toCoordinateFrom: mapView)
        let currentScale = MKMapPoint(a).distance(to: MKMapPoint(b)) / sampleWidth
        guard currentScale.isFinite, currentScale > 0 else { return nil }
        let distance = mapView.camera.centerCoordinateDistance * (scale / pointsPerMeter) / currentScale
        guard distance.isFinite, distance > 0 else { return nil }
        return MKMapCamera(lookingAtCenter: target.coordinate, fromDistance: distance, pitch: 0, heading: heading)
    }
}
