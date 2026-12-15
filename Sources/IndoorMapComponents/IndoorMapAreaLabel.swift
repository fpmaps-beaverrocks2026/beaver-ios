import MapKit
import UIKit

final class IndoorMapAreaLabel: NSObject, MKAnnotation {
    let title: String?
    let coordinate: CLLocationCoordinate2D
    let referenceWidth: Double
    let text: String
    let area: SetecMapArea?

    init(title: String, text: String, bounds: MKMapRect, referenceWidth: Double? = nil, area: SetecMapArea? = nil) {
        self.title = title
        self.text = text
        self.area = area
        self.coordinate = MKMapPoint(x: bounds.midX, y: bounds.midY).coordinate
        self.referenceWidth = referenceWidth ?? min(bounds.width, bounds.height)
    }

    static func labels(for areas: [(area: SetecMapArea, geometry: IndoorMapGeometry)],
                       units: [UUID: IndoorMapGeometry], booths: [IndoorMapBoothAnnotation]) -> [IndoorMapAreaLabel] {
        var labels = areas.map { area, shape in
            let unit = units[area.unitID] ?? shape
            let unitBounds = MapKitGeometry.mapRect(for: unit)
            let referenceWidth: Double? = switch area {
            case .smilegateIndieHall: edgeLengths(of: unit).min()
            case .rewardZone: edgeLengths(of: unit).max()
            default: min(unitBounds.width, unitBounds.height)
            }
            return IndoorMapAreaLabel(title: area.title, text: area.label, bounds: MapKitGeometry.mapRect(for: shape),
                                      referenceWidth: referenceWidth, area: area)
        }

        // Figma의 미니게임라운지는 IMDF에서 인포데스크 옆 미니 이벤트존 자리다.
        if let miniGame = units[UUID(uuidString: "6834e529-bc1c-47f1-afa3-bef2f3a6b040")!] {
            labels.append(IndoorMapAreaLabel(title: "미니게임라운지", text: "미니게임라운지",
                                             bounds: MapKitGeometry.mapRect(for: miniGame),
                                             referenceWidth: edgeLengths(of: miniGame).max()))

            // 공식 행사 지도에서 1전시관 아래 벽 바깥의 로비 입구 모서리.
            let ticketBooth = IndoorMapCoordinate(latitude: 37.49591583, longitude: 127.07183877)
            labels.append(IndoorMapAreaLabel(title: "티켓부스", text: "티켓부스",
                                             bounds: MapKitGeometry.mapRect(for: .point(ticketBooth)),
                                             referenceWidth: 10 * MKMapPointsPerMeterAtLatitude(ticketBooth.latitude)))
        }

        // event-booths.json의 P001–P008, P009–P016은 Figma에서 각각 한 줄의 파트너 부스다.
        let partners = booths.filter { $0.booth.zone == .partner }
        let groups = Dictionary(grouping: partners) { (Int($0.booth.code.dropFirst()) ?? 0) > 8 }
        for group in groups.values {
            guard let reference = group.first else { continue }
            let bounds = group.reduce(MKMapRect.null) { $0.union(MapKitGeometry.mapRect(for: $1.geometry)) }
            labels.append(IndoorMapAreaLabel(title: "파트너 부스", text: "파트너 부스",
                                             bounds: bounds, referenceWidth: reference.widthInMapPoints * 3))
        }
        return labels
    }

    private static func edgeLengths(of geometry: IndoorMapGeometry) -> [Double] {
        let points = geometry.coordinates.map { MKMapPoint($0.clCoordinate) }
        return zip(points, points.dropFirst()).map { hypot($0.x - $1.x, $0.y - $1.y) }.filter { $0 > 0.1 }
    }
}

@MainActor
final class IndoorMapAreaLabelView: MKAnnotationView {
    static let reuseID = "indoor-map-area-label"
    private let label = UILabel()
    private var showsSelectionPill = false
    private var activate: (() -> Void)?

    override init(annotation: (any MKAnnotation)?, reuseIdentifier: String?) {
        super.init(annotation: annotation, reuseIdentifier: reuseIdentifier)
        isEnabled = false
        isUserInteractionEnabled = false
        isAccessibilityElement = true
        displayPriority = .required
        zPriority = .defaultUnselected
        label.textAlignment = .center
        label.numberOfLines = 2
        addSubview(label)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func configure(_ area: IndoorMapAreaLabel, in mapView: MKMapView, selected: Bool, activate: (() -> Void)?) {
        annotation = area
        self.showsSelectionPill = selected
        self.activate = activate
        accessibilityLabel = area.title
        accessibilityTraits = activate == nil ? .staticText : .button
        if selected { accessibilityTraits.insert(.selected) }
        zPriority = selected ? .max : .defaultUnselected
        backgroundColor = selected ? IndoorMapPalette.areaSelection : .clear
        resize(in: mapView)
    }

    func resize(in mapView: MKMapView) {
        guard let area = annotation as? IndoorMapAreaLabel else { return }
        let center = MKMapPoint(area.coordinate)
        let edge = MKMapPoint(x: center.x + area.referenceWidth, y: center.y)
        let a = mapView.convert(center.coordinate, toPointTo: mapView)
        let b = mapView.convert(edge.coordinate, toPointTo: mapView)
        let width = hypot(a.x - b.x, a.y - b.y)
        guard width.isFinite else { return }
        if showsSelectionPill, let selection = area.area {
            let isStage = selection == .mainStage
            let size: CGFloat = isStage ? 12 : 6
            let weight: UIFont.Weight = isStage ? .regular : .medium
            let font = UIFont(name: isStage ? "Pretendard-Regular" : "Pretendard-Medium", size: size)
                ?? .systemFont(ofSize: size, weight: weight)
            let paragraph = NSMutableParagraphStyle()
            paragraph.alignment = .center
            paragraph.minimumLineHeight = size * 1.4
            paragraph.maximumLineHeight = size * 1.4
            label.attributedText = NSAttributedString(string: selection.selectionLabel, attributes: [
                .font: font, .foregroundColor: UIColor(white: 0xF5 / 255, alpha: 1),
                .kern: -size * 0.02, .paragraphStyle: paragraph
            ])
            let textSize = label.intrinsicContentSize
            bounds.size = CGSize(width: ceil(textSize.width) + 8, height: max(16, ceil(textSize.height)))
            layer.cornerRadius = bounds.height / 2
            label.frame = bounds.insetBy(dx: 4, dy: 0)
            label.isHidden = false
        } else {
            let size = min(14, width * 0.13)
            label.attributedText = nil
            label.text = area.text
            label.textColor = UIColor(white: 0xBF / 255, alpha: 1)
            label.font = UIFont(name: "Pretendard-Regular", size: size) ?? .systemFont(ofSize: size)
            label.isHidden = size < 6
            bounds.size = label.sizeThatFits(CGSize(width: width, height: .greatestFiniteMagnitude))
            label.frame = bounds
        }
        isAccessibilityElement = !label.isHidden || activate != nil
    }

    override func accessibilityActivate() -> Bool {
        guard let activate else { return super.accessibilityActivate() }
        activate()
        return true
    }

    func containsLabel(at point: CGPoint, in mapView: MKMapView) -> Bool {
        !isHidden && !label.isHidden && bounds.contains(convert(point, from: mapView))
    }
}
