// 매처 속도 측정: 평가 리포트(TSV)의 실제 OCR 줄로 match()를 반복 호출한다.
// 사용법: bench <catalog.json> <report.tsv>  (반복 횟수: REPEAT=20)
import CoreGraphics
import Foundation

let args = CommandLine.arguments
guard args.count == 3 else {
    print("usage: bench <catalog.json> <report.tsv>")
    exit(2)
}
let catalog = try Catalog.load(from: URL(filePath: args[1]))
let tsv = try String(contentsOfFile: args[2], encoding: .utf8)
let frames: [[OCRLine]] = tsv.split(separator: "\n").dropFirst().compactMap { row in
    let cols = row.split(separator: "\t", omittingEmptySubsequences: false)
    guard let ocr = cols.last, !ocr.isEmpty else { return nil }
    return ocr.components(separatedBy: " | ").enumerated().map { i, text in
        OCRLine(candidates: [OCRCandidate(text: text, confidence: 1), OCRCandidate(text: text + "1", confidence: 0.5)],
                box: CGRect(x: 0, y: Double(i) * 0.05, width: 0.5, height: 0.04))
    }
}.prefix(600).map { $0 }

let start0 = Date()
let matcher = TitleMatcher(catalog: catalog)
print(String(format: "매처 생성: %.1f ms", Date().timeIntervalSince(start0) * 1000))

let repeats = max(1, ProcessInfo.processInfo.environment["REPEAT"].flatMap(Int.init) ?? 1)
var accepted = 0
let start = Date()
for _ in 0..<repeats {
    for frame in frames { accepted += matcher.match(frame).accepted.count }
}
let total = Date().timeIntervalSince(start)
let lines = frames.map(\.count).reduce(0, +)
let totalFrames = Double(max(frames.count * repeats, 1))
print(String(format: "프레임 %d개 × %d회 (평균 %.1f줄): 프레임당 %.2f ms, 확정 %d", frames.count, repeats,
             Double(lines) / Double(max(frames.count, 1)), total / totalFrames * 1000, accepted))

// 구성 요소별 시간
let texts = frames.flatMap { $0.flatMap { $0.candidates.map(\.text) } }
var t = Date()
var sink = 0
for text in texts { sink &+= TextNormalizer.scalars(text).count }
let frameDivisor = Double(max(frames.count, 1))
print(String(format: "정규화: 프레임당 %.2f ms", Date().timeIntervalSince(t) / frameDivisor * 1000))
let normalized = texts.map(TextNormalizer.scalars)
t = Date()
for s in normalized { sink &+= TextNormalizer.bigrams(s).count }
print(String(format: "두 글자 묶음: 프레임당 %.2f ms", Date().timeIntervalSince(t) / frameDivisor * 1000))
let key = TextNormalizer.scalars("누구?누구!: 숨은그림 찾기 배틀 로얄")
t = Date()
for s in normalized { sink &+= TitleMatcher.infixDistance(s, in: key) }
print(String(format: "편집 거리 1회: %.3f ms", Date().timeIntervalSince(t) / Double(max(normalized.count, 1)) * 1000))
print(sink > 0 ? "" : " ")
