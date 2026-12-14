import Testing
@testable import BEAVERROCKS

@Suite("번호순 근처 부스 추천")
struct BoothRouteTests {
    let booths = Array(1...10)

    @Test func 다음_부스는_방향대로_한_바퀴_돌며_간_부스를_건너뛴다() {
        #expect(BoothRoute.nextBooths(from: 9, direction: .clockwise, boothNumbers: booths, limit: 3) == [10, 1, 2])
        #expect(BoothRoute.nextBooths(from: 2, direction: .counterclockwise, boothNumbers: booths,
                                      excluding: [10], limit: 3) == [1, 9, 8])
        #expect(BoothRoute.nextBooths(from: 99, direction: .clockwise, boothNumbers: booths).isEmpty)
    }
}
