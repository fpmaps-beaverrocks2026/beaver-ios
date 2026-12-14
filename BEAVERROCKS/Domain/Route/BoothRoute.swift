import Foundation

/// 통로 그래프를 쓸 수 없을 때 근처 추천에 쓰는 부스 번호 순서.
nonisolated enum BoothRoute {
    /// 도는 방향.
    enum Direction: Equatable, Sendable {
        /// 부스 번호가 커지는 쪽.
        case clockwise
        /// 부스 번호가 작아지는 쪽.
        case counterclockwise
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
