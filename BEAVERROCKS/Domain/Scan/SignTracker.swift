import CoreGraphics
import Foundation

/// 화면에 보이는 간판 하나: 게임과 제목 위치(정규화 좌표, 원점 왼쪽 위).
nonisolated struct TrackedSign: Equatable, Sendable, Identifiable {
    let game: CatalogGame
    let box: CGRect
    var id: Int { game.no }
}

/// 카메라 프레임마다 나온 분석 결과를 모아, 지금 화면에 안정적으로 보이는 간판과 후보를 정한다.
///
/// - 이번 프레임만으로 확정하지 못하면 최근 프레임에서 읽은 줄과 합쳐 다시 맞춰 본다(`FrameFusion`).
/// - 여러 프레임에 걸쳐 같은 게임이 잡혀야 「추적 중」으로 올린다(`DetectionStabilizer`).
/// - 「애매함」이 3번 연속이면 후보를 내고, 후보는 최소 3초 유지한다.
///
/// 스캔 단계(`ScanFeature.Phase`)는 모르며, 결과(`Update`)를 보고 단계를 바꾸는 일은 Reducer가 한다.
/// 매 프레임 돌기 때문에 카메라 Client 안에서 실행하고, 결과만 Reducer로 보낸다.
nonisolated struct SignTracker {
    /// 프레임 하나를 반영한 결과.
    struct Update: Equatable, Sendable {
        /// 이번 프레임에서 읽은 줄 (디버그 표시용).
        var lines: [String] = []
        /// 이번 프레임에서 확정된 게임의 간판 일치도 (게임 번호 → 0~100).
        var matchPercents: [Int: Int] = [:]
        /// 지금 화면에 보이는 간판. 비어 있으면 추적 중인 간판이 없다.
        var signs: [TrackedSign] = []
        /// 「애매함」이 이어져 보여줄 후보 (최대 3개). nil이면 후보를 새로 내지 않는다.
        var candidates: [CatalogGame]?
        /// 후보를 띄운 지 3초가 지나 스캔으로 돌아가도 되는지.
        var candidatesExpired = false
    }

    /// 여러 프레임 글자를 합칠 때 다시 맞춰 보는 매처.
    private let matcher: TitleMatcher
    /// 이 점수 이상인 게임만 후보로 보여준다.
    private let candidateScore: Double
    /// 여러 프레임에 걸쳐 같은 게임이 잡혀야 「추적 중」으로 올린다.
    private var stabilizer = DetectionStabilizer()
    /// 최근 몇 프레임의 OCR 줄을 합쳐 다시 맞춰 본다.
    private var fusion = FrameFusion()
    /// 「애매함」 판정이 연속으로 나온 프레임 수.
    private var ambiguousFrames = 0
    /// 후보를 띄운 시각. 최소 3초는 유지해 고를 시간을 준다.
    private var candidatesShownAt: Date?
    /// 마지막으로 내보낸 간판의 게임 번호.
    private var shown: Set<Int> = []

    init(matcher: TitleMatcher, candidateScore: Double) {
        self.matcher = matcher
        self.candidateScore = candidateScore
    }

    /// 다시 스캔할 때 모든 기록을 지운다.
    mutating func reset() {
        stabilizer.reset()
        fusion.reset()
        ambiguousFrames = 0
        candidatesShownAt = nil
        shown = []
    }

    /// 카메라 프레임 하나의 분석 결과를 반영한다: 글자 합치기 → 안정화 → 추적 간판 또는 후보.
    mutating func apply(_ analysis: RecognitionPipeline.Analysis, at now: Date) -> Update {
        var update = Update(lines: analysis.lines.map(\.text))
        let result = fusion.resolve(analysis.result, lines: analysis.lines, using: matcher, at: now)
        for match in result.accepted {
            update.matchPercents[match.id] = match.percent
        }
        let stable = stabilizer.update(with: result, at: now)

        if !stable.isEmpty {
            let current = Self.currentlyVisible(
                stable,
                seenThisFrame: Set(analysis.result.accepted.map(\.game.no)),
                fusedThisFrame: Set(result.accepted.map(\.game.no)),
                shown: shown
            )
            let signs = Self.visibleSigns(current.map { ($0.game, $0.score, $0.box) })
            if !signs.isEmpty {
                ambiguousFrames = 0
                candidatesShownAt = nil
                update.signs = signs
                shown = Set(signs.map(\.game.no))
                return update
            }
        }

        shown = []
        let isBoxlessAccept = !analysis.lines.isEmpty
            && !result.accepted.isEmpty
            && result.accepted.allSatisfy { $0.box == nil }
        if result.verdict == .ambiguous || isBoxlessAccept {
            ambiguousFrames += 1
            if ambiguousFrames >= 3 {
                candidatesShownAt = now
                update.candidates = result.ranked
                    .filter { $0.score >= candidateScore }
                    .prefix(3)
                    .map(\.game)
            }
            return update
        }

        ambiguousFrames = 0
        if let shownAt = candidatesShownAt, now.timeIntervalSince(shownAt) > 3 {
            candidatesShownAt = nil
            update.candidatesExpired = true
        }
        return update
    }

    /// 안정화된 간판 가운데 지금 화면에 있는 것만 고른다.
    ///
    /// `DetectionStabilizer`는 깜빡임을 막으려고 사라진 간판을 `lostAfter`(1초) 동안 더 돌려준다.
    /// 그대로 세면 여러 간판을 비추다 하나로 옮겼을 때 1초 넘게 「여러 개」로 센다.
    /// - 이번 프레임에서 확정된 게임이 있으면 그 게임만 남긴다 (사라진 간판은 바로 뺀다).
    /// - 이번 프레임에서 아무것도 못 읽었으면(흔들림 등) 지금 표시 중인 간판만 잠깐 유지한다.
    ///   최근 프레임 글자를 합쳐(`FrameFusion`) 지나간 간판이 다시 확정돼도 되살리지 않는다.
    /// - 표시 중인 간판도 없으면, 합친 글자로 확정된 게임을 쓴다.
    static func currentlyVisible(
        _ stable: [DetectionStabilizer.Stable],
        seenThisFrame: Set<Int>,
        fusedThisFrame: Set<Int>,
        shown: Set<Int>
    ) -> [DetectionStabilizer.Stable] {
        let keep = !seenThisFrame.isEmpty ? seenThisFrame : (!shown.isEmpty ? shown : fusedThisFrame)
        return stable.filter { keep.contains($0.game.no) }
    }

    /// 확정된 게임 가운데 화면에 실제로 간판 제목이 보이는 것만 고른다.
    ///
    /// - 제목 위치(`box`)가 없는 일치(팀 이름·부스 번호·한 줄 소개만 맞은 경우)는 간판으로 세지 않는다.
    ///   옆 간판의 글자 일부만 읽혀도 확정될 수 있고, 화면에 박스로 그릴 수도 없기 때문이다.
    /// - 제목 박스가 크게 겹치면 같은 간판 글자를 프레임마다 다른 게임으로 읽은 것이므로 점수가 높은 하나만 남긴다.
    static func visibleSigns(_ items: [(game: CatalogGame, score: Double, box: CGRect?)]) -> [TrackedSign] {
        var kept: [TrackedSign] = []
        for item in items.sorted(by: { $0.score > $1.score }) {
            guard let box = item.box, !box.isEmpty else { continue }
            let overlapsKept = kept.contains { other in
                let overlap = box.intersection(other.box)
                guard !overlap.isNull else { return false }
                let smaller = min(box.width * box.height, other.box.width * other.box.height)
                return smaller > 0 && overlap.width * overlap.height >= smaller * 0.5
            }
            if !overlapsKept { kept.append(TrackedSign(game: item.game, box: box)) }
        }
        return kept
    }
}
