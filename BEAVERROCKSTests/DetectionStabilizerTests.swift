import CoreGraphics
import Foundation
import Testing
@testable import BEAVERROCKS

/// OCR이 읽었다고 가정한 줄들. 실제 평가에서 나온 오인식 사례를 그대로 옮겼다.
private func lines(_ texts: String...) -> [OCRLine] {
    texts.enumerated().map { index, text in
        OCRLine(candidates: [OCRCandidate(text: text, confidence: 1)],
                box: CGRect(x: 0.1, y: Double(index) * 0.1, width: 0.6, height: 0.08))
    }
}

/// `DetectionStabilizer`: 몇 프레임 만에 확정하고, 사라진 간판을 언제 빼는지.
@MainActor
@Suite("프레임 안정화")
struct DetectionStabilizerTests {
    let matcher = TitleMatcher(catalog: .bundled)

    @Test func 확실한_일치는_두_번이면_확정한다() {
        var stabilizer = DetectionStabilizer()
        let result = matcher.match(lines("모듈 버서크", "스튜디오 브라키오"))
        #expect(result.accepted.first.map(stabilizer.isStrong) == true)
        let start = Date()
        #expect(stabilizer.update(with: result, at: start).isEmpty)
        #expect(stabilizer.update(with: result, at: start.addingTimeInterval(0.3)).map(\.game.no) == [25])
    }

    @Test func 덜_확실한_일치는_세_번_나와야_확정한다() {
        var stabilizer = DetectionStabilizer()
        // 두 글자가 틀린 제목: 확정은 되지만 확실한 일치는 아니다.
        let result = matcher.match(lines("모둘 버서그"))
        try? #require(result.verdict == .accepted)
        #expect(result.accepted.first.map(stabilizer.isStrong) == false)
        let start = Date()
        #expect(stabilizer.update(with: result, at: start).isEmpty)
        #expect(stabilizer.update(with: result, at: start.addingTimeInterval(0.25)).isEmpty)
        #expect(stabilizer.update(with: result, at: start.addingTimeInterval(0.5)).map(\.game.no) == [25])
    }

    @Test func 프레임을_합쳐_제목과_팀_이름을_함께_본다() {
        var fusion = FrameFusion()
        let start = Date()
        _ = fusion.add(lines("모듈 버서크"), at: start)
        let fused = fusion.add(lines("모듈 버서크", "다른 줄"), at: start.addingTimeInterval(0.3))
        #expect(fused.map(\.text) == ["모듈 버서크", "다른 줄"])
        // 오래된 프레임은 버린다.
        #expect(fusion.add(lines("새 간판"), at: start.addingTimeInterval(2)).map(\.text) == ["새 간판"])
    }

    @Test func 한동안_안_보이면_사라진다() {
        var stabilizer = DetectionStabilizer()
        let result = matcher.match(lines("모듈 버서크"))
        let start = Date()
        for i in 0..<3 { _ = stabilizer.update(with: result, at: start.addingTimeInterval(Double(i) * 0.2)) }
        #expect(stabilizer.update(with: .empty, at: start.addingTimeInterval(2)).isEmpty)
    }
}
