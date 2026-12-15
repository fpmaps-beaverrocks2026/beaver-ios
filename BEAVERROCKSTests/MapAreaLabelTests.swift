import Foundation
import Testing
@testable import IndoorMapComponents

struct MapAreaLabelTests {
    @Test func 피그마_장소_이름표를_해당_IMDF_공간에_표시한다() async throws {
        let map = try await IndoorMap.loadSetec()
        let units = Dictionary(uniqueKeysWithValues: map.features.filter { $0.kind == .unit }
            .map { ($0.sourceID, $0.geometry) })
        let areas = SetecMapArea.allCases.compactMap { area in
            units[area.unitID].map { (area, area.selectionGeometry(for: $0, on: map.features)) }
        }
        let labels = IndoorMapAreaLabel.labels(for: areas, units: units, booths: [])
        let expectedIDs = [
            "인포데스크": ["ae98c901-5281-4048-be29-4ef8d4f6120f"],
            "미니게임 라운지": ["6834e529-bc1c-47f1-afa3-bef2f3a6b040"],
            "티켓부스": ["00af89fc-ffba-4c95-9498-0dccefba23f3"],
            "스마일게이트 인디관": ["978452d4-574b-47a5-a3ee-3eebc21213ef"],
            "메인 무대": ["31c47358-645c-4eb2-80c3-7efb373a130d"],
            "FGT 존": ["72f793ed-7772-4aac-8444-b098ff1981ab"],
            "리워드 존": ["a9f5e526-f411-472f-a5fa-5a63da5d1f6e"],
            "남자 화장실": ["1933d273-2e1d-42d6-aade-2d68db340210", "d0fa5423-eebe-4a41-9d21-41ea3fbb4d45",
                       "787b497d-0813-47e2-b731-7b820b8af4b5", "2d101e28-0c74-4650-b989-f8d68d0a2e2a"],
            "여자 화장실": ["24f0913a-1df4-4916-9f48-398910fad2a7", "d0fa5423-eebe-4a41-9d21-41ea3fbb4d45",
                       "a190ce1c-d1b3-4bb9-b847-a037700d1abc", "607b3555-9594-49c0-99f1-36e562b8a23e"],
            "남자 장애인 화장실": ["89be8d6a-e510-47c7-ba6f-124a987d5dc3", "8322b792-1103-4128-9e1d-dd104ebf3677"],
            "여자 장애인 화장실": ["6f544bb4-3f24-46a7-a3cd-7610a3973835", "350fa752-17ca-4e28-96a0-6e586ec51bb6"]
        ]
        for (title, expected) in expectedIDs {
            let matching = labels.filter { $0.title == title }
            #expect(matching.count == expected.count)
            #expect(Set(matching.compactMap(\.unitID)) == Set(expected.compactMap(UUID.init(uuidString:))))
        }

        let mergedUnitID = UUID(uuidString: "d0fa5423-eebe-4a41-9d21-41ea3fbb4d45")!
        var mergedRoomCenters: Set<IndoorMapCoordinate> = []
        for label in labels {
            let id = try #require(label.unitID)
            let center = IndoorMapCoordinate(latitude: label.coordinate.latitude, longitude: label.coordinate.longitude)
            let geometry = try #require(areas.first { $0.0 == label.area }?.1 ?? units[id])
            #expect(geometry.contains(center), "IMDF 공간 밖 이름표 \(label.title ?? "")")
            if id == mergedUnitID { mergedRoomCenters.insert(center) }
        }
        #expect(mergedRoomCenters.count == 2)
    }
}
