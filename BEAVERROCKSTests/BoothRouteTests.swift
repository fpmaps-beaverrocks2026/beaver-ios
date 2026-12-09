import Foundation
import Testing
@testable import BEAVERROCKS

/// `BoothRoute`: 부스 번호 순서로 도는 경로와 다음 부스 추천.
@Suite("길안내 경로")
struct BoothRouteTests {
    let booths = Array(1...10)

    @Test func 더_짧은_쪽으로_돌고_지나가는_부스를_가는_순서로_준다() {
        #expect(BoothRoute.path(from: 2, to: 5, boothNumbers: booths)
            == .init(direction: .clockwise, passing: [3, 4]))
        #expect(BoothRoute.path(from: 2, to: 9, boothNumbers: booths)
            == .init(direction: .counterclockwise, passing: [1, 10]))
        #expect(BoothRoute.path(from: 4, to: 5, boothNumbers: booths).passing.isEmpty)
    }

    @Test func 같은_거리면_시계_방향이고_같은_부스나_없는_부스는_빈_경로다() {
        #expect(BoothRoute.path(from: 1, to: 6, boothNumbers: booths).direction == .clockwise)
        #expect(BoothRoute.path(from: 3, to: 3, boothNumbers: booths).passing.isEmpty)
        #expect(BoothRoute.path(from: 3, to: 99, boothNumbers: booths).passing.isEmpty)
    }

    @Test func 다음_부스는_방향대로_한_바퀴_돌며_간_부스를_건너뛴다() {
        #expect(BoothRoute.nextBooths(from: 9, direction: .clockwise, boothNumbers: booths, limit: 3) == [10, 1, 2])
        #expect(BoothRoute.nextBooths(from: 2, direction: .counterclockwise, boothNumbers: booths,
                                      excluding: [10], limit: 3) == [1, 9, 8])
        #expect(BoothRoute.nextBooths(from: 99, direction: .clockwise, boothNumbers: booths).isEmpty)
    }
}
