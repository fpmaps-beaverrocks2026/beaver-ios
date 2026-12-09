import Foundation

/// 부스 사이 길안내 계산.
///
/// 부스 배치표(지도 위 부스 자리)를 받기 전이라, 부스 번호가 전시장을 한 바퀴 도는 순서로 붙어 있다고 보고
/// 번호 순서로 경로를 계산한다. 번호가 커지는 쪽을 시계 방향으로 본다 (12월 3일 회의: 다음 부스 추천은 시계 · 반시계).
/// 배치표가 나오면 이 타입만 실제 좌표 기반으로 바꾸면 된다.
nonisolated enum BoothRoute {
    /// 도는 방향.
    enum Direction: CaseIterable, Hashable, Sendable {
        /// 부스 번호가 커지는 쪽.
        case clockwise
        /// 부스 번호가 작아지는 쪽.
        case counterclockwise

        var title: String {
            switch self {
            case .clockwise: "시계 방향"
            case .counterclockwise: "반시계 방향"
            }
        }
    }

    /// 두 부스 사이 경로.
    struct Path: Equatable, Sendable {
        /// 가는 방향.
        let direction: Direction
        /// 출발과 도착 사이에 지나가는 부스 번호 (출발 · 도착 제외, 가는 순서).
        let passing: [Int]
    }

    /// 출발에서 도착까지 더 짧은 쪽으로 도는 경로. 같으면 시계 방향.
    static func path(from start: Int, to destination: Int, boothNumbers: [Int]) -> Path {
        let ring = boothNumbers.sorted()
        guard let from = ring.firstIndex(of: start), let to = ring.firstIndex(of: destination), from != to else {
            return Path(direction: .clockwise, passing: [])
        }
        let count = ring.count
        let forward = (to - from + count) % count
        let backward = count - forward
        if forward <= backward {
            return Path(direction: .clockwise, passing: (1..<forward).map { ring[(from + $0) % count] })
        }
        return Path(direction: .counterclockwise,
                    passing: (1..<backward).map { ring[(from - $0 + count) % count] })
    }

    /// 출발 부스에서 한 방향으로 돌며 만나는 다음 부스들. 이미 간 부스는 건너뛴다.
    static func nextBooths(from start: Int, direction: Direction, boothNumbers: [Int],
                           excluding visited: Set<Int> = [], limit: Int = 10) -> [Int] {
        let ring = boothNumbers.sorted()
        guard let from = ring.firstIndex(of: start) else { return [] }
        let count = ring.count
        let step = direction == .clockwise ? 1 : -1
        return (1..<count)
            .map { ring[((from + step * $0) % count + count) % count] }
            .filter { !visited.contains($0) }
            .prefix(limit)
            .map { $0 }
    }
}

extension [CatalogGame] {
    /// 부스 번호로 게임 찾기.
    func booth(_ number: Int) -> CatalogGame? { first { $0.no == number } }
}
