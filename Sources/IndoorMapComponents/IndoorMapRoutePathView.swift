import MapKit
import UIKit

/// Figma 844:4107의 경로 점을 화면 좌표에 그린다.
final class IndoorMapRoutePathView: UIView {
    private static let radius: CGFloat = 5.93 / 2
    private static let outline: CGFloat = 0.8
    private static let spacing: CGFloat = 8.15

    private let outlines = CAShapeLayer()
    private let dots = CAShapeLayer()

    override init(frame: CGRect) {
        super.init(frame: frame)
        isUserInteractionEnabled = false
        isAccessibilityElement = false
        outlines.fillColor = CGColor(red: 0x83 / 255, green: 0x10 / 255, blue: 0x10 / 255, alpha: 1)
        layer.addSublayer(outlines)
        layer.addSublayer(dots)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func update(points: [CGPoint], color: UIColor, avoiding pins: [CGRect]) {
        let outlinePath = CGMutablePath()
        let dotPath = CGMutablePath()
        let outerRadius = Self.radius + Self.outline
        let visible = bounds.insetBy(dx: -outerRadius, dy: -outerRadius)
        var next: CGFloat = 0

        for (start, end) in zip(points, points.dropFirst()) {
            let dx = end.x - start.x
            let dy = end.y - start.y
            let length = hypot(dx, dy)
            guard length.isFinite, length > 0 else { continue }

            while next < length {
                let x = start.x + dx * (next / length)
                let y = start.y + dy * (next / length)
                let center = CGPoint(x: x, y: y)
                if visible.contains(center) && !pins.contains(where: { $0.contains(center) }) {
                    outlinePath.addEllipse(in: CGRect(x: x - outerRadius, y: y - outerRadius,
                                                      width: outerRadius * 2, height: outerRadius * 2))
                    dotPath.addEllipse(in: CGRect(x: x - Self.radius, y: y - Self.radius,
                                                  width: Self.radius * 2, height: Self.radius * 2))
                }
                next += Self.spacing
            }
            next -= length
        }

        CATransaction.begin()
        CATransaction.setDisableActions(true)
        dots.fillColor = color.cgColor
        outlines.path = outlinePath
        dots.path = dotPath
        CATransaction.commit()
    }
}
