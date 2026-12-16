import MapKit

/// 같은 이름과 아이콘으로 실내 지도에 표시할 공간입니다.
public struct IndoorMapPlacePin: Identifiable, Equatable {
    public let id: String
    public let unitIDs: [UUID]
    public let title: String
    public let icon: UIImage?
    public let fillColor: UIColor
    public let strokeColor: UIColor
    public let iconColor: UIColor

    public init(
        id: String,
        unitIDs: [UUID],
        title: String,
        icon: UIImage? = nil,
        fillColor: UIColor = .white,
        strokeColor: UIColor = .gray,
        iconColor: UIColor = .darkGray
    ) {
        self.id = id
        self.unitIDs = unitIDs
        self.title = title
        self.icon = icon
        self.fillColor = fillColor
        self.strokeColor = strokeColor
        self.iconColor = iconColor
    }

    public static func == (lhs: Self, rhs: Self) -> Bool {
        // 같은 핀의 아이콘을 다시 불러와도 지도 표시와 카메라를 갱신하지 않는다.
        lhs.id == rhs.id && lhs.unitIDs == rhs.unitIDs && lhs.title == rhs.title
            && lhs.fillColor == rhs.fillColor && lhs.strokeColor == rhs.strokeColor && lhs.iconColor == rhs.iconColor
    }

    /// 15m 이내로 이어진 공간 중심을 묶고 각 무리의 평균 좌표를 반환합니다.
    public func anchors(in map: IndoorMap, floorID: UUID? = nil) -> [IndoorMapCoordinate] {
        let ids = Set(unitIDs)
        let centers: [IndoorMapCoordinate] = map.features.compactMap { unit in
            guard unit.kind == .unit, ids.contains(unit.sourceID),
                  floorID == nil || unit.floorID == floorID else { return nil }
            let rect = MapKitGeometry.mapRect(for: unit.geometry)
            guard !rect.isNull else { return nil }
            let center = MKMapPoint(x: rect.midX, y: rect.midY).coordinate
            return IndoorMapCoordinate(latitude: center.latitude, longitude: center.longitude)
        }.sorted(by: Self.isOrderedBefore)

        var visited: Set<Int> = []
        var anchors: [IndoorMapCoordinate] = []
        for seed in centers.indices where !visited.contains(seed) {
            visited.insert(seed)
            var cluster = [seed]
            var index = 0
            while index < cluster.count {
                let center = centers[cluster[index]]
                for neighbor in centers.indices where !visited.contains(neighbor) {
                    if center.distanceMeters(to: centers[neighbor]) <= 15 {
                        visited.insert(neighbor)
                        cluster.append(neighbor)
                    }
                }
                index += 1
            }
            let count = Double(cluster.count)
            anchors.append(IndoorMapCoordinate(
                latitude: cluster.reduce(0.0) { $0 + centers[$1].latitude } / count,
                longitude: cluster.reduce(0.0) { $0 + centers[$1].longitude } / count
            ))
        }
        return anchors.sorted(by: Self.isOrderedBefore)
    }

    private static func isOrderedBefore(_ lhs: IndoorMapCoordinate, _ rhs: IndoorMapCoordinate) -> Bool {
        (lhs.latitude, lhs.longitude) < (rhs.latitude, rhs.longitude)
    }
}

extension IndoorMap {
    /// 패키지에 포함된 SETEC 도면을 읽습니다.
    public static func loadSetec() async throws -> IndoorMap {
        #if SWIFT_PACKAGE
        let directory = Bundle.module.url(forResource: "SETEC", withExtension: "bundle")
        #else
        let directory = Bundle(for: SetecResourceAnchor.self).url(forResource: "SETEC", withExtension: "bundle")
            ?? Bundle.main.url(forResource: "SETEC", withExtension: "bundle")
        #endif
        guard let directory else { throw IndoorMapLoadError.missingResource("SETEC.bundle") }
        return try await IMDFMapLoader().load(
            directory: directory.appending(path: "IMDF", directoryHint: .isDirectory)
        )
    }
}

#if !SWIFT_PACKAGE
private final class SetecResourceAnchor: NSObject {}
#endif

final class IndoorMapPlacePinAnnotation: NSObject, MKAnnotation {
    let anchor: IndoorMapCoordinate
    let pin: IndoorMapPlacePin
    var coordinate: CLLocationCoordinate2D { anchor.clCoordinate }
    var title: String? { pin.title }

    init(anchor: IndoorMapCoordinate, pin: IndoorMapPlacePin) {
        self.anchor = anchor
        self.pin = pin
    }
}

@MainActor
final class IndoorMapPlacePinView: MKAnnotationView {
    static let reuseID = "indoor-map-place-pin"
    static let pinHeight: CGFloat = 30 * 15 / 11
    private static let pinWidth: CGFloat = 30
    private static let strokeWidth: CGFloat = 1.3
    private static let labelFont = UIFont(name: "Pretendard-SemiBold", size: 12)
        ?? .systemFont(ofSize: 12, weight: .semibold)
    private let label = UILabel()

    override init(annotation: (any MKAnnotation)?, reuseIdentifier: String?) {
        super.init(annotation: annotation, reuseIdentifier: reuseIdentifier)
        isEnabled = false
        isAccessibilityElement = true
        displayPriority = .required
        zPriority = .max
        clipsToBounds = false
        label.font = Self.labelFont
        label.textColor = .white
        label.textAlignment = .center
        label.layer.shadowColor = UIColor.black.cgColor
        label.layer.shadowOpacity = 1
        label.layer.shadowOffset = CGSize(width: 0, height: 1)
        label.layer.shadowRadius = 2
        addSubview(label)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    static func halfWidth(for title: String) -> CGFloat {
        let titleWidth = (title as NSString).size(withAttributes: [.font: labelFont]).width
        return ceil(max(pinWidth, titleWidth) / 2)
    }

    func configure(_ annotation: IndoorMapPlacePinAnnotation) {
        self.annotation = annotation
        let pin = annotation.pin
        let size = CGSize(width: Self.pinWidth, height: Self.pinHeight)
        let format = UIGraphicsImageRendererFormat.preferred()
        if traitCollection.displayScale > 0 { format.scale = traitCollection.displayScale }
        let canvas = CGSize(width: ceil(size.width * format.scale) / format.scale,
                            height: ceil(size.height * format.scale) / format.scale)
        let outline = CGRect(x: (canvas.width - size.width) / 2, y: (canvas.height - size.height) / 2,
                             width: size.width, height: size.height).insetBy(dx: 1.25, dy: 1.25)
        image = UIGraphicsImageRenderer(size: canvas, format: format).image { _ in
            let path = UIBezierPath(cgPath: IndoorMapPinShape.cgPath(in: outline))
            pin.fillColor.setFill()
            path.fill()
            pin.strokeColor.setStroke()
            path.lineWidth = Self.strokeWidth
            path.lineJoinStyle = .round
            path.stroke()

            let headDiameter = min(outline.width, outline.height * 11 / 15)
            let iconSize = headDiameter * 0.62
            let iconRect = CGRect(x: outline.midX - iconSize / 2,
                                  y: outline.minY + (headDiameter - iconSize) / 2,
                                  width: iconSize, height: iconSize)
            pin.icon?.withTintColor(pin.iconColor, renderingMode: .alwaysOriginal).draw(in: iconRect)
        }
        let tipY = outline.maxY + Self.strokeWidth / 2
        centerOffset = CGPoint(x: 0, y: canvas.height / 2 - tipY)
        label.text = pin.title
        label.sizeToFit()
        label.frame.origin = CGPoint(x: (canvas.width - label.bounds.width) / 2, y: tipY + 2)
        accessibilityLabel = pin.title
    }

    func visibleBounds(in mapView: MKMapView) -> CGRect {
        convert(bounds.union(label.frame), to: mapView)
    }
}
