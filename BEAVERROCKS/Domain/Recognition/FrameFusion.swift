import Foundation

/// 최근 몇 프레임에서 읽은 줄을 모은다. 한 프레임에서는 제목 일부만, 다음 프레임에서는 팀 이름만
/// 읽히는 경우(흔들림, 앞사람이 가림)에 합쳐서 다시 매칭하면 확정할 수 있다.
nonisolated struct FrameFusion {
    /// 이 시간 안의 프레임만 합친다 (다른 간판으로 옮겨 가면 금방 잊는다).
    var window: TimeInterval = 0.8
    /// 합칠 최대 프레임 수.
    var maxFrames = 3

    /// 최근 프레임들의 시각과 읽은 줄 (오래된 것부터).
    private var frames: [(date: Date, lines: [OCRLine])] = []

    /// 모은 프레임을 비운다 (다시 스캔할 때).
    mutating func reset() {
        frames = []
    }

    /// 이번 프레임을 기록하고, 최근 프레임과 합친 줄을 돌려준다 (같은 글자 줄은 한 번만).
    mutating func add(_ lines: [OCRLine], at now: Date = .now) -> [OCRLine] {
        frames.removeAll { now.timeIntervalSince($0.date) > window }
        frames.append((now, lines))
        if frames.count > maxFrames { frames.removeFirst(frames.count - maxFrames) }
        var seen = Set<[UInt32]>()
        var fused: [OCRLine] = []
        for frame in frames.reversed() {
            for line in frame.lines where seen.insert(TextNormalizer.scalars(line.text)).inserted {
                fused.append(line)
            }
        }
        return fused
    }

    /// 합칠 이전 프레임이 있는지.
    var hasHistory: Bool { frames.count > 1 }

    /// 이번 프레임을 기록하고, 아직 확정되지 않았으면 최근 프레임과 합쳐 다시 맞춘다.
    mutating func resolve(_ result: MatchResult, lines: [OCRLine], using matcher: TitleMatcher, at now: Date = .now) -> MatchResult {
        let fused = add(lines, at: now)
        guard result.verdict != .accepted, hasHistory else { return result }
        let fusedResult = matcher.match(fused)
        return fusedResult.verdict == .accepted ? fusedResult : result
    }
}
