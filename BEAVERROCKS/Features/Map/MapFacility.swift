import Foundation
import IndoorMapComponents

/// SETEC 도면에 이름이 있는 행사 편의시설을 시트에 보여준다.
nonisolated struct MapFacility: Identifiable {
    enum Category: CaseIterable, Hashable, Sendable {
        case all, toilet, infoDesk, rewardZone

        var title: String {
            switch self {
            case .all: "전체"
            case .toilet: "화장실"
            case .infoDesk: "인포데스크"
            case .rewardZone: "리워드존"
            }
        }

        var mapIconName: String? {
            switch self {
            case .all: nil
            case .toilet: "MapFacilityToilet"
            case .infoDesk: "MapFacilityInfoDesk"
            case .rewardZone: "MapFacilityRewardZone"
            }
        }
    }

    struct PinGroup: Equatable {
        let category: Category
        let unitIDs: [UUID]
    }

    let id: UUID
    let category: Category
    let name: String
    let location: String?

    // SETEC 1층 도면의 화장실 위치를 전시관 순으로 표시한다.
    private static let restroomLocations: [UUID: (name: String, order: Int)] = {
        let groups = [
            ("1전시관 안", [
                "1933d273-2e1d-42d6-aade-2d68db340210", "24f0913a-1df4-4916-9f48-398910fad2a7"
            ]),
            ("1전시관 옆 로비", [
                "787b497d-0813-47e2-b731-7b820b8af4b5", "a190ce1c-d1b3-4bb9-b847-a037700d1abc",
                "89be8d6a-e510-47c7-ba6f-124a987d5dc3", "6f544bb4-3f24-46a7-a3cd-7610a3973835"
            ]),
            ("2전시관 안", [
                "1a749cdc-a162-4653-ae12-44824a39eec2", "0382a861-8637-4940-9a65-e735564d42f4"
            ]),
            ("3전시관 옆 로비", [
                "2d101e28-0c74-4650-b989-f8d68d0a2e2a", "607b3555-9594-49c0-99f1-36e562b8a23e",
                "8322b792-1103-4128-9e1d-dd104ebf3677", "350fa752-17ca-4e28-96a0-6e586ec51bb6"
            ])
        ]
        let rooms = groups.flatMap { name, ids in ids.map { (id: UUID(uuidString: $0)!, name: name) } }
        return Dictionary(uniqueKeysWithValues: rooms.enumerated().map { order, room in
            (room.id, (name: room.name, order: order))
        })
    }()

    static func pinGroups(_ facilities: [Self], filter: Category) -> [PinGroup] {
        let idsByCategory = Dictionary(grouping: facilities, by: \.category)
        return Category.allCases.compactMap { category in
            guard category != .all, filter == .all || category == filter,
                  let facilities = idsByCategory[category] else { return nil }
            return PinGroup(category: category, unitIDs: facilities.map(\.id))
        }
    }

    static func from(_ map: IndoorMap) -> [Self] {
        let floorNames = Dictionary(uniqueKeysWithValues: map.floors.map { ($0.id, $0.name) })
        let facilities: [Self] = map.features.compactMap { unit in
            guard unit.kind == .unit, let name = unit.name else { return nil }
            let category: Category
            if unit.category?.hasPrefix("restroom.") == true {
                category = .toilet
            } else if name == Category.infoDesk.title {
                category = .infoDesk
            } else if name == Category.rewardZone.title {
                category = .rewardZone
            } else {
                return nil
            }
            let floor = unit.floorID.flatMap { floorNames[$0] }
            let roomLocation = category == .toilet ? restroomLocations[unit.sourceID]?.name : nil
            let location = [floor, roomLocation].compactMap { $0 }.joined(separator: " · ")
            return Self(id: unit.sourceID, category: category, name: name, location: location.isEmpty ? nil : location)
        }
        return facilities.sorted {
            (restroomLocations[$0.id]?.order ?? Int.max) < (restroomLocations[$1.id]?.order ?? Int.max)
        }
    }
}
