import IndoorMapComponents
import Testing
import UIKit
@testable import BEAVERROCKS

@Suite("SETEC 편의시설 핀")
struct MapFacilityPinTests {
    @Test func 세텍_도면에서_편의시설을_분류한다() async throws {
        let map = try await IndoorMap.loadSetec()
        let facilities = MapFacility.from(map)

        #expect(facilities.filter { $0.category == .infoDesk }.count == 1)
        #expect(facilities.filter { $0.category == .rewardZone }.count == 1)
    }

    @Test func 세텍_화장실_열두_실을_네_위치에_구역_순으로_표시한다() async throws {
        let map = try await IndoorMap.loadSetec()
        let floor = try #require(map.floors.first)
        let units = map.features.filter { $0.kind == .unit && $0.category?.hasPrefix("restroom.") == true }
        let toilets = MapFacility.from(map).filter { $0.category == .toilet }
        #expect(units.count == 12)
        #expect(toilets.count == 12)
        #expect(Set(toilets.map(\.id)) == Set(units.map(\.sourceID)))
        #expect(units.allSatisfy { $0.floorID == floor.id })

        let standard = ["restroom.male", "restroom.female"]
        let accessible = ["restroom.male.wheelchair", "restroom.female.wheelchair"]
        let locations = [
            ("1층 · 1전시관 안", standard),
            ("1층 · 1전시관 옆 로비", standard + accessible),
            ("1층 · 2전시관 안", standard),
            ("1층 · 3전시관 옆 로비", standard + accessible)
        ]
        let unitsByID = Dictionary(uniqueKeysWithValues: units.map { ($0.sourceID, $0) })
        #expect(toilets.compactMap(\.location) == locations.flatMap { name, categories in
            categories.map { _ in name }
        })
        for (location, categories) in locations {
            let rows = toilets.filter { $0.location == location }
            #expect(rows.compactMap { unitsByID[$0.id]?.category } == categories)
        }
    }

    @Test func 필터에_맞는_편의시설_종류와_공간을_묶는다() async throws {
        let map = try await IndoorMap.loadSetec()
        let facilities = MapFacility.from(map)
        let groups = MapFacility.pinGroups(facilities, filter: .all)

        #expect(groups.map(\.category) == [.toilet, .infoDesk, .rewardZone])
        #expect(groups.map { $0.unitIDs.count } == [12, 1, 1])
        for group in groups {
            #expect(MapFacility.pinGroups(facilities, filter: group.category) == [group])
            #expect(group.unitIDs == facilities.filter { $0.category == group.category }.map(\.id))
        }
        #expect(MapFacility.pinGroups([], filter: .all).isEmpty)
    }

    @Test func 화장실은_위치마다_핀_하나를_놓는다() async throws {
        let map = try await IndoorMap.loadSetec()
        let facilities = MapFacility.from(map)
        let groups = MapFacility.pinGroups(facilities, filter: .all)
        let floor = try #require(map.floors.first)

        for group in groups {
            let pin = IndoorMapPlacePin(id: group.category.title, unitIDs: group.unitIDs, title: group.category.title)
            let anchors = pin.anchors(in: map, floorID: floor.id)
            #expect(anchors == pin.anchors(in: map))
            #expect(pin.anchors(in: map, floorID: UUID()).isEmpty)
            if group.category == .toilet {
                let locations = Dictionary(grouping: facilities.filter { $0.category == .toilet }, by: \.location)
                #expect(locations.count == 4)
                var expected: [IndoorMapCoordinate] = []
                for rooms in locations.values {
                    let cluster = IndoorMapPlacePin(id: pin.id, unitIDs: rooms.map(\.id), title: pin.title)
                    let clusterAnchors = cluster.anchors(in: map, floorID: floor.id)
                    #expect(clusterAnchors.count == 1)
                    expected += clusterAnchors
                }
                #expect(anchors.count == 4)
                #expect(Set(anchors) == Set(expected))
            } else {
                #expect(anchors.count == 1)
            }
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
