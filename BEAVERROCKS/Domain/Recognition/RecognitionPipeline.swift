import CoreGraphics
import CoreImage
import CoreVideo
import Foundation
import ImageIO

/// 이미지 한 장 → OCR → 매칭. 앱과 평가 도구가 같은 순서를 쓴다.
///
/// 1. 한국어 + 영어로 읽는다 (대부분의 간판).
/// 2. 확정하지 못했고 재시도가 허용되면:
///    a. 전체 이미지를 선명하게 만들어 다시 읽는다 (흔들린 프레임).
///    b. 글자가 있는 영역을 잘라 확대·선명화해서 다시 읽는다 (먼 간판).
///    c. 그래도 안 되면 중국어 우선으로 읽는다 (한자 제목 간판).
///       중국어를 항상 우선하면 한국어 인식률이 크게 떨어지므로 필요할 때만 쓴다.
nonisolated struct RecognitionPipeline: Sendable {
    /// 결과를 얻은 인식 단계 (평가 도구 보고서에 이름이 찍힌다).
    enum Stage: String, Sendable {
        case primary = "기본"
        case sharpen = "선명화"
        case upscale = "확대"
        case cjk = "중국어"
    }

    /// 이미지 한 장의 분석 결과.
    struct Analysis: Sendable {
        /// 결과를 낸 단계에서 읽은 줄 (원본 이미지 기준 좌표).
        let lines: [OCRLine]
        /// 그 줄로 매칭한 결과.
        let result: MatchResult
        /// 어떤 단계에서 결과를 얻었는지.
        let stage: Stage
        /// 기본 인식 외에 추가로 실행한 재시도 OCR 횟수 (0~3).
        var executedRetries = 0
    }

    /// 재시도 단계를 켜고 끄는 값. 평가 도구에서 단계별 효과를 비교할 때 바꾼다.
    struct Options: Sendable {
        /// 선명화 · 확대 재시도를 할지.
        var enhanceRetry = true
        /// 선명화 재시도 (a단계).
        var sharpen = true
        /// 글자 영역 확대 재시도 (b단계).
        var upscale = true
        /// 중국어 우선 재시도 (c단계).
        var cjkRetry = true
        /// 선명화 세기.
        var sharpness = 2.5
        /// 선명화 반경(px).
        var sharpenRadius = 5.0
    }

    /// OCR 줄을 카탈로그와 맞춰 보는 매처.
    let matcher: TitleMatcher
    /// 기본 인식기 (한국어 + 영어).
    var primary: TextRecognizer
    /// 중국어 우선 인식기 (중국어 + 한국어 + 영어).
    var cjk: TextRecognizer
    /// 재시도 설정.
    var options = Options()

    /// 카탈로그로 매처와 인식기를 만든다. 인식기에는 제목 · 팀 이름을 보정 단어로 넣는다.
    init(catalog: Catalog) {
        matcher = TitleMatcher(catalog: catalog)
        primary = TextRecognizer(customWords: catalog.customWords)
        cjk = primary
        cjk.languages = ["zh-Hans", "ko-KR", "en-US"].map { Locale.Language(identifier: $0) }
    }

    /// 두 인식기의 설정을 한꺼번에 바꾼다 (예: 읽을 영역 지정).
    mutating func configureRecognizers(_ body: (inout TextRecognizer) -> Void) {
        body(&primary)
        body(&cjk)
    }

    /// 이미지 한 장을 분석한다 (데모 간판, 평가 도구). 메인 스레드 밖에서 돈다.
    @concurrent
    func analyze(_ image: CGImage, orientation: CGImagePropertyOrientation = .up, allowRetry: Bool = true) async throws -> Analysis {
        let lines = try await primary.recognize(image, orientation: orientation)
        return try await finish(lines, allowRetry: allowRetry) {
            CIImage(cgImage: image).oriented(orientation)
        } read: { recognizer in
            try await recognizer.recognize(image, orientation: orientation)
        }
    }

    /// 카메라 프레임 하나를 분석한다. `allowRetry`가 false면 기본 인식만 한다 (`RetryGate`가 정한다).
    @concurrent
    func analyze(_ frame: CameraFrame, orientation: CGImagePropertyOrientation, allowRetry: Bool) async throws -> Analysis {
        let lines = try await primary.recognize(frame.buffer, orientation: orientation)
        return try await finish(lines, allowRetry: allowRetry) {
            ImageEnhancer.image(from: frame, orientation: orientation)
        } read: { recognizer in
            try await recognizer.recognize(frame.buffer, orientation: orientation)
        }
    }

    /// 기본 인식 결과로 매칭하고, 확정하지 못했으면 재시도 단계를 차례로 돈다. 확정되면 바로 멈춘다.
    /// - `source`: 재시도용으로 가공할 원본 이미지 (필요할 때만 만든다).
    /// - `read`: 원본을 다른 인식기로 다시 읽는 방법 (중국어 재시도).
    private func finish(
        _ lines: [OCRLine],
        allowRetry: Bool,
        source: () -> CIImage,
        read: (TextRecognizer) async throws -> [OCRLine]
    ) async throws -> Analysis {
        var best = Analysis(lines: lines, result: matcher.match(lines), stage: .primary)
        guard allowRetry, !Self.hasBoxedAccept(best.result) else { return best }
        var retries = 0

        if options.enhanceRetry {
            let image = source()
            // a. 전체를 선명하게 (흔들림에 가장 효과적)
            if options.sharpen,
               let sharp = ImageEnhancer.enhance(image, region: nil, sharpen: true, sharpness: options.sharpness,
                                                 radius: options.sharpenRadius, targetWidth: 0) {
                retries += 1
                let retryLines = try await primary.recognize(sharp.image)
                best = better(best, Analysis(lines: retryLines, result: matcher.match(retryLines), stage: .sharpen))
                if Self.hasBoxedAccept(best.result) {
                    best.executedRetries = retries
                    return best
                }
            }
            // b. 글자 영역만 잘라 확대 (먼 간판). 뷰파인더 영역(ROI) 안에서만 자르고, 화면 대부분이면 건너뛴다.
            let roi = primary.regionOfInterest ?? CGRect(x: 0, y: 0, width: 1, height: 1)
            if options.upscale,
               let rawRegion = ImageEnhancer.textRegion(of: best.lines.isEmpty ? lines : best.lines),
               case let region = rawRegion.intersection(roi),
               !region.isNull,
               region.width * region.height < 0.5,
               let zoomed = ImageEnhancer.enhance(image, region: region, sharpen: options.sharpen,
                                                  sharpness: options.sharpness * 0.5, radius: options.sharpenRadius * 0.5) {
                retries += 1
                // 잘라낸 이미지에는 ROI를 쓰지 않는다 (이미 필요한 부분만 남아 있다).
                let retryLines = ImageEnhancer.mapBack(try await primary.withoutRegionOfInterest.recognize(zoomed.image),
                                                       from: zoomed.region)
                best = better(best, Analysis(lines: retryLines, result: matcher.match(retryLines), stage: .upscale))
                if Self.hasBoxedAccept(best.result) {
                    best.executedRetries = retries
                    return best
                }
            }
        }

        // 중국어 재시도는 한국어·영어로 한 글자도 못 읽었어도 한다. 흔들린 한자 간판은 한국어 인식기로는
        // 아무것도 안 읽히고 중국어 인식기로만 읽힌다. 카메라에서는 재시도 자체가 1초에 한 번이라 부담이 작다.
        if options.cjkRetry {
            retries += 1
            let retryLines = try await read(cjk)
            best = better(best, Analysis(lines: retryLines, result: matcher.match(retryLines), stage: .cjk))
        }
        best.executedRetries = retries
        return best
    }

    /// 제목 위치(`box`)까지 찾은 확정이 있는지.
    /// 팀·부스·소개만 맞은 확정(`box == nil`)은 화면에 간판 박스를 그릴 수 없으므로 중국어 등 재시도를 계속한다.
    private static func hasBoxedAccept(_ result: MatchResult) -> Bool {
        result.accepted.contains { $0.box != nil }
    }

    /// 두 결과 중 더 나은 것: 제목 위치 있는 확정 > 제목 위치 없는 확정 > 애매함 > 없음 순, 같으면 1위 점수가 높은 쪽.
    private func better(_ a: Analysis, _ b: Analysis) -> Analysis {
        func rank(_ x: Analysis) -> (Int, Double) {
            let level = switch x.result.verdict {
            case .accepted: Self.hasBoxedAccept(x.result) ? 3 : 2
            case .ambiguous: 1
            case .none: 0
            }
            return (level, x.result.accepted.first?.score ?? x.result.ranked.first?.score ?? 0)
        }
        return rank(b) > rank(a) ? b : a
    }
}

/// 카메라 프레임 하나. CVPixelBuffer를 다른 작업으로 넘기기 위한 포장.
nonisolated struct CameraFrame: @unchecked Sendable {
    /// 카메라가 준 픽셀 버퍼 (세로로 돌리기 전, 가로 방향).
    let buffer: CVPixelBuffer
}
