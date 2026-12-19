import SwiftUI

/// 네 모서리에만 꺾인 선을 그리는 촬영 가이드 틀 (스캔 화면).
struct CornerBracketFrame: Shape {
    /// 모서리 선 한쪽 길이.
    var length: CGFloat = 60
    var verticalLength: CGFloat?

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let horizontal = min(length, rect.width / 2)
        let vertical = min(verticalLength ?? length, rect.height / 2)
        // 왼쪽 위
        path.move(to: CGPoint(x: rect.minX, y: rect.minY + vertical))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.minX + horizontal, y: rect.minY))
        // 오른쪽 위
        path.move(to: CGPoint(x: rect.maxX - horizontal, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY + vertical))
        // 오른쪽 아래
        path.move(to: CGPoint(x: rect.maxX, y: rect.maxY - vertical))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.maxX - horizontal, y: rect.maxY))
        // 왼쪽 아래
        path.move(to: CGPoint(x: rect.minX + horizontal, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY - vertical))
        return path
    }
}
