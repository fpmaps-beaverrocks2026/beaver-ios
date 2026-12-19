import CoreGraphics
import Foundation

/// 카메라 프레임마다 달라지는 매칭 결과를 모아, 여러 프레임에서 반복해서 나온 게임만 확정한다.
/// 한 프레임의 우연한 오인식 때문에 모달이 뜨거나 칩이 깜빡이는 것을 막는다.
///
/// 확실한 일치(제목이 거의 그대로 읽히고, 길거나 팀 이름 등으로 뒷받침됨)는 더 적은 프레임으로 확정해
/// 모달이 빨리 뜨게 한다.
nonisolated struct DetectionStabilizer {
    /// 여러 프레임에서 확인된 게임: 평균 점수와 부드럽게 따라간 제목 위치.
    struct Stable: Sendable, Identifiable {
        let game: CatalogGame
        let score: Double
        let box: CGRect?
        var id: Int { game.no }
    }

    /// 한 프레임에서 확정된 기록.
    private struct Hit {
        let date: Date
        let score: Double
        let strong: Bool
    }

    /// 게임 하나의 최근 기록.
    private struct Track {
        var game: CatalogGame
        var hits: [Hit]
        var box: CGRect?
        var lastSeen: Date
    }

    /// 이 시간 안에 `requiredHits`번 이상 확정되어야 안정 상태가 된다.
    var window: TimeInterval = 1.6
    /// 보통 일치는 이 횟수만큼 나와야 확정한다.
    var requiredHits = 3
    /// 확실한 일치는 이 횟수만 나와도 확정한다.
    var strongHits = 2
    /// 확실한 일치의 기준.
    var strongScore = 0.9
    /// 제목이 이 글자 수 이상 맞으면 팀 이름 같은 뒷받침 없이도 확실한 일치로 본다.
    var strongEvidenceLength = 8
    /// 이 시간 동안 안 보이면 사라진 것으로 본다.
    var lostAfter: TimeInterval = 1.0

    /// 게임 번호 → 추적 기록.
    private var tracks: [Int: Track] = [:]

    /// 추적 기록을 모두 지운다 (다시 스캔할 때).
    mutating func reset() {
        tracks = [:]
    }

    /// 확실한 일치인지: 점수가 높고, 팀 이름 등으로 뒷받침되거나 제목이 충분히 길게 맞았다.
    func isStrong(_ match: GameMatch) -> Bool {
        match.score >= strongScore && (match.corroborated || match.titleEvidenceLength >= strongEvidenceLength)
    }

    /// 이번 프레임 결과를 기록하고, 지금 안정 상태인 게임을 점수 높은 순으로 돌려준다.
    mutating func update(with result: MatchResult, at now: Date = .now) -> [Stable] {
        for match in result.accepted {
            var track = tracks[match.id] ?? Track(game: match.game, hits: [], box: nil, lastSeen: now)
            track.hits.append(Hit(date: now, score: match.score, strong: isStrong(match)))
            // 칩이 떨리지 않도록 위치를 부드럽게 따라간다.
            if let new = match.box {
                track.box = track.box.map { Self.blend($0, new, 0.35) } ?? new
            }
            track.lastSeen = now
            tracks[match.id] = track
        }

        for (id, var track) in tracks {
            track.hits.removeAll { now.timeIntervalSince($0.date) > window }
            if now.timeIntervalSince(track.lastSeen) > lostAfter + window {
                tracks[id] = nil
            } else {
                tracks[id] = track
            }
        }

        return tracks.values
            .filter { track in
                guard now.timeIntervalSince(track.lastSeen) <= lostAfter else { return false }
                return track.hits.count >= requiredHits || track.hits.filter(\.strong).count >= strongHits
            }
            .map { Stable(game: $0.game, score: $0.hits.map(\.score).reduce(0, +) / Double(max($0.hits.count, 1)), box: $0.box) }
            .sorted { $0.score > $1.score }
    }

    /// 두 사각형 사이를 `t`(0~1) 비율로 섞는다.
    private static func blend(_ a: CGRect, _ b: CGRect, _ t: CGFloat) -> CGRect {
        CGRect(x: a.minX + (b.minX - a.minX) * t,
               y: a.minY + (b.minY - a.minY) * t,
               width: a.width + (b.width - a.width) * t,
               height: a.height + (b.height - a.height) * t)
    }
}
