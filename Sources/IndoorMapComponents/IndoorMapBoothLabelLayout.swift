import MapKit
import UIKit

struct IndoorMapBoothLabelLayout {
    enum Level: Equatable {
        case overview, individual, partners

        func showsGroup(_ zone: IndoorMapBooth.Zone) -> Bool {
            zone == .partner ? self != .partners : self == .overview
        }

        func label(for booth: IndoorMapBooth, selected: Bool) -> String? {
            switch booth.zone {
            case .blue, .yellow, .red:
                return selected || self != .overview ? booth.label : nil
            case .partner:
                return selected || self == .partners ? booth.paddedCode : nil
            case .special, .other:
                return booth.label
            }
        }
    }

    let groups: [IndoorMapBoothGroupAnnotation]
    private let indieWidth: Double
    private let partnerWidth: Double

    init(booths: [IndoorMapBoothAnnotation]) {
        let zones: [IndoorMapBooth.Zone] = [.blue, .yellow, .red, .partner]
        let indie = booths.filter { zones.dropLast().contains($0.booth.zone) }
        let partners = booths.filter { $0.booth.zone == .partner }
        indieWidth = Self.medianWidth(of: indie) ?? Self.medianWidth(of: booths) ?? 0
        partnerWidth = Self.medianWidth(of: partners) ?? indieWidth
        groups = zones.flatMap { zone in
            Self.groups(in: booths.filter { $0.booth.zone == zone }, zone: zone)
        }
    }

    func level(at screenPointsPerMapPoint: Double) -> Level {
        // 두 자리 숫자는 17pt, P를 포함한 세 글자는 29pt 폭부터 표시한다.
        guard indieWidth * screenPointsPerMapPoint >= 17 else { return .overview }
        return partnerWidth * screenPointsPerMapPoint >= 29 ? .partners : .individual
    }

    private static func medianWidth(of booths: [IndoorMapBoothAnnotation]) -> Double? {
        let widths = booths.map(\.widthInMapPoints).sorted()
        return widths.isEmpty ? nil : widths[widths.count / 2]
    }

    private static func groups(in booths: [IndoorMapBoothAnnotation], zone: IndoorMapBooth.Zone)
        -> [IndoorMapBoothGroupAnnotation] {
        var remaining = booths
        var groups: [IndoorMapBoothGroupAnnotation] = []
        while let first = remaining.first {
            var members = [first]
            remaining.removeFirst()
            var index = 0
            while index < members.count {
                let booth = members[index]
                let a = MKMapPoint(booth.coordinate)
                // 같은 구역의 좁은 통로는 건너고, 홀이나 스트립 사이의 큰 간격에서 분리한다.
                let end = remaining.partition { other in
                    let b = MKMapPoint(other.coordinate)
                    return hypot(a.x - b.x, a.y - b.y) > 2.6 * max(booth.widthInMapPoints, other.widthInMapPoints)
                }
                members.append(contentsOf: remaining[..<end])
                remaining.removeFirst(end)
                index += 1
            }
            let codes = members.map(\.booth.paddedCode).sorted { $0.localizedStandardCompare($1) == .orderedAscending }
            guard let low = codes.first, let high = codes.last else { continue }
            let text = if zone == .partner { "파트너 부스" } else { low == high ? low : "\(low) ~ \(high)" }
            let points = members.map { MKMapPoint($0.coordinate) }
            let count = Double(points.count)
            let anchor = MKMapPoint(x: points.reduce(0) { $0 + $1.x } / count,
                                    y: points.reduce(0) { $0 + $1.y } / count)
            // 겹칠 때는 범위 밖으로 밀지 않고 중심에서 가까운 실제 부스 자리로 옮긴다.
            let radius = 3 * (medianWidth(of: members) ?? 0)
            let nearby = points.map { ($0, hypot($0.x - anchor.x, $0.y - anchor.y)) }
                .filter { $0.1 <= radius }
                .sorted { $0.1 < $1.1 }
                .map { $0.0.coordinate }
            groups.append(IndoorMapBoothGroupAnnotation(coordinate: anchor.coordinate, alternatives: nearby,
                                                        text: text, zone: zone))
        }
        return groups
    }
}

private extension IndoorMapBooth {
    var paddedCode: String {
        guard let number = Int(code.dropFirst()) else { return label }
        return "\(code.prefix(1))\(number < 10 ? "0" : "")\(number)"
    }
}

final class IndoorMapBoothGroupAnnotation: NSObject, MKAnnotation {
    let coordinate: CLLocationCoordinate2D
    let alternatives: [CLLocationCoordinate2D]
    let text: String
    let zone: IndoorMapBooth.Zone

    init(coordinate: CLLocationCoordinate2D, alternatives: [CLLocationCoordinate2D],
         text: String, zone: IndoorMapBooth.Zone) {
        self.coordinate = coordinate
        self.alternatives = alternatives
        self.text = text
        self.zone = zone
    }
}

@MainActor
final class IndoorMapBoothGroupAnnotationView: MKAnnotationView {
    static let reuseID = "indoor-map-booth-group"
    let label = UILabel()

    override init(annotation: (any MKAnnotation)?, reuseIdentifier: String?) {
        super.init(annotation: annotation, reuseIdentifier: reuseIdentifier)
        displayPriority = .required
        zPriority = .defaultUnselected
        isEnabled = false
        isUserInteractionEnabled = false
        accessibilityTraits = .staticText
        label.isAccessibilityElement = false
        label.font = .monospacedDigitSystemFont(ofSize: 11, weight: .semibold)
        label.textColor = .white
        label.textAlignment = .center
        label.layer.shadowColor = UIColor.black.cgColor
        label.layer.shadowOpacity = 0.9
        label.layer.shadowRadius = 2
        label.layer.shadowOffset = .zero
        addSubview(label)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func configure(_ group: IndoorMapBoothGroupAnnotation) {
        annotation = group
        centerOffset = .zero
        label.text = group.text
        accessibilityLabel = group.text
        let size = label.intrinsicContentSize
        bounds.size = CGSize(width: ceil(size.width) + 4, height: ceil(size.height) + 2)
        label.frame = bounds
        setLabelVisible(false)
    }

    func setLabelVisible(_ visible: Bool) {
        label.isHidden = !visible
        isAccessibilityElement = visible
    }
}
