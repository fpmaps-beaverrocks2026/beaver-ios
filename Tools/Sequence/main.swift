// 카메라 연속 프레임 시뮬레이터.
//
// 간판마다 손에 든 카메라처럼 매번 조금씩 다른 프레임(크기, 위치, 기울기, 흔들림, 밝기)을 만들어
// 앱과 같은 순서(OCR → 재시도 규칙 → 프레임 합치기 → 안정화)로 돌리고,
// "몇 초 만에 확정하는지"와 "틀리게 확정하는지"를 확정 규칙별로 비교한다.
//
// 실행: Tools/sequence.sh <간판 이미지 폴더> [--frames 8] [--limit N] [--scenario handheld|shaky|all] [--seed 1]
import CoreImage
import Foundation

// MARK: - 프레임 생성

/// 시드가 같으면 같은 프레임 변형을 만드는 작은 난수 생성기 (결과를 재현하기 위해).
struct SplitMix {
    var state: UInt64
    /// 다음 64비트 난수.
    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
    /// `a`와 `b` 사이의 실수 난수.
    mutating func uniform(_ a: Double, _ b: Double) -> Double {
        a + (b - a) * Double(next() >> 11) / Double(1 << 53)
    }
}

/// 프레임을 만드는 촬영 상황.
enum Scenario: String, CaseIterable, Sendable {
    case handheld // 보통으로 들고 비춤: 대부분 선명, 가끔 흔들림
    case shaky    // 걸으면서 비춤: 흔들린 프레임이 많음
    case far      // 멀리서 비춤

    func frame(_ source: CIImage, _ rng: inout SplitMix) -> CIImage {
        let canvas = ToolSupport.canvas
        let background = ToolSupport.background
        let width: Double = switch self {
        case .handheld, .shaky: rng.uniform(700, 1300)
        case .far: rng.uniform(420, 650)
        }
        let blurRoll = rng.uniform(0, 1)
        let blur: Double = switch self {
        case .handheld, .far: blurRoll < 0.6 ? rng.uniform(0, 1.5) : blurRoll < 0.9 ? rng.uniform(1.5, 5) : rng.uniform(5, 9)
        case .shaky: blurRoll < 0.25 ? rng.uniform(0, 1.5) : blurRoll < 0.6 ? rng.uniform(1.5, 5) : rng.uniform(5, 10)
        }
        let angle = rng.uniform(0, .pi)
        let tilt = rng.uniform(-0.05, 0.05)
        let exposure = rng.uniform(-0.9, 0.2)
        let dx = rng.uniform(-120, 120), dy = rng.uniform(-80, 80)

        let scale = width / source.extent.width
        var image = source
            .transformed(by: CGAffineTransform(rotationAngle: tilt).scaledBy(x: scale, y: scale))
        image = image.transformed(by: .init(
            translationX: (canvas.width - image.extent.width) / 2 - image.extent.minX + dx,
            y: (canvas.height - image.extent.height) / 2 - image.extent.minY + dy))
        image = image.applyingFilter("CIExposureAdjust", parameters: [kCIInputEVKey: exposure])
            .composited(over: background)
        if blur > 0.3 {
            image = image.motionBlurred(radius: blur, angle: angle, croppedTo: background.extent)
        }
        return image
    }
}

// MARK: - 인자

var cli = CLIArgs()
let frameCount = cli.option("--frames").flatMap(Int.init) ?? 8
let limit = cli.option("--limit").flatMap(Int.init)
let seed = cli.option("--seed").flatMap(UInt64.init) ?? 1
let scenarios: [Scenario] = cli.option("--scenario").map { name in
    name == "all" ? Scenario.allCases : name.split(separator: ",").compactMap { Scenario(rawValue: String($0)) }
} ?? [.handheld, .shaky]
guard cli.positional.count == 2 else {
    print("usage: sequence <catalog.json> <signs-dir> [--frames 8] [--limit N] [--scenario handheld,shaky,far|all] [--seed 1]")
    exit(2)
}

let catalog = try Catalog.load(from: URL(filePath: cli.positional[0]))
let pipeline = RecognitionPipeline(catalog: catalog)
let files = try ToolSupport.signFiles(in: URL(filePath: cli.positional[1]), limit: limit)
let leaveOneOut = ToolSupport.leaveOneOutMatchers(for: catalog)

// MARK: - 녹화 (OCR은 한 번만 돌리고, 확정 규칙은 녹화본으로 비교한다)

/// 프레임 한 장의 OCR 결과 녹화본.
struct RecordedFrame: Sendable {
    /// 재시도 없이 읽은 줄.
    let primary: [OCRLine]
    /// 재시도까지 한 줄 (기본에서 확정됐으면 같다).
    let retried: [OCRLine]
    /// 재시도 단계를 몇 번 돌렸는지 (시간 계산에 쓴다).
    let retryStages: Int
}

/// 간판 하나 · 상황 하나의 연속 프레임 녹화본.
struct Recording: Sendable {
    let file: String
    let scenario: Scenario
    let expected: Int
    let frames: [RecordedFrame]
    let ocrSeconds: Double
}

/// 프레임 이미지를 만드는 Core Image 렌더러.
let context = CIContext()

/// 간판 이미지로 흔들린 연속 프레임을 만들어 OCR을 돌리고 녹화한다.
@Sendable
func record(_ file: URL, _ scenario: Scenario) async throws -> Recording {
    let expected = ToolSupport.expectedGameNumber(for: file)
    guard let source = CIImage(contentsOf: file) else { throw CocoaError(.fileReadCorruptFile) }
    var rng = SplitMix(state: seed &* 1_000_003 &+ UInt64(expected) &* 7919
                       &+ UInt64(file.lastPathComponent.utf8.reduce(0) { $0 &* 31 &+ Int($1) }.magnitude)
                       &+ UInt64(Scenario.allCases.firstIndex(of: scenario)!) &* 104_729)
    var frames: [RecordedFrame] = []
    var seconds = 0.0
    for _ in 0..<frameCount {
        let image = scenario.frame(source, &rng)
        guard let cg = context.createCGImage(image, from: image.extent) else { continue }
        let start = Date()
        let primary = try await pipeline.analyze(cg, allowRetry: false)
        seconds += Date().timeIntervalSince(start)
        if primary.result.verdict == .accepted {
            frames.append(RecordedFrame(primary: primary.lines, retried: primary.lines, retryStages: 0))
        } else {
            let full = try await pipeline.analyze(cg, allowRetry: true)
            frames.append(RecordedFrame(primary: primary.lines, retried: full.lines, retryStages: full.executedRetries))
        }
    }
    return Recording(file: file.lastPathComponent, scenario: scenario, expected: expected, frames: frames,
                     ocrSeconds: seconds / Double(max(frames.count, 1)))
}

let jobs = files.flatMap { file in scenarios.map { (file, $0) } }
let recordings = try await ToolSupport.runPool(jobs, work: record)

// MARK: - 재생

/// 비교할 확정 규칙 (안정화 횟수 · 프레임 합치기).
struct Policy {
    let name: String
    var requiredHits = 3
    var strongHits = 99
    var fusion = false
}

/// 비교할 규칙 목록. 첫 줄이 기준.
let policies = [
    Policy(name: "기존 (3회)"),
    Policy(name: "확실하면 2회", strongHits: 2),
    Policy(name: "확실하면 1회", strongHits: 1),
    Policy(name: "2회 + 프레임 합치기", strongHits: 2, fusion: true),
    Policy(name: "1회 + 프레임 합치기", strongHits: 1, fusion: true),
]

/// 기기에서 프레임 한 장 처리 시간 (OCR ~0.2초 + 최소 간격 0.15초), 재시도 단계마다 OCR 한 번 더.
let frameSeconds = 0.33
let retrySeconds = 0.25

/// 녹화본을 규칙대로 다시 돌린 결과: 확정 시각(초)과 확정된 게임.
struct Replay {
    var confirmedAt: Double?
    var game: Int?
}

/// 녹화본을 앱과 같은 순서(재시도 제한 → 매칭 → 프레임 합치기 → 안정화)로 다시 돌려 처음 확정되는 시점을 찾는다.
func replay(_ recording: Recording, _ policy: Policy, matcher: TitleMatcher) -> Replay {
    var stabilizer = DetectionStabilizer()
    stabilizer.requiredHits = policy.requiredHits
    stabilizer.strongHits = policy.strongHits
    var fusion = FrameFusion()
    var retryGate = RetryGate()
    var t = 0.0
    let base = Date(timeIntervalSinceReferenceDate: 0)
    for frame in recording.frames {
        let allowRetry = retryGate.shouldAllowRetry(at: base.addingTimeInterval(t))
        var lines = frame.primary
        var result = matcher.match(lines)
        t += frameSeconds
        if result.verdict != .accepted, allowRetry, frame.retryStages > 0 {
            retryGate.recordRetry(executedRetries: frame.retryStages, at: base.addingTimeInterval(t))
            t += retrySeconds * Double(frame.retryStages)
            lines = frame.retried
            result = matcher.match(lines)
        }
        let now = base.addingTimeInterval(t)
        if policy.fusion {
            result = fusion.resolve(result, lines: lines, using: matcher, at: now)
        }
        if let top = stabilizer.update(with: result, at: now).first {
            retryGate.markResolved()
            return Replay(confirmedAt: t, game: top.game.no)
        }
    }
    return Replay()
}

/// 값들의 `p` 분위수를 "0.00s" 형식으로.
func percentile(_ values: [Double], _ p: Double) -> String {
    guard !values.isEmpty else { return "-" }
    let sorted = values.sorted()
    return String(format: "%.2fs", sorted[min(sorted.count - 1, Int(Double(sorted.count - 1) * p))])
}

let ocrMean = recordings.map(\.ocrSeconds).reduce(0, +) / Double(max(recordings.count, 1))
print(String(format: "\n간판 %d장 × %d상황 × 프레임 %d장 (Mac OCR 평균 %.0f ms/프레임)\n", files.count, scenarios.count, frameCount, ocrMean * 1000))
print("상황\t규칙\t확정(정답)\t확정(오답)\t미확정\t모르는 간판 오인식\t확정 시간 중앙값\t90%")
for scenario in scenarios {
    let group = recordings.filter { $0.scenario == scenario }
    for policy in policies {
        var correct = 0, wrong = 0, unknown = 0
        var times: [Double] = []
        for recording in group {
            let r = replay(recording, policy, matcher: pipeline.matcher)
            if let game = r.game {
                if game == recording.expected { correct += 1; times.append(r.confirmedAt!) } else { wrong += 1 }
            }
            if let loo = leaveOneOut[recording.expected], replay(recording, policy, matcher: loo).game != nil { unknown += 1 }
        }
        let n = group.count
        print("\(scenario.rawValue)\t\(policy.name)\t\(ToolSupport.pct(correct, n))\t\(ToolSupport.pct(wrong, n))\t\(ToolSupport.pct(n - correct - wrong, n))\t\(ToolSupport.pct(unknown, n))\t\(percentile(times, 0.5))\t\(percentile(times, 0.9))")
    }
}
