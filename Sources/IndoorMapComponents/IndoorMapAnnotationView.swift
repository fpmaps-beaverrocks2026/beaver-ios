import MapKit
import UIKit

/// 지도 위에 시설 아이콘과 이름을 그립니다. 같은 장소에 찜한 항목이 여러 개면 개수를 표시합니다.
/// 찜 표시를 누르거나 화면 읽기 기능으로 선택하면 찜 항목을 열도록 알립니다.
///
/// `IndoorMapView`에 `IndoorMapMarker` 목록을 넘기면 지도에서 이 모양으로 표시합니다.
/// 찜 표시를 눌렀을 때 열 화면은 `IndoorMapView`의 `onSelectFavorite`에서 연결합니다.
@MainActor
final class IndoorMapAnnotationView: MKAnnotationView {
    static let reuseID = "beaver-indoor-map-icon"
    private var onActivate: (() -> Void)?
    private let iconView = UIImageView()
    private let nameLabel = UILabel()
    private let countBadge = UILabel()
    private static let iconSize = CGSize(width: 22, height: 22)
    private static let symbolConfiguration = UIImage.SymbolConfiguration(pointSize: 18, weight: .semibold)
    private static let maximumNameWidth: CGFloat = 120

    override init(annotation: (any MKAnnotation)?, reuseIdentifier: String?) {
        super.init(annotation: annotation, reuseIdentifier: reuseIdentifier)
        bounds = CGRect(origin: .zero, size: Self.iconSize)
        centerOffset = .zero
        clipsToBounds = false
        backgroundColor = .clear
        canShowCallout = false
        isEnabled = false
        displayPriority = .required
        zPriority = .defaultUnselected
        selectedZPriority = .defaultUnselected
        collisionMode = .circle
        clusteringIdentifier = nil
        isAccessibilityElement = true
        iconView.contentMode = .scaleAspectFit
        iconView.preferredSymbolConfiguration = Self.symbolConfiguration
        iconView.isUserInteractionEnabled = false
        iconView.accessibilityIdentifier = "home-marker-icon"
        nameLabel.textAlignment = .center
        nameLabel.numberOfLines = 1
        nameLabel.lineBreakMode = .byTruncatingTail
        nameLabel.isUserInteractionEnabled = false
        nameLabel.accessibilityIdentifier = "home-marker-name"
        nameLabel.layer.shadowColor = UIColor.black.cgColor
        nameLabel.layer.shadowOpacity = 0.35
        nameLabel.layer.shadowRadius = 1
        nameLabel.layer.shadowOffset = CGSize(width: 0, height: 0.5)
        addSubview(iconView)
        addSubview(nameLabel)
        countBadge.textAlignment = .center
        countBadge.font = .systemFont(ofSize: 12, weight: .semibold)
        countBadge.textColor = UIColor(white: 18.0 / 255, alpha: 1)
        countBadge.backgroundColor = UIColor(red: 221.0 / 255, green: 245.0 / 255, blue: 60.0 / 255, alpha: 1)
        countBadge.clipsToBounds = true
        countBadge.isUserInteractionEnabled = false
        countBadge.accessibilityIdentifier = "home-marker-count"
        addSubview(countBadge)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func prepareForReuse() {
        super.prepareForReuse()
        onActivate = nil
        iconView.image = nil
        nameLabel.attributedText = nil
        nameLabel.isHidden = true
        countBadge.text = nil
        countBadge.isHidden = true
    }

    func configure(_ annotation: IndoorMapPointAnnotation, onActivate: (() -> Void)?) {
        self.annotation = annotation
        self.onActivate = onActivate
        let marker = annotation.marker
        iconView.image = (UIImage(systemName: marker.kind.systemImage)
            ?? UIImage(systemName: "mappin.circle.fill"))?.withRenderingMode(.alwaysTemplate)
        iconView.tintColor = marker.kind == .favorite ? .systemPink : .white
        let font = UIFont.systemFont(ofSize: 14)
        let paragraph = NSMutableParagraphStyle()
        paragraph.alignment = .center
        paragraph.lineBreakMode = .byTruncatingTail
        paragraph.minimumLineHeight = 19.6
        paragraph.maximumLineHeight = 19.6
        nameLabel.font = font
        nameLabel.attributedText = NSAttributedString(string: marker.title, attributes: [
            .font: font,
            .kern: -0.28,
            .paragraphStyle: paragraph,
            .foregroundColor: UIColor(white: 217.0 / 255, alpha: 1)
        ])
        nameLabel.isHidden = marker.kind == .favorite || marker.title.isEmpty
        countBadge.text = String(marker.favoriteIDs.count)
        countBadge.isHidden = marker.kind != .favorite || marker.favoriteIDs.count < 2
        isEnabled = onActivate != nil
        accessibilityTraits = isEnabled ? .button : []
        accessibilityHint = isEnabled ? "찜한 항목 보기" : nil
        accessibilityLabel = annotation.title
        accessibilityValue = annotation.subtitle
        accessibilityIdentifier = "home-marker-\(marker.kind.rawValue)"
        setNeedsLayout()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        iconView.frame = bounds
        if countBadge.isHidden {
            countBadge.frame = .zero
        } else {
            let height: CGFloat = 18
            let width = max(height, ceil(countBadge.intrinsicContentSize.width) + 8)
            countBadge.frame = CGRect(x: bounds.maxX - width / 2, y: bounds.minY - height / 2,
                                      width: width, height: height)
            countBadge.layer.cornerRadius = height / 2
        }
        guard !nameLabel.isHidden else {
            nameLabel.frame = .zero
            return
        }
        let size = nameLabel.sizeThatFits(CGSize(width: Self.maximumNameWidth, height: .greatestFiniteMagnitude))
        let width = min(Self.maximumNameWidth, ceil(size.width))
        nameLabel.frame = CGRect(x: bounds.midX - width / 2, y: bounds.maxY + 4,
                                 width: width, height: ceil(size.height))
    }

    override func accessibilityActivate() -> Bool {
        guard let onActivate else { return super.accessibilityActivate() }
        onActivate()
        return true
    }

    override func point(inside point: CGPoint, with event: UIEvent?) -> Bool {
        super.point(inside: point, with: event) || (!countBadge.isHidden && countBadge.frame.contains(point))
    }
}

final class IndoorMapRoutePin: NSObject, MKAnnotation {
    enum Kind {
        case endpoint, currentLocation

        var size: CGSize {
            switch self {
            case .endpoint: CGSize(width: 22.98, height: 30.64)
            case .currentLocation: CGSize(width: 31.02, height: 41.36)
            }
        }
    }

    let coordinate: CLLocationCoordinate2D
    let label: String
    let kind: Kind
    let fillColor: UIColor
    let strokeColor: UIColor
    let textColor: UIColor

    init(coordinate: CLLocationCoordinate2D, label: String, kind: Kind,
         fillColor: UIColor, strokeColor: UIColor, textColor: UIColor) {
        self.coordinate = coordinate
        self.label = label
        self.kind = kind
        self.fillColor = fillColor
        self.strokeColor = strokeColor
        self.textColor = textColor
    }
}

@MainActor
final class IndoorMapRoutePinView: MKAnnotationView {
    static let reuseID = "indoor-map-route-pin"
    private static let strokeWidth: CGFloat = 1.2925
    private static let labelFont = UIFont(name: "Pretendard-Medium", size: 10.34)
        ?? .systemFont(ofSize: 10.34, weight: .medium)
    private let label = UILabel()

    override init(annotation: (any MKAnnotation)?, reuseIdentifier: String?) {
        super.init(annotation: annotation, reuseIdentifier: reuseIdentifier)
        isEnabled = false
        isAccessibilityElement = true
        displayPriority = .required
        zPriority = .max
        addSubview(label)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func configure(_ pin: IndoorMapRoutePin) {
        annotation = pin
        let size = pin.kind.size
        let format = UIGraphicsImageRendererFormat.preferred()
        if traitCollection.displayScale > 0 { format.scale = traitCollection.displayScale }
        let canvas = CGRect(x: 0, y: 0,
                            width: ceil(size.width * format.scale) / format.scale,
                            height: ceil(size.height * format.scale) / format.scale)
        // Figma의 윤곽 여백은 중앙 정렬한 테두리의 반 두께보다 넓다.
        let inset = size.width / 24
        let outline = CGRect(x: canvas.midX - size.width / 2, y: canvas.midY - size.height / 2,
                             width: size.width, height: size.height).insetBy(dx: inset, dy: inset)
        image = UIGraphicsImageRenderer(size: canvas.size, format: format).image { _ in
            let path = UIBezierPath(cgPath: IndoorMapPinShape.cgPath(in: outline))
            pin.fillColor.setFill()
            path.fill()
            pin.strokeColor.setStroke()
            path.lineWidth = Self.strokeWidth
            path.lineJoinStyle = .round
            path.stroke()
        }
        let tipY = outline.maxY + Self.strokeWidth / 2
        centerOffset = CGPoint(x: 0, y: canvas.midY - tipY)
        label.frame = CGRect(origin: outline.origin, size: CGSize(width: outline.width, height: outline.width))
        label.attributedText = NSAttributedString(string: pin.label, attributes: [
            .font: Self.labelFont,
            .foregroundColor: pin.textColor,
            .kern: -0.2068,
        ])
        label.textAlignment = .center
        accessibilityLabel = pin.label
    }
}
