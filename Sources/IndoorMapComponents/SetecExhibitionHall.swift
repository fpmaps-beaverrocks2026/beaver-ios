import Foundation

/// Exhibition halls on SETEC's ground floor.
public nonisolated enum SetecExhibitionHall: Int, CaseIterable, Decodable, Sendable {
    case first = 1
    case second = 2

    var unitID: UUID {
        switch self {
        case .first: UUID(uuidString: "ed6abe6b-eff0-4cf8-bef5-456d66468466")!
        case .second: UUID(uuidString: "416ee1fb-6dad-4235-a52a-10137e76a2ef")!
        }
    }

    var heading: Double {
        switch self {
        case .first: 66.75
        case .second: 111.75
        }
    }
}
