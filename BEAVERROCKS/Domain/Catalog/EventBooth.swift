import Foundation
import IndoorMapComponents
import os

/// An assigned booth in the official event layouts. Game IDs are the app's stable catalog IDs.
nonisolated struct EventBooth: Decodable, Equatable, Sendable {
    let code: String
    let hall: SetecExhibitionHall
    let unitID: UUID
    let gameID: Int?
    private let name: String?
    let subtitle: String?

    var title: String { game?.titleKo ?? name ?? code }
    var game: CatalogGame? { gameID.flatMap { Catalog.bundled.games.booth($0) } }
    /// 상세를 열고 평론을 남길 부스: 게임 부스, 없으면 파트너 부스.
    var reviewableGame: CatalogGame? { game ?? PartnerBooth.game(forCode: code) }
    var hallName: String { hall.title }

    var mapBooth: IndoorMapBooth {
        let zone: IndoorMapBooth.Zone = switch code.first {
        case "B": .blue
        case "Y": .yellow
        case "R": .red
        case "P": .partner
        case "S": .special
        default: .other
        }
        let number = Int(code.dropFirst()).map(String.init) ?? code
        let label = switch zone {
        case .blue, .yellow, .red: number
        case .partner, .special, .other: "\(code.prefix(1))\(number)"
        }
        return IndoorMapBooth(unitID: unitID, code: code, label: label, name: title, zone: zone)
    }

    static let bundled: [Self] = {
        do {
            guard let url = Bundle.main.url(forResource: "event-booths", withExtension: "json") else {
                throw CocoaError(.fileNoSuchFile)
            }
            return try JSONDecoder().decode([Self].self, from: Data(contentsOf: url))
        } catch {
            Logger(subsystem: "BEAVERROCKS", category: "Map")
                .error("Could not load event-booths.json: \(error.localizedDescription, privacy: .public)")
            return []
        }
    }()

    static let mapBooths = bundled.map(\.mapBooth)
    static let byCode = Dictionary(uniqueKeysWithValues: bundled.map { ($0.code, $0) })
    static let byGameID = Dictionary(uniqueKeysWithValues: bundled.compactMap { booth in
        booth.gameID.map { ($0, booth) }
    })
}

extension SetecExhibitionHall {
    var title: String { "제\(rawValue)전시관" }
}

extension CatalogGame {
    var eventBooth: EventBooth? { EventBooth.byGameID[no] ?? PartnerBooth.group(no)?.booths.first }
    var displayBooth: String { PartnerBooth.group(no)?.codeText ?? eventBooth?.code ?? booth }
    var mapUnitID: UUID? { unitId.flatMap(UUID.init(uuidString:)) ?? eventBooth?.unitID }
}
