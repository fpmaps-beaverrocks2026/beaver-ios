import Foundation
import Testing
@testable import IndoorMapComponents

struct MapAreaLabelTests {
    @Test func 피그마_장소_이름표를_해당_IMDF_공간에_표시한다() async throws {
        let map = try await IndoorMap.loadSetec()
        let units = Dictionary(uniqueKeysWithValues: map.features.filter { $0.kind == .unit }
            .map { ($0.sourceID, $0) })
        let areas = SetecMapArea.allCases.compactMap { area in
            units[area.unitID].map { (area, area.selectionGeometry(for: $0.geometry, on: map.features)) }
        }
        let labels = IndoorMapAreaLabel.labels(for: areas, units: units, booths: [])
        let expectedIDs = [
            "인포데스크": ["ae98c901-5281-4048-be29-4ef8d4f6120f"],
            "미니게임 라운지": ["6834e529-bc1c-47f1-afa3-bef2f3a6b040"],
            "티켓부스": ["00af89fc-ffba-4c95-9498-0dccefba23f3"],
            "스마일게이트 인디관": ["978452d4-574b-47a5-a3ee-3eebc21213ef"],
            "메인 무대": ["31c47358-645c-4eb2-80c3-7efb373a130d"],
            "FGT 존": ["72f793ed-7772-4aac-8444-b098ff1981ab"],
            "리워드 존": ["a9f5e526-f411-472f-a5fa-5a63da5d1f6e"]
        ]
        for (title, expected) in expectedIDs {
            let matching = labels.filter { $0.title == title }
            #expect(matching.count == expected.count)
            #expect(Set(matching.compactMap(\.unitID)) == Set(expected.compactMap(UUID.init(uuidString:))))
        }

        let restrooms = units.values.filter { $0.category?.hasPrefix("restroom.") == true }
        let restroomLabels = labels.filter(\.isRestroom)
        #expect(restroomLabels.count == restrooms.count)
        #expect(Set(restroomLabels.compactMap(\.unitID)) == Set(restrooms.map(\.sourceID)))
        let priorityLabels = restroomLabels.prefix { $0.unitID.flatMap { units[$0]?.category }?.hasSuffix(".wheelchair") == true }
        #expect(priorityLabels.count == 4)

        for label in labels {
            let id = try #require(label.unitID)
            let center = IndoorMapCoordinate(latitude: label.coordinate.latitude, longitude: label.coordinate.longitude)
            let geometry = try #require(areas.first { $0.0 == label.area }?.1 ?? units[id]?.geometry)
            #expect(geometry.contains(center), "IMDF 공간 밖 이름표 \(label.title ?? "")")
            if label.isRestroom { #expect(label.title == units[id]?.name) }
        }
    }
}
