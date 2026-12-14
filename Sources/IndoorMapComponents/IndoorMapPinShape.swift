import SwiftUI

/// 원형 머리와 아래쪽 꼭짓점을 잇는 지도 핀입니다.
public struct IndoorMapPinShape: Shape {
    public init() {}

    public func path(in rect: CGRect) -> Path {
        Path(Self.cgPath(in: rect))
    }

    /// 꼬리 끝은 `rect`의 아래 가운데에 놓입니다. 테두리를 그릴 여백은 호출부에서 확보합니다.
    public static func cgPath(in rect: CGRect) -> CGPath {
        let path = CGMutablePath()
        guard rect.width > 0, rect.height > 0 else { return path }

        // 낮은 프레임에서도 시안의 윤곽 비율(너비:높이 11:15) 안에 원이 들어가도록 한다.
        let radius = min(rect.width / 2, rect.height * 11 / 30)
        let center = CGPoint(x: rect.midX, y: rect.minY + radius)
        let tip = CGPoint(x: rect.midX, y: rect.maxY)
        // 반지름과 접선이 수직인 지점까지 직선을 잇고, 원호를 따라 반대쪽 접점으로 간다.
        let tangentAngle = asin(radius / (tip.y - center.y))
        path.move(to: tip)
        path.addArc(center: center, radius: radius,
                    startAngle: .pi - tangentAngle, endAngle: 2 * .pi + tangentAngle,
                    clockwise: false)
        path.closeSubpath()
        return path
    }
}
