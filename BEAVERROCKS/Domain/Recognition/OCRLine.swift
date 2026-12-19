import CoreGraphics

/// 한 줄에 대한 OCR 해석 하나 (Vision은 한 줄에 여러 해석을 준다).
nonisolated struct OCRCandidate: Sendable, Hashable {
    /// 읽은 글자.
    let text: String
    /// 신뢰도 (0~1).
    let confidence: Float
}

/// OCR이 찾은 한 줄. 후보는 신뢰도 높은 순.
nonisolated struct OCRLine: Sendable, Hashable {
    /// 해석 후보들 (첫 번째가 가장 그럴듯하다).
    let candidates: [OCRCandidate]
    /// 이미지 기준 정규화 좌표 (0~1, 원점은 왼쪽 위).
    let box: CGRect

    /// 가장 그럴듯한 해석의 글자.
    var text: String { candidates.first?.text ?? "" }
}

extension CGRect {
    /// 부분 영역 안의 정규화 좌표(0~1)를 바깥 영역 기준 좌표로 바꾼다.
    nonisolated func mapped(into region: CGRect) -> CGRect {
        CGRect(x: region.minX + minX * region.width,
               y: region.minY + minY * region.height,
               width: width * region.width,
               height: height * region.height)
    }
}
