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
        return map.features.compactMap { unit in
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
            return Self(id: unit.sourceID, category: category, name: name,
                        location: unit.floorID.flatMap { floorNames[$0] })
        }
    }
}
