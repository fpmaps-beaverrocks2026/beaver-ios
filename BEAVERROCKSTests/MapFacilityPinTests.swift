import IndoorMapComponents
import Testing
import UIKit
@testable import BEAVERROCKS

@Suite("SETEC 편의시설 핀")
struct MapFacilityPinTests {
    @Test func 세텍_도면에서_편의시설을_분류한다() async throws {
        let map = try await IndoorMap.loadSetec()
        let facilities = MapFacility.from(map)

        #expect(facilities.filter { $0.category == .toilet }.count == 4)
        #expect(facilities.filter { $0.category == .infoDesk }.count == 1)
        #expect(facilities.filter { $0.category == .rewardZone }.count == 1)
    }

    @Test func 필터에_맞는_편의시설_종류와_공간을_묶는다() async throws {
        let map = try await IndoorMap.loadSetec()
        let facilities = MapFacility.from(map)
        let groups = MapFacility.pinGroups(facilities, filter: .all)

        #expect(groups.map(\.category) == [.toilet, .infoDesk, .rewardZone])
        #expect(groups.map { $0.unitIDs.count } == [4, 1, 1])
        for group in groups {
            #expect(MapFacility.pinGroups(facilities, filter: group.category) == [group])
            #expect(group.unitIDs == facilities.filter { $0.category == group.category }.map(\.id))
        }
        #expect(MapFacility.pinGroups([], filter: .all).isEmpty)
    }

    @Test func 가까운_화장실_네_곳과_나머지_편의시설은_종류마다_핀_하나를_놓는다() async throws {
        let map = try await IndoorMap.loadSetec()
        let groups = MapFacility.pinGroups(MapFacility.from(map), filter: .all)
        let floor = try #require(map.floors.first)

        for group in groups {
            let pin = IndoorMapPlacePin(id: group.category.title, unitIDs: group.unitIDs, title: group.category.title)
            let anchors = pin.anchors(in: map, floorID: floor.id)
            #expect(anchors.count == 1)
            #expect(anchors == pin.anchors(in: map))
            #expect(pin.anchors(in: map, floorID: UUID()).isEmpty)
        }
    }

    @Test func 멀리_떨어진_두_공간은_순서와_관계없이_핀_두_개를_놓는다() async throws {
        let map = try await IndoorMap.loadSetec()
        let facilities = MapFacility.from(map)
        let ids = facilities.filter { $0.category == .infoDesk || $0.category == .rewardZone }.map(\.id)
        let pin = IndoorMapPlacePin(id: "split", unitIDs: ids, title: "편의시설")
        let reversed = IndoorMapPlacePin(id: pin.id, unitIDs: Array(ids.reversed()), title: pin.title)

        let anchors = pin.anchors(in: map)
        #expect(anchors.count == 2)
        #expect(anchors == reversed.anchors(in: map))
    }

    @Test func 도면에_없는_공간은_핀을_놓지_않는다() async throws {
        let map = try await IndoorMap.loadSetec()
        let pin = IndoorMapPlacePin(id: "missing", unitIDs: [UUID()], title: "편의시설")

        #expect(pin.anchors(in: map).isEmpty)
    }

    @MainActor
    @Test func 아이콘만_다른_핀은_같다() throws {
        let toiletName = try #require(MapFacility.Category.toilet.mapIconName)
        let deskName = try #require(MapFacility.Category.infoDesk.mapIconName)
        let toiletIcon = try #require(UIImage(named: toiletName))
        let deskIcon = try #require(UIImage(named: deskName))
        let unitIDs = [UUID()]
        let pin = IndoorMapPlacePin(id: "toilet", unitIDs: unitIDs, title: "화장실", icon: toiletIcon)
        let samePin = IndoorMapPlacePin(id: pin.id, unitIDs: unitIDs, title: pin.title, icon: deskIcon)

        #expect(pin == samePin)
    }
}
