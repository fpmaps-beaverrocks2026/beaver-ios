import CoreGraphics
import CoreVideo
import Foundation
import ImageIO
import Vision

/// Vision으로 이미지에서 글자 줄을 읽는다. 앱(카메라 프레임)과 Mac 평가 도구(간판 이미지)가 같이 쓴다.
nonisolated struct TextRecognizer: Sendable {
    /// 읽을 언어 (앞쪽일수록 우선).
    var languages: [Locale.Language] = [Locale.Language(identifier: "ko-KR"), Locale.Language(identifier: "en-US")]
    /// 카탈로그의 제목·팀 이름. 언어 보정이 이 단어 쪽으로 읽도록 돕는다.
    var customWords: [String] = []
    /// 이미지 높이 대비 이보다 작은 글자는 무시한다.
    var minimumTextHeight: Float = 0.01
    /// 언어 모델로 철자를 보정할지. 켜면 `customWords` 쪽으로 읽힌다.
    var usesLanguageCorrection = true
    /// 이 영역만 읽는다 (정규화 좌표, 원점 왼쪽 위). 화면에 보이는 부분만 읽으면 빠르고,
    /// 화면 밖 글자를 잘못 인식하지도 않는다. 결과 좌표는 다시 전체 이미지 기준으로 돌려준다.
    var regionOfInterest: CGRect?

    /// 읽을 영역 제한을 뺀 사본 (이미 잘라낸 이미지를 읽을 때).
    var withoutRegionOfInterest: TextRecognizer {
        var copy = self
        copy.regionOfInterest = nil
        return copy
    }

    /// 지금 설정으로 Vision 글자 인식 요청을 만든다 (정확도 우선).
    private func makeRequest() -> RecognizeTextRequest {
        var request = RecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.recognitionLanguages = languages
        request.usesLanguageCorrection = usesLanguageCorrection
        request.customWords = customWords
        request.minimumTextHeightFraction = minimumTextHeight
        if let roi = regionOfInterest {
            // Vision 좌표는 원점이 왼쪽 아래.
            request.regionOfInterest = NormalizedRect(x: roi.minX, y: 1 - roi.maxY, width: roi.width, height: roi.height)
        }
        return request
    }

    /// 이미지 한 장에서 글자 줄을 읽는다.
    func recognize(_ image: CGImage, orientation: CGImagePropertyOrientation = .up) async throws -> [OCRLine] {
        lines(from: try await makeRequest().perform(on: image, orientation: orientation))
    }

    /// 카메라 픽셀 버퍼에서 글자 줄을 읽는다 (CGImage로 바꾸는 비용 없이).
    func recognize(_ pixelBuffer: CVPixelBuffer, orientation: CGImagePropertyOrientation) async throws -> [OCRLine] {
        lines(from: try await makeRequest().perform(on: pixelBuffer, orientation: orientation))
    }

    /// Vision 결과를 `OCRLine`으로 바꾼다. 줄마다 해석 후보를 3개까지 남긴다.
    private func lines(from observations: [RecognizedTextObservation]) -> [OCRLine] {
        let roi = regionOfInterest ?? CGRect(x: 0, y: 0, width: 1, height: 1)
        return observations.map { observation in
            // Vision 좌표는 ROI 기준이고 원점이 왼쪽 아래 → 전체 이미지·왼쪽 위 기준으로 바꾼다.
            let b = observation.boundingBox
            let inROI = CGRect(x: b.origin.x, y: 1 - b.origin.y - b.height, width: b.width, height: b.height)
            let candidates = observation.topCandidates(3).map {
                OCRCandidate(text: $0.string, confidence: $0.confidence)
            }
            return OCRLine(candidates: candidates, box: inROI.mapped(into: roi))
        }
    }
}

extension Catalog {
    /// OCR 언어 보정에 넘길 단어 목록.
    nonisolated var customWords: [String] {
        var words = Set<String>()
        for game in games {
            for title in game.allTitles {
                words.insert(title)
                words.insert(TextNormalizer.splitSubtitle(title).main)
            }
            words.insert(game.teamKo)
            words.insert(game.teamEn)
        }
        return words.sorted()
    }
}
