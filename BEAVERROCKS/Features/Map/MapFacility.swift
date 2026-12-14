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
    }

    let id: UUID
    let category: Category
    let name: String
    let location: String?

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
