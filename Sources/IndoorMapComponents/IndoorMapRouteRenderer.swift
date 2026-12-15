import MapKit
import UIKit

/// Figma 844:4107의 Progress walker를 지도 위에 일정한 간격으로 그린다.
final class IndoorMapRouteRenderer: MKOverlayRenderer {
    private let polyline: MKPolyline
    private let dotColor: CGColor
    private static let outlineColor = CGColor(red: 0x83 / 255, green: 0x10 / 255, blue: 0x10 / 255, alpha: 1)
    private static let diameter: CGFloat = 5.93
    private static let outline: CGFloat = 0.8
    private static let spacing: CGFloat = 8.15

    init(polyline: MKPolyline, dotColor: UIColor) {
        self.polyline = polyline
        self.dotColor = dotColor.cgColor
        super.init(overlay: polyline)
    }

    override func draw(_ mapRect: MKMapRect, zoomScale: MKZoomScale, in context: CGContext) {
        guard polyline.pointCount >= 2, zoomScale > 0 else { return }

        let points = polyline.points()
        let radius = Self.diameter / (2 * zoomScale)
        let outerRadius = radius + Self.outline / zoomScale
        let step = Self.spacing / zoomScale
        let visible = rect(for: mapRect).insetBy(dx: -outerRadius, dy: -outerRadius)
        let outlines = CGMutablePath()
        let fills = CGMutablePath()
        var previous = point(for: points[0])
        var nextDot: CGFloat = 0

        for index in 1..<polyline.pointCount {
            let end = point(for: points[index])
            let dx = end.x - previous.x
            let dy = end.y - previous.y
            let length = hypot(dx, dy)
            guard length > 0 else { continue }

            while nextDot < length {
                let x = previous.x + dx * (nextDot / length)
                let y = previous.y + dy * (nextDot / length)
                if visible.contains(CGPoint(x: x, y: y)) {
                    outlines.addEllipse(in: CGRect(x: x - outerRadius, y: y - outerRadius,
                                                   width: outerRadius * 2, height: outerRadius * 2))
                    fills.addEllipse(in: CGRect(x: x - radius, y: y - radius,
                                                width: radius * 2, height: radius * 2))
                }
                nextDot += step
            }
            nextDot -= length
            previous = end
        }

        context.setFillColor(Self.outlineColor)
        context.addPath(outlines)
        context.fillPath()
        context.setFillColor(dotColor)
        context.addPath(fills)
        context.fillPath()
    }
}
