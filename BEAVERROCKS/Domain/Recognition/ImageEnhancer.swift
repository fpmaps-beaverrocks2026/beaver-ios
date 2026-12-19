import CoreGraphics
import CoreImage
import CoreVideo
import ImageIO

/// 재인식용 이미지 가공: 글자가 있는 영역을 잘라 확대하고 선명하게 만든다.
/// 멀리 있는 간판(글자가 작음)과 흔들린 프레임(글자가 번짐)에서 OCR이 다시 읽을 기회를 준다.
nonisolated enum ImageEnhancer {
    /// Core Image 렌더러. 매번 만들면 비싸므로 하나를 재사용한다.
    private static let context = CIContext(options: [.cacheIntermediates: false])

    /// 가공한 이미지와, 그것이 원본의 어느 영역인지.
    struct Output {
        /// OCR에 넘길 가공 이미지.
        let image: CGImage
        /// 원본 이미지에서 잘라낸 영역 (정규화 좌표, 원점 왼쪽 위).
        let region: CGRect
    }

    /// 카메라 프레임을 똑바로 세운 Core Image 이미지로 바꾼다.
    static func image(from frame: CameraFrame, orientation: CGImagePropertyOrientation) -> CIImage {
        CIImage(cvPixelBuffer: frame.buffer).oriented(orientation)
    }

    /// 원본에서 `region`을 잘라 확대하고, `sharpen`이면 선명하게 · 대비를 높인다.
    /// 영역이 너무 작으면(가로 32px · 세로 16px 미만) nil.
    ///
    /// - Parameters:
    ///   - region: 잘라낼 영역 (정규화 좌표, 원점 왼쪽 위). nil이면 전체.
    ///   - targetWidth: 잘라낸 영역을 이 너비(px)까지 키운다 (최대 2.5배).
    static func enhance(_ source: CIImage, region: CGRect?, sharpen: Bool, sharpness: Double = 0.9, radius: Double = 2.5,
                        targetWidth: CGFloat = 1800) -> Output? {
        let e = source.extent
        let normalized = (region ?? CGRect(x: 0, y: 0, width: 1, height: 1))
            .intersection(CGRect(x: 0, y: 0, width: 1, height: 1))
        // Core Image 좌표는 원점이 왼쪽 아래.
        let crop = CGRect(x: e.minX + normalized.minX * e.width,
                          y: e.minY + (1 - normalized.maxY) * e.height,
                          width: normalized.width * e.width,
                          height: normalized.height * e.height).integral.intersection(e)
        guard crop.width >= 32, crop.height >= 16 else { return nil }

        var image = source.cropped(to: crop)
            .transformed(by: CGAffineTransform(translationX: -crop.minX, y: -crop.minY))
        let scale = min(2.5, max(1, targetWidth / crop.width))
        if scale > 1.05 {
            image = image.applyingFilter("CILanczosScaleTransform", parameters: [
                kCIInputScaleKey: scale, kCIInputAspectRatioKey: 1,
            ])
        }
        if sharpen {
            image = image
                .applyingFilter("CISharpenLuminance", parameters: [kCIInputSharpnessKey: sharpness, kCIInputRadiusKey: radius])
                .applyingFilter("CIColorControls", parameters: [kCIInputContrastKey: 1.15])
        }
        guard let cg = context.createCGImage(image, from: image.extent) else { return nil }
        let used = CGRect(x: (crop.minX - e.minX) / e.width,
                          y: 1 - (crop.maxY - e.minY) / e.height,
                          width: crop.width / e.width,
                          height: crop.height / e.height)
        return Output(image: cg, region: used)
    }

    /// 읽힌 줄들을 감싸는 영역을 넉넉하게 잡는다. 줄이 없으면 nil (전체 사용).
    static func textRegion(of lines: [OCRLine]) -> CGRect? {
        guard var union = lines.first?.box else { return nil }
        for line in lines.dropFirst() { union = union.union(line.box) }
        let padX = max(union.width * 0.25, 0.05)
        let padY = max(union.height * 0.35, 0.05)
        return union.insetBy(dx: -padX, dy: -padY)
    }

    /// 잘라낸 이미지 기준 박스를 원본 기준으로 되돌린다.
    static func mapBack(_ lines: [OCRLine], from region: CGRect) -> [OCRLine] {
        lines.map { line in
            OCRLine(candidates: line.candidates, box: line.box.mapped(into: region))
        }
    }
}
