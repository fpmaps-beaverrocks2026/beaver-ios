import MapKit
import UIKit

/// Associates a booth label with the IMDF unit that contains its floor plan geometry.
public nonisolated struct IndoorMapBooth: Equatable, Sendable {
    public enum Zone: Equatable, Sendable {
        case blue, yellow, red, partner, special, other

        var fill: UIColor {
            switch self {
            case .blue: UIColor(red: 0.23, green: 0.32, blue: 0.40, alpha: 1)
            case .yellow: UIColor(red: 0.37, green: 0.34, blue: 0.20, alpha: 1)
            case .red: UIColor(red: 0.44, green: 0.24, blue: 0.25, alpha: 1)
            case .partner: UIColor(red: 0.26, green: 0.33, blue: 0.28, alpha: 1)
            case .special: UIColor(red: 0.33, green: 0.27, blue: 0.43, alpha: 1)
            case .other: UIColor(red: 0.43, green: 0.28, blue: 0.38, alpha: 1)
            }
        }
    }

    public let unitID: UUID
    public let code: String
    public let label: String
    public let name: String
    public let zone: Zone

    public init(unitID: UUID, code: String, label: String, name: String, zone: Zone) {
        self.unitID = unitID
        self.code = code
        self.label = label
        self.name = name
        self.zone = zone
    }
}

final class IndoorMapBoothAnnotation: NSObject, MKAnnotation {
    let booth: IndoorMapBooth
    let geometry: IndoorMapGeometry
    let coordinate: CLLocationCoordinate2D
    let widthInMapPoints: Double

    init?(booth: IndoorMapBooth, geometry: IndoorMapGeometry) {
        let rect = MapKitGeometry.mapRect(for: geometry)
        guard !rect.isNull, rect.width > 0.1, rect.height > 0.1 else { return nil }
        self.booth = booth
        self.geometry = geometry
        self.coordinate = MKMapPoint(x: rect.midX, y: rect.midY).coordinate
        // For a rotated rectangle, the shortest edge is a better label width than its bounding box.
        let points = geometry.coordinates.map { MKMapPoint($0.clCoordinate) }
        let edges = zip(points, points.dropFirst()).map { hypot($0.x - $1.x, $0.y - $1.y) }
        self.widthInMapPoints = edges.filter { $0 > 0.1 }.min() ?? min(rect.width, rect.height)
    }
}

@MainActor
final class IndoorMapBoothAnnotationView: MKAnnotationView {
    static let reuseID = "indoor-map-booth"
    static let selectionColor = UIColor(red: 1, green: 0.09, blue: 0.14, alpha: 1)

    private let label = UILabel()
    private var activate: (() -> Void)?

    override init(annotation: (any MKAnnotation)?, reuseIdentifier: String?) {
        super.init(annotation: annotation, reuseIdentifier: reuseIdentifier)
        centerOffset = .zero
        displayPriority = .required
        zPriority = .defaultUnselected
        isEnabled = false
        label.textAlignment = .center
        label.textColor = .white
        label.adjustsFontSizeToFitWidth = true
        label.minimumScaleFactor = 0.6
        addSubview(label)
        isAccessibilityElement = true
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func configure(_ annotation: IndoorMapBoothAnnotation, selected: Bool, activate: (() -> Void)?) {
        self.annotation = annotation
        self.activate = activate
        label.text = annotation.booth.label
        accessibilityLabel = "\(annotation.booth.code) \(annotation.booth.name)"
        accessibilityIdentifier = "map-booth-\(annotation.booth.code)"
        accessibilityTraits = activate == nil ? [] : [.button]
        if selected { accessibilityTraits.insert(.selected) }
        backgroundColor = selected ? Self.selectionColor : .clear
        zPriority = selected ? .max : .defaultUnselected
    }

    func resize(in mapView: MKMapView, selected: Bool) {
        guard let annotation = annotation as? IndoorMapBoothAnnotation else { return }
        let center = MKMapPoint(annotation.coordinate)
        let edge = MKMapPoint(x: center.x + annotation.widthInMapPoints, y: center.y)
        let a = mapView.convert(center.coordinate, toPointTo: mapView)
        let b = mapView.convert(edge.coordinate, toPointTo: mapView)
        let width = hypot(a.x - b.x, a.y - b.y)
        guard width.isFinite else { return }
        let size = resize(toWidth: width, selected: selected)
        label.isHidden = !selected && size < 6
    }

    func applyLabel(_ text: String?, projectedWidth: CGFloat, selected: Bool) {
        if label.text != text { label.text = text }
        label.isHidden = text == nil || (!selected && projectedWidth < 6)
        if !label.isHidden || selected {
            _ = resize(toWidth: (projectedWidth * 2).rounded() / 2, selected: selected)
        } else {
            // 숨긴 번호의 접근성 프레임은 실제 부스 크기를 따라간다.
            let size = min(25, (projectedWidth * 2).rounded() / 2)
            if bounds.width != size { bounds.size = CGSize(width: size, height: size) }
        }
    }

    @discardableResult
    private func resize(toWidth width: CGFloat, selected: Bool) -> CGFloat {
        let size = selected ? min(30, max(16, width * 1.04)) : min(25, width)
        if bounds.width != size { bounds.size = CGSize(width: size, height: size) }
        layer.cornerRadius = size / 2
        label.frame = bounds
        let fontSize = min(15, max(5, size * 0.65))
        if label.font.pointSize != fontSize {
            label.font = .monospacedDigitSystemFont(ofSize: fontSize, weight: .semibold)
        }
        return size
    }

    override func accessibilityActivate() -> Bool {
        guard let activate else { return super.accessibilityActivate() }
        activate()
        return true
    }
}
