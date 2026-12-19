import CoreGraphics

/// 정규화 좌표(원점 왼쪽 위)를 화면에 그려진 이미지 위의 좌표로 바꾼다.
enum ImageGeometry {
    /// `fill`이 true면 꽉 채움(넘치는 부분 잘림, 카메라 미리보기), false면 전체가 보이게 맞춤(데모 간판).
    static func viewRect(for normalized: CGRect, imageSize: CGSize, in viewSize: CGSize, fill: Bool) -> CGRect {
        guard imageSize.width > 0, imageSize.height > 0 else { return .zero }
        let sx = viewSize.width / imageSize.width
        let sy = viewSize.height / imageSize.height
        let scale = fill ? max(sx, sy) : min(sx, sy)
        let shown = CGSize(width: imageSize.width * scale, height: imageSize.height * scale)
        let origin = CGPoint(x: (viewSize.width - shown.width) / 2, y: (viewSize.height - shown.height) / 2)
        return normalized.mapped(into: CGRect(origin: origin, size: shown))
    }
}
