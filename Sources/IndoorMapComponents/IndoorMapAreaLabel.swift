import MapKit
import UIKit

final class IndoorMapAreaLabel: NSObject, MKAnnotation {
    let title: String?
    let coordinate: CLLocationCoordinate2D
    let referenceWidth: Double
    let text: String
    let area: SetecMapArea?
    let unitID: UUID?
    let isRestroom: Bool

    init(title: String, text: String, bounds: MKMapRect, referenceWidth: Double? = nil,
         area: SetecMapArea? = nil, unitID: UUID? = nil, isRestroom: Bool = false) {
        self.title = title
        self.text = text
        self.area = area
        self.unitID = unitID ?? area?.unitID
        self.isRestroom = isRestroom
        self.coordinate = MKMapPoint(x: bounds.midX, y: bounds.midY).coordinate
        self.referenceWidth = referenceWidth ?? min(bounds.width, bounds.height)
    }

    static func labels(for areas: [(area: SetecMapArea, geometry: IndoorMapGeometry)],
                       units: [UUID: IndoorMapElement], booths: [IndoorMapBoothAnnotation]) -> [IndoorMapAreaLabel] {
        var labels = areas.map { area, shape in
            let unit = units[area.unitID]?.geometry ?? shape
            let unitBounds = MapKitGeometry.mapRect(for: unit)
            let referenceWidth: Double? = switch area {
            case .smilegateIndieHall: edgeLengths(of: unit).min()
            case .rewardZone: edgeLengths(of: unit).max()
            default: min(unitBounds.width, unitBounds.height)
            }
            return IndoorMapAreaLabel(title: area.label.replacingOccurrences(of: "\n", with: " "),
                                      text: area.label, bounds: MapKitGeometry.mapRect(for: shape),
                                      referenceWidth: referenceWidth, area: area)
        }

        // Figma 517:3219, 517:3221. 좁고 긴 공간의 중심에 가로로 이름을 표시한다.
        let desksAndLounges = [
            (UUID(uuidString: "ae98c901-5281-4048-be29-4ef8d4f6120f")!, "인포데스크", 1.35),
            (UUID(uuidString: "6834e529-bc1c-47f1-afa3-bef2f3a6b040")!, "미니게임 라운지", 1.0)
        ]
        for (id, title, widthScale) in desksAndLounges {
            guard let unit = units[id]?.geometry else { continue }
            labels.append(IndoorMapAreaLabel(title: title, text: title,
                                             bounds: MapKitGeometry.mapRect(for: unit),
                                             referenceWidth: edgeLengths(of: unit).max().map { $0 * widthScale },
                                             unitID: id))
        }

        // Figma 517:2954 로비 안의 입구 모서리. 공식 행사 지도의 위치를 유지한다.
        let lobbyID = UUID(uuidString: "00af89fc-ffba-4c95-9498-0dccefba23f3")!
        let ticketBooth = IndoorMapCoordinate(latitude: 37.49591583, longitude: 127.07183877)
        if units[lobbyID]?.geometry.contains(ticketBooth) == true {
            labels.append(IndoorMapAreaLabel(title: "티켓부스", text: "티켓부스",
                                             bounds: MapKitGeometry.mapRect(for: .point(ticketBooth)),
                                             referenceWidth: 10 * MKMapPointsPerMeterAtLatitude(ticketBooth.latitude),
                                             unitID: lobbyID))
        }

        // event-booths.json의 P001–P008, P009–P016은 Figma에서 각각 한 줄의 파트너 부스다.
        let partners = booths.filter { $0.booth.zone == .partner }
        let groups = Dictionary(grouping: partners) { (Int($0.booth.code.dropFirst()) ?? 0) > 8 }
        for group in [groups[false], groups[true]].compactMap({ $0 }) {
            guard let reference = group.first else { continue }
            let bounds = group.reduce(MKMapRect.null) { $0.union(MapKitGeometry.mapRect(for: $1.geometry)) }
            labels.append(IndoorMapAreaLabel(title: "파트너 부스", text: "파트너 부스",
                                             bounds: bounds, referenceWidth: reference.widthInMapPoints * 3))
        }
        labels += restroomLabels(in: units.values)
        return labels
    }

    private static func restroomLabels(in units: Dictionary<UUID, IndoorMapElement>.Values) -> [IndoorMapAreaLabel] {
        let rooms = units.compactMap { unit -> (unit: IndoorMapElement, title: String, priority: Int)? in
            guard let category = unit.category, category.hasPrefix("restroom."), let title = unit.name else { return nil }
            // 충돌 시 장애인 화장실 이름표를 우선한다.
            return (unit, title, category.hasSuffix(".wheelchair") ? 0 : 1)
        }.sorted {
            ($0.priority, $0.title, $0.unit.sourceID.uuidString) < ($1.priority, $1.title, $1.unit.sourceID.uuidString)
        }
        return rooms.map { unit, title, _ in
            IndoorMapAreaLabel(title: title, text: title.replacingOccurrences(of: " 화장실", with: "\n화장실"),
                               bounds: MapKitGeometry.mapRect(for: unit.geometry),
                               unitID: unit.sourceID, isRestroom: true)
        }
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

    @discardableResult
    func resize(in mapView: MKMapView) -> CGRect? {
        guard let area = annotation as? IndoorMapAreaLabel else { return nil }
        let center = MKMapPoint(area.coordinate)
        let edge = MKMapPoint(x: center.x + area.referenceWidth, y: center.y)
        let a = mapView.convert(center.coordinate, toPointTo: mapView)
        let b = mapView.convert(edge.coordinate, toPointTo: mapView)
        let width = hypot(a.x - b.x, a.y - b.y)
        guard width.isFinite else { return nil }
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
        } else {
            let size = area.isRestroom ? min(11, width * 0.30) : min(14, width * 0.13)
            // 긴 화장실의 외접 사각형만으로 확대 여부를 판단하면 기본 배율에도 이름이 나타난다.
            let pointsPerMeter = width / area.referenceWidth * MKMapPointsPerMeterAtLatitude(area.coordinate.latitude)
            let isReadable = area.isRestroom ? pointsPerMeter >= 8 && size >= 8 : size >= 6
            guard isReadable else {
                setLabelVisible(false)
                return nil
            }
            label.attributedText = nil
            label.text = area.text
            label.textColor = UIColor(white: 0xBF / 255, alpha: 1)
            label.font = UIFont(name: "Pretendard-Regular", size: size) ?? .systemFont(ofSize: size)
            bounds.size = area.isRestroom ? label.intrinsicContentSize
                : label.sizeThatFits(CGSize(width: width, height: .greatestFiniteMagnitude))
            label.frame = bounds
        }
        setLabelVisible(true)
        return CGRect(x: a.x - bounds.width / 2, y: a.y - bounds.height / 2,
                      width: bounds.width, height: bounds.height)
    }

    func setLabelVisible(_ visible: Bool) {
        label.isHidden = !visible
        isAccessibilityElement = visible || activate != nil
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
