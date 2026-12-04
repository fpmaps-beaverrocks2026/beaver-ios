import CoreGraphics
import Foundation
import Testing
@testable import BEAVERROCKS

/// 글자들을 위에서부터 한 줄씩 놓은 OCR 결과.
private func makeOCR(_ texts: String...) -> [OCRLine] {
    texts.enumerated().map { index, text in
        OCRLine(
            candidates: [OCRCandidate(text: text, confidence: 1)],
            box: CGRect(x: 0.1, y: Double(index) * 0.1, width: 0.6, height: 0.08)
        )
    }
}

/// `SignTracker`: 프레임 결과로 화면의 간판 · 후보를 정하는 규칙 (TitleScanner `ScanModel`에서 옮김).
@MainActor
@Suite("간판 추적")
struct SignTrackerTests {
    let matcher = TitleMatcher(catalog: .bundled)
    let base = Date(timeIntervalSinceReferenceDate: 0)

    private func makeTracker() -> SignTracker {
        SignTracker(matcher: matcher, candidateScore: Catalog.bundled.matching.candidateScore)
    }

    private func analysis(_ lines: [OCRLine], _ result: MatchResult) -> RecognitionPipeline.Analysis {
        RecognitionPipeline.Analysis(lines: lines, result: result, stage: .primary)
    }

    @Test func 강한_일치가_연속되면_간판을_추적하고_사라지면_놓는다() {
        var tracker = makeTracker()
        let lines = makeOCR("모듈 버서크", "스튜디오 브라키오")
        let result = matcher.match(lines)

        _ = tracker.apply(analysis(lines, result), at: base.addingTimeInterval(10))
        let tracked = tracker.apply(analysis(lines, result), at: base.addingTimeInterval(10.3))
        #expect(tracked.signs.map(\.game.no) == [25])
        #expect(tracked.matchPercents[25] == 100)
        #expect(tracked.lines == ["모듈 버서크", "스튜디오 브라키오"])

        let lost = tracker.apply(analysis([], .empty), at: base.addingTimeInterval(13))
        #expect(lost.signs.isEmpty)
    }

    @Test func 애매한_결과가_세_번_연속되면_후보를_내고_3초_뒤에_만료를_알린다() {
        var tracker = makeTracker()
        let lines = makeOCR("세츄레이션캐티", "07")
        let ambiguous = matcher.match(lines)
        #expect(ambiguous.verdict == .ambiguous)

        #expect(tracker.apply(analysis(lines, ambiguous), at: base.addingTimeInterval(1.0)).candidates == nil)
        #expect(tracker.apply(analysis(lines, ambiguous), at: base.addingTimeInterval(1.2)).candidates == nil)
        let shown = tracker.apply(analysis(lines, ambiguous), at: base.addingTimeInterval(1.4))
        #expect(shown.candidates?.first?.no == 7)

        // 3초가 지나기 전에는 만료되지 않는다.
        #expect(!tracker.apply(analysis([], .empty), at: base.addingTimeInterval(3.0)).candidatesExpired)
        #expect(tracker.apply(analysis([], .empty), at: base.addingTimeInterval(4.6)).candidatesExpired)
    }

    @Test func 여러_간판을_비추다_하나로_옮기면_바로_하나만_남긴다() {
        var tracker = makeTracker()
        let first = makeOCR("모듈 버서크", "스튜디오 브라키오")
        // 두 번째 간판은 화면 아래쪽에 있다 (제목 박스가 겹치지 않게).
        let second = makeOCR("나, 물림", "스튜디오 나위").map {
            OCRLine(candidates: $0.candidates, box: $0.box.offsetBy(dx: 0, dy: 0.5))
        }
        let firstResult = matcher.match(first)
        let accepted = firstResult.accepted + matcher.match(second).accepted
        let both = MatchResult(ranked: accepted, accepted: accepted, verdict: .accepted)

        _ = tracker.apply(analysis(first + second, both), at: base.addingTimeInterval(1.0))
        let two = tracker.apply(analysis(first + second, both), at: base.addingTimeInterval(1.3))
        #expect(Set(two.signs.map(\.game.no)) == [4, 25])

        // 이전 간판이 1초 안에 보였어도, 이번 프레임에 하나만 있으면 바로 하나다.
        let one = tracker.apply(analysis(first, firstResult), at: base.addingTimeInterval(1.5))
        #expect(one.signs.map(\.game.no) == [25])

        // 한 프레임 놓쳐도 잡고 있던 간판은 유지하고, 지나간 간판은 되살리지 않는다.
        let missed = tracker.apply(analysis([], .empty), at: base.addingTimeInterval(1.7))
        #expect(missed.signs.map(\.game.no) == [25])

        let gone = tracker.apply(analysis([], .empty), at: base.addingTimeInterval(3.0))
        #expect(gone.signs.isEmpty)
    }

    @Test func 다시_스캔하면_추적_기록을_지운다() {
        var tracker = makeTracker()
        let lines = makeOCR("모듈 버서크", "스튜디오 브라키오")
        let result = matcher.match(lines)
        _ = tracker.apply(analysis(lines, result), at: base.addingTimeInterval(10))
        tracker.reset()
        // 기록이 지워져 한 번만 더 보여서는 다시 추적하지 않는다.
        #expect(tracker.apply(analysis(lines, result), at: base.addingTimeInterval(10.3)).signs.isEmpty)
    }

    @Test func 제목_위치가_없는_일치는_간판으로_세지_않는다() {
        let games = Catalog.bundled.games
        let signs = SignTracker.visibleSigns([
            (games[0], 0.95, CGRect(x: 0.1, y: 0.2, width: 0.5, height: 0.1)),
            (games[1], 0.80, nil),
            (games[2], 0.78, nil),
        ])
        #expect(signs.map(\.game.no) == [games[0].no])
    }

    @Test func 제목_박스가_겹치면_점수가_높은_하나만_남긴다() {
        let games = Catalog.bundled.games
        let line = CGRect(x: 0.1, y: 0.2, width: 0.5, height: 0.1)
        let signs = SignTracker.visibleSigns([
            (games[1], 0.82, line.offsetBy(dx: 0.02, dy: 0.01)),
            (games[0], 0.95, line),
            (games[2], 0.90, CGRect(x: 0.1, y: 0.6, width: 0.5, height: 0.1)),
        ])
        #expect(signs.map(\.game.no) == [games[0].no, games[2].no])
    }

    @Test func 제목_박스_없는_확정이_연속되면_후보로_보여준다() {
        var tracker = makeTracker()
        let lines = makeOCR(
            "White Babel Games",
            "98",
            "중국 설화의 만화풍 미스터리 속에서 단서를 바탕으로 불가능해 보이는 살인 사건을 해결하세요."
        )
        let boxless = matcher.match(lines)
        #expect(boxless.verdict == .accepted)
        #expect(boxless.accepted.first?.box == nil)

        #expect(tracker.apply(analysis(lines, boxless), at: base.addingTimeInterval(1.0)).candidates == nil)
        #expect(tracker.apply(analysis(lines, boxless), at: base.addingTimeInterval(1.2)).candidates == nil)
        let fallback = tracker.apply(analysis(lines, boxless), at: base.addingTimeInterval(1.4))
        #expect(fallback.signs.isEmpty)
        #expect(fallback.candidates?.map(\.no) == [98])
    }

    @Test func 후보가_떠_있을_때_박스_없는_안정_상태가_지나가도_3초_뒤_만료된다() {
        var tracker = makeTracker()
        let boxlessLines = makeOCR(
            "White Babel Games",
            "98",
            "중국 설화의 만화풍 미스터리 속에서 단서를 바탕으로 불가능해 보이는 살인 사건을 해결하세요."
        )
        let boxless = matcher.match(boxlessLines)

        _ = tracker.apply(analysis(boxlessLines, boxless), at: base.addingTimeInterval(1.0))
        _ = tracker.apply(analysis(boxlessLines, boxless), at: base.addingTimeInterval(1.2))
        let shown = tracker.apply(analysis(boxlessLines, boxless), at: base.addingTimeInterval(1.4))
        #expect(shown.candidates?.first?.no == 98)

        // 안정화된 트랙(box == nil)이 남아 있는 동안 빈 프레임이 들어와도 만료 시각이 지워지지 않는다.
        #expect(!tracker.apply(analysis([], .empty), at: base.addingTimeInterval(1.8)).candidatesExpired)
        #expect(tracker.apply(analysis([], .empty), at: base.addingTimeInterval(4.6)).candidatesExpired)
    }
}
