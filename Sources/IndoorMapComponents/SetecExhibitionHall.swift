import Foundation

/// Exhibition halls on SETEC's ground floor.
public nonisolated enum SetecExhibitionHall: Int, CaseIterable, Decodable, Sendable {
    case first = 1
    case second = 2

    var unitID: UUID {
        switch self {
        case .first: UUID(uuidString: "6c8a10ab-23b1-4408-aadc-8c3aa0ce3b29")!
        case .second: UUID(uuidString: "f0b9287c-fbb2-4505-9bfb-8ed0610dc9b2")!
        }
    }

    var heading: Double {
        switch self {
        case .first: 66.75
        case .second: 111.75
        }
    }
}
