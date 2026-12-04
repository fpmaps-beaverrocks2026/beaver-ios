// 간판 이미지로 OCR + 매칭 정확도를 측정한다. 앱과 같은 Recognition/ 코드를 그대로 컴파일해서 쓴다.
//
// 빌드:  Tools/evaluate.sh  (또는 아래 swiftc 명령)
// 실행:  evaluate <catalog.json> <간판 이미지 폴더> [--variants basic|harsh|all|clean,far,...] [--save-dir DIR] [--limit N]
//                 [--no-custom-words] [--no-fallback] [--report report.tsv]
//
// 이미지 파일 이름은 "<게임 번호>-..." 로 시작해야 한다 (예: 006-A-red.jpg).

import CoreImage
import Foundation
import ImageIO

// MARK: - 환경 변형 (현장 조건 흉내)

/// 간판 이미지를 현장 조건처럼 바꾸는 방식.
enum Variant: String, CaseIterable, Sendable {
    case clean   // 정면, 가까이
    case far     // 멀리서 (화면 폭의 40%)
    case tiny    // 아주 멀리서 (화면 폭의 25%)
    case tilt    // 비스듬히
    case dark    // 어둡고 흐림
    case motion  // 손떨림
    case occluded // 앞사람 머리가 간판 일부를 가림
    case glare   // 조명 반사로 일부가 하얗게 날아감
    case lowres  // 720p + 강한 JPEG 압축 (오래된 기기, 디지털 줌)
    case combo   // 멀리 + 비스듬히 + 어둡게 + 약간 흐림
    case shake   // 검증용: motion과 방향·세기가 다른 흔들림 (선명화 값을 motion에만 맞추지 않았는지 확인)
    case farShake // 검증용: 멀리 + 흔들림

    /// 기본 조건 (처음 측정한 6가지).
    static let basic: [Variant] = [.clean, .far, .tiny, .tilt, .dark, .motion]
    /// 더 가혹한 조건.
    static let harsh: [Variant] = [.occluded, .glare, .lowres, .combo]
    /// 조정값을 고를 때 쓰지 않은 검증용 조건.
    static let holdout: [Variant] = [.shake, .farShake]

    static let canvas = ToolSupport.canvas
    static let jpegContext = CIContext()

    func apply(to source: CIImage) -> CIImage {
        let background = ToolSupport.background
        func place(_ image: CIImage, width: CGFloat) -> CIImage {
            let scale = width / image.extent.width
            var scaled = image.transformed(by: .init(scaleX: scale, y: scale))
            scaled = scaled.transformed(by: .init(
                translationX: (Self.canvas.width - scaled.extent.width) / 2 - scaled.extent.minX,
                y: (Self.canvas.height - scaled.extent.height) / 2 - scaled.extent.minY))
            return scaled.composited(over: background)
        }
        func blur(_ image: CIImage, _ radius: Double) -> CIImage {
            image.clampedToExtent().applyingGaussianBlur(sigma: radius).cropped(to: image.extent)
        }
        func radialSpot(over image: CIImage, center: CIVector, innerRadius: CGFloat, outerRadius: CGFloat,
                        innerColor: CIColor, outerColor: CIColor) -> CIImage {
            let spot = CIFilter(name: "CIRadialGradient", parameters: [
                "inputCenter": center, "inputRadius0": innerRadius, "inputRadius1": outerRadius,
                "inputColor0": innerColor, "inputColor1": outerColor,
            ])!.outputImage!.cropped(to: image.extent)
            return spot.composited(over: image)
        }

        switch self {
        case .clean:
            return place(source, width: 1500)
        case .far:
            return blur(place(source, width: 770), 0.8)
        case .tiny:
            return blur(place(source, width: 480), 0.6)
        case .tilt:
            let e = source.extent
            let tilted = source.applyingFilter("CIPerspectiveTransform", parameters: [
                "inputTopLeft": CIVector(x: e.minX, y: e.maxY),
                "inputTopRight": CIVector(x: e.maxX, y: e.maxY - e.height * 0.16),
                "inputBottomRight": CIVector(x: e.maxX - e.width * 0.04, y: e.minY + e.height * 0.12),
                "inputBottomLeft": CIVector(x: e.minX, y: e.minY),
            ])
            return place(tilted, width: 1000)
        case .dark:
            let dim = source
                .applyingFilter("CIExposureAdjust", parameters: [kCIInputEVKey: -1.6])
                .applyingFilter("CIColorControls", parameters: [kCIInputContrastKey: 0.75])
            return blur(place(dim, width: 1000), 1.4)
        case .motion:
            return place(source, width: 1000).motionBlurred(radius: 6, angle: 0.3)
        case .occluded:
            let placed = place(source, width: 1100)
            let sign = CGRect(x: (Self.canvas.width - 1100) / 2, y: (Self.canvas.height - 1100 * source.extent.height / source.extent.width) / 2,
                              width: 1100, height: 1100 * source.extent.height / source.extent.width)
            // 머리 세 개: 아래쪽 두 개는 그림·태그를, 위쪽 하나는 제목 일부를 가린다.
            let heads: [(CGFloat, CGFloat, CGFloat)] = [(0.22, 0.05, 0.13), (0.55, 0.1, 0.15), (0.72, 0.8, 0.09)]
            return heads.reduce(placed) { image, head in
                let center = CIVector(x: sign.minX + sign.width * head.0, y: sign.minY + sign.height * head.1)
                let r = sign.width * head.2
                return radialSpot(over: image, center: center, innerRadius: r * 0.92, outerRadius: r,
                                  innerColor: CIColor(red: 0.06, green: 0.05, blue: 0.05, alpha: 1),
                                  outerColor: CIColor(red: 0, green: 0, blue: 0, alpha: 0))
            }
        case .glare:
            let placed = place(source, width: 1100)
            return radialSpot(over: placed, center: CIVector(x: Self.canvas.width * 0.58, y: Self.canvas.height * 0.68),
                              innerRadius: 40, outerRadius: 210,
                              innerColor: CIColor(red: 1, green: 1, blue: 1, alpha: 0.95),
                              outerColor: CIColor(red: 1, green: 1, blue: 1, alpha: 0))
        case .lowres:
            let placed = place(source, width: 1100)
            let small = placed.transformed(by: .init(scaleX: 2.0 / 3, y: 2.0 / 3))
            guard let data = Self.jpegContext.jpegRepresentation(
                    of: small, colorSpace: CGColorSpaceCreateDeviceRGB(),
                    options: [CIImageRepresentationOption(rawValue: kCGImageDestinationLossyCompressionQuality as String): 0.25]),
                  let reloaded = CIImage(data: data)
            else { return small }
            return reloaded
        case .shake:
            return place(source, width: 1100).motionBlurred(radius: 8, angle: 1.4)
        case .farShake:
            return place(source, width: 700).motionBlurred(radius: 4, angle: -0.6)
        case .combo:
            let e = source.extent
            let tilted = source.applyingFilter("CIPerspectiveTransform", parameters: [
                "inputTopLeft": CIVector(x: e.minX, y: e.maxY - e.height * 0.1),
                "inputTopRight": CIVector(x: e.maxX, y: e.maxY),
                "inputBottomRight": CIVector(x: e.maxX, y: e.minY),
                "inputBottomLeft": CIVector(x: e.minX + e.width * 0.05, y: e.minY + e.height * 0.1),
            ])
            .applyingFilter("CIExposureAdjust", parameters: [kCIInputEVKey: -1.2])
            return blur(place(tilted, width: 700), 1.0)
        }
    }
}

// MARK: - 인자

/// 명령줄 인자로 정한 평가 설정.
struct Config: Sendable {
    let catalog: Catalog
    let pipeline: RecognitionPipeline
    let variants: [Variant]
    let files: [URL]
    let reportPath: String?
    let saveDir: String?
    let verbose: Bool
}

/// 명령줄 인자를 읽어 설정을 만든다.
func parseConfig() throws -> Config {
    var cli = CLIArgs()
    let variantNames = cli.option("--variants")
    let limit = cli.option("--limit").flatMap(Int.init)
    let reportPath = cli.option("--report")
    let saveDir = cli.option("--save-dir")
    let languages = cli.option("--languages")
    let noCustomWords = cli.flag("--no-custom-words")
    let noFallback = cli.flag("--no-fallback")
    let noCorrection = cli.flag("--no-correction")
    let noEnhance = cli.flag("--no-enhance")
    let noSharpen = cli.flag("--no-sharpen")
    let noUpscale = cli.flag("--no-upscale")
    let sharpness = cli.option("--sharpness").flatMap(Double.init)
    let sharpRadius = cli.option("--sharp-radius").flatMap(Double.init)
    let minHeight = cli.option("--min-height").flatMap(Float.init)
    let dominance = cli.option("--dominance").flatMap(Double.init)
    let dominanceGap = cli.option("--dominance-gap").flatMap(Double.init)
    let verbose = cli.flag("--verbose")
    guard cli.positional.count == 2 else {
        print("usage: evaluate <catalog.json> <signs-dir> [--variants a,b] [--limit N] [--no-custom-words] [--no-fallback] [--report out.tsv] [--verbose]")
        exit(2)
    }

    var catalog = try Catalog.load(from: URL(filePath: cli.positional[0]))
    if let dominance { catalog = catalog.with { $0.dominance = dominance } }
    if let dominanceGap { catalog = catalog.with { $0.dominanceGap = dominanceGap } }
    var pipeline = RecognitionPipeline(catalog: catalog)
    if noCustomWords { pipeline.configureRecognizers { $0.customWords = [] } }
    if let minHeight { pipeline.configureRecognizers { $0.minimumTextHeight = minHeight } }
    if noCorrection { pipeline.configureRecognizers { $0.usesLanguageCorrection = false } }
    if noEnhance { pipeline.options.enhanceRetry = false }
    if noSharpen { pipeline.options.sharpen = false }
    if noUpscale { pipeline.options.upscale = false }
    if let sharpness { pipeline.options.sharpness = sharpness }
    if let sharpRadius { pipeline.options.sharpenRadius = sharpRadius }
    if let languages {
        pipeline.primary.languages = languages.split(separator: ",").map { Locale.Language(identifier: String($0)) }
    }
    if noFallback { pipeline.options.cjkRetry = false }
    let variants: [Variant] = variantNames.map { names in
        names.split(separator: ",").flatMap { name -> [Variant] in
            switch name {
            case "basic": Variant.basic
            case "harsh": Variant.harsh
            case "holdout": Variant.holdout
            case "all": Variant.allCases
            default: Variant(rawValue: String(name)).map { [$0] } ?? []
            }
        }
    } ?? Variant.basic

    let files = try ToolSupport.signFiles(in: URL(filePath: cli.positional[1]), limit: limit)
    return Config(catalog: catalog, pipeline: pipeline, variants: variants, files: files,
                  reportPath: reportPath, saveDir: saveDir, verbose: verbose)
}

// MARK: - 실행

/// 간판 이미지 하나 · 변형 하나의 평가 결과.
struct Outcome: Sendable {
    let file: String
    let variant: String
    let expected: Int
    let result: MatchResult
    let stage: RecognitionPipeline.Stage
    let ocr: [String]
    let seconds: Double
    /// 정답 게임을 목록에서 뺐을 때 확정된 게임 (목록에 없는 간판을 오인식하는지 측정).
    let unknownAccepted: [GameMatch]

    var isTop1: Bool { result.ranked.first?.game.no == expected }
    var hasExpectedAccept: Bool { result.accepted.contains { $0.game.no == expected } }
    var wrongAccepts: [GameMatch] { result.accepted.filter { $0.game.no != expected } }
    var hasWrongAccept: Bool { !wrongAccepts.isEmpty }
}

/// 결과 한 줄 출력 형식: [변형] 파일 → 번호 제목 점수 근거.
func formatMatchLine(_ outcome: Outcome, _ match: GameMatch) -> String {
    String(format: "[%@] %@ → %d %@ %.2f  %@",
           outcome.variant, outcome.file, match.game.no, match.game.titleKo, match.score,
           match.evidence.joined(separator: ", "))
}

/// 변형별 정확도 · 오인식 · 평균 시간 표를 출력한다.
func printSummary(_ outcomes: [Outcome], variants: [Variant]) {
    print("\n조건      개수   1순위 정답   확정(정답)   확정(오답)   후보만   실패   평균 시간   모르는 간판 오인식")
    var groups = Dictionary(grouping: outcomes, by: \.variant)
    groups["전체"] = outcomes
    for key in variants.map(\.rawValue) + ["전체"] {
        let items = groups[key] ?? []
        let top1 = items.filter(\.isTop1).count
        let acceptedRight = items.filter(\.hasExpectedAccept).count
        let acceptedWrong = items.filter(\.hasWrongAccept).count
        let ambiguous = items.filter { $0.result.verdict == .ambiguous }.count
        let none = items.filter { $0.result.verdict == .none }.count
        let time = items.map(\.seconds).reduce(0, +) / Double(max(items.count, 1))
        let unknown = items.filter { !$0.unknownAccepted.isEmpty }.count
        print(String(format: "%@ %5d   %@      %@      %@     %@  %@   %.2fs     %@",
                     key.padding(toLength: 8, withPad: " ", startingAt: 0), items.count,
                     ToolSupport.pct(top1, items.count), ToolSupport.pct(acceptedRight, items.count), ToolSupport.pct(acceptedWrong, items.count),
                     ToolSupport.pct(ambiguous, items.count), ToolSupport.pct(none, items.count), time, ToolSupport.pct(unknown, items.count)))
    }

    let stages = Dictionary(grouping: outcomes, by: \.stage.rawValue).mapValues(\.count)
    print("\n결과를 얻은 단계: " + stages.sorted { $0.key < $1.key }.map { "\($0.key) \($0.value)" }.joined(separator: ", "))
}

/// 오인식 · 실패 사례를 자세히 출력한다 (`verbose`면 전부).
func printDiagnostics(_ outcomes: [Outcome], verbose: Bool) {
    let unknowns = outcomes.filter { !$0.unknownAccepted.isEmpty }.sorted { ($0.variant, $0.file) < ($1.variant, $1.file) }
    print("\n모르는 간판 오인식 \(unknowns.count)건 (정답 게임을 목록에서 뺐는데 다른 게임으로 확정)")
    for o in unknowns.prefix(verbose ? unknowns.count : 15) {
        for m in o.unknownAccepted { print(formatMatchLine(o, m)) }
    }

    let wrongAccepts = outcomes.filter(\.hasWrongAccept).sorted { ($0.variant, $0.file) < ($1.variant, $1.file) }
    print("\n오답 확정 \(wrongAccepts.count)건")
    for o in wrongAccepts {
        for m in o.wrongAccepts { print(formatMatchLine(o, m)) }
        if verbose { print("    OCR: " + o.ocr.joined(separator: " | ")) }
    }

    let failures = outcomes.filter { !$0.hasExpectedAccept }.sorted { ($0.variant, $0.file) < ($1.variant, $1.file) }
    print("\n확정 실패 \(failures.count)건" + (verbose ? "" : " (자세히: --verbose)"))
    for o in failures.prefix(verbose ? failures.count : 25) {
        let best = o.result.ranked.first.map { String(format: "%d %@ %.2f", $0.game.no, $0.game.titleKo, $0.score) } ?? "없음"
        let wrong = o.hasWrongAccept ? " ⚠️오답확정" : ""
        print("[\(o.variant)] \(o.file) → \(best)\(wrong)")
        if verbose {
            print("    OCR: " + o.ocr.joined(separator: " | "))
            for m in o.result.ranked.prefix(3) {
                print(String(format: "    %3d %@ %.2f  %@", m.game.no, m.game.titleKo, m.score, m.evidence.joined(separator: ", ")))
            }
        }
    }
}

/// 모든 결과를 TSV로 저장한다 (매처 속도 측정 `Bench`의 입력으로도 쓴다).
func writeReport(_ outcomes: [Outcome], to reportPath: String) throws {
    var tsv = "file\tvariant\texpected\tbest\tscore\tverdict\taccepted_ok\tocr\n"
    for o in outcomes.sorted(by: { ($0.file, $0.variant) < ($1.file, $1.variant) }) {
        let best = o.result.ranked.first
        tsv += "\(o.file)\t\(o.variant)\t\(o.expected)\t\(best?.game.no ?? -1)\t"
        tsv += String(format: "%.3f", best?.score ?? 0)
        tsv += "\t\(o.result.verdict)\t\(o.hasExpectedAccept)\t"
        tsv += o.ocr.joined(separator: " | ").replacingOccurrences(of: "\t", with: " ") + "\n"
    }
    try tsv.write(toFile: reportPath, atomically: true, encoding: .utf8)
    print("\n리포트: \(reportPath)")
}

// 설정을 읽고, 간판 × 변형 작업을 병렬로 돌린다.

let config = try parseConfig()
let leaveOneOut = ToolSupport.leaveOneOutMatchers(for: config.catalog)
let context = CIContext()

let jobs = config.files.flatMap { file in config.variants.map { (file: file, variant: $0) } }
let outcomes = try await ToolSupport.runPool(jobs) { job in
    let expected = ToolSupport.expectedGameNumber(for: job.file)
    guard let source = CIImage(contentsOf: job.file) else { throw CocoaError(.fileReadCorruptFile) }
    let image = job.variant.apply(to: source)
    guard let cg = context.createCGImage(image, from: image.extent) else { throw CocoaError(.fileReadUnknown) }
    if let saveDir = config.saveDir {
        let url = URL(filePath: saveDir).appending(path: "\(job.variant.rawValue)-\(job.file.lastPathComponent)")
        try? context.writeJPEGRepresentation(of: CIImage(cgImage: cg), to: url, colorSpace: CGColorSpaceCreateDeviceRGB())
    }
    let start = Date()
    let analysis = try await config.pipeline.analyze(cg)
    return Outcome(file: job.file.lastPathComponent, variant: job.variant.rawValue, expected: expected,
                   result: analysis.result, stage: analysis.stage, ocr: analysis.lines.map(\.text),
                   seconds: Date().timeIntervalSince(start),
                   unknownAccepted: leaveOneOut[expected]?.match(analysis.lines).accepted ?? [])
}

printSummary(outcomes, variants: config.variants)
printDiagnostics(outcomes, verbose: config.verbose)
if let reportPath = config.reportPath {
    try writeReport(outcomes, to: reportPath)
}
