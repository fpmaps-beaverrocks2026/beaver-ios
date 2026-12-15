import MapKit
import UIKit

final class IndoorMapAreaLabel: NSObject, MKAnnotation {
    let title: String?
    let coordinate: CLLocationCoordinate2D
    let referenceWidth: Double
    let text: String

    init(title: String, text: String, bounds: MKMapRect, referenceWidth: Double? = nil) {
        self.title = title
        self.text = text
        self.coordinate = MKMapPoint(x: bounds.midX, y: bounds.midY).coordinate
        self.referenceWidth = referenceWidth ?? min(bounds.width, bounds.height)
    }

    static func labels(for units: [IndoorMapElement], booths: [IndoorMapBoothAnnotation]) -> [IndoorMapAreaLabel] {
        // Figma 지도처럼 IMDF 라운지 가운데에 두 줄로 표시한다.
        var labels = units.compactMap { unit -> IndoorMapAreaLabel? in
            let names: (title: String, text: String)
            switch unit.name {
            case "비버프렌즈 라운지": names = ("비버 라운지", "비버\n라운지")
            case "크리에이터 라운지": names = ("크리에이터 라운지", "크리에이터\n라운지")
            default: return nil
            }
            return IndoorMapAreaLabel(title: names.title, text: names.text, bounds: MapKitGeometry.mapRect(for: unit.geometry))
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
}

@MainActor
final class IndoorMapAreaLabelView: MKAnnotationView {
    static let reuseID = "indoor-map-area-label"
    private let label = UILabel()

    override init(annotation: (any MKAnnotation)?, reuseIdentifier: String?) {
        super.init(annotation: annotation, reuseIdentifier: reuseIdentifier)
        isEnabled = false
        isUserInteractionEnabled = false
        isAccessibilityElement = true
        displayPriority = .required
        zPriority = .defaultUnselected
        label.textAlignment = .center
        label.numberOfLines = 2
        label.textColor = UIColor(white: 0xBF / 255, alpha: 1)
        addSubview(label)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func configure(_ area: IndoorMapAreaLabel, in mapView: MKMapView) {
        annotation = area
        label.text = area.text
        accessibilityLabel = area.title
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
        let size = min(14, width * 0.13)
        label.font = UIFont(name: "Pretendard-Regular", size: size) ?? .systemFont(ofSize: size)
        label.isHidden = size < 6
        isAccessibilityElement = !label.isHidden
        bounds.size = label.sizeThatFits(CGSize(width: width, height: .greatestFiniteMagnitude))
        label.frame = bounds
    }
}
