import ComposableArchitecture
import Foundation
import IndoorMapComponents
import os

nonisolated enum BoothRoutingResult: Equatable, Sendable {
    case graph(coordinates: [IndoorMapCoordinate], passingGames: [CatalogGame], usedLinkedNodeFallback: Bool)
    case fallback(FallbackReason)

    enum FallbackReason: Equatable, Sendable {
        case missingLink
        case graphUnavailable
        case unreachable
    }
}

nonisolated struct BoothRoutingClient: Sendable, DependencyKey {
    var route: @Sendable (_ start: CatalogGame, _ destination: CatalogGame) -> BoothRoutingResult

    static let liveValue = Self { start, destination in
        guard let startID = start.mapUnitID, let destinationID = destination.mapUnitID else {
            return .fallback(.missingLink)
        }
        guard let planner = bundledPlanner else { return .fallback(.graphUnavailable) }
        guard planner.nodeID(for: startID) != nil, planner.nodeID(for: destinationID) != nil else {
            return .fallback(.missingLink)
        }
        guard let plan = planner.plan(from: startID, to: destinationID) else { return .fallback(.unreachable) }
        if plan.usedLinkedNodeFallback {
            logger.notice("통로만으로 연결되지 않아 공간 링크를 경유해요: \(startID.uuidString, privacy: .public) → \(destinationID.uuidString, privacy: .public)")
        }
        let passing = planner.passingBoothUnitIDs(along: plan.path, excluding: [startID, destinationID])
        return .graph(coordinates: plan.path.coordinates,
                      passingGames: passing.flatMap { gamesByUnitID[$0, default: []] },
                      usedLinkedNodeFallback: plan.usedLinkedNodeFallback)
    }

    static let testValue = Self { _, _ in .fallback(.graphUnavailable) }

    /// 앱 시작 시 메인 스레드 밖에서 통로와 흐름 색인을 준비한다.
    static func prewarm() {
        Task.detached(priority: .utility) { _ = bundledPlanner }
    }

    private static let logger = Logger(subsystem: "BEAVERROCKS", category: "Route")

    private static let bundledPlanner: GraphRoutePlanner? = {
        do {
            let graph = try SetecRoutingGraphLoader.loadBundled()
            let boothUnits = Dictionary(grouping: EventBooth.bundled, by: \.hall).mapValues { $0.map(\.unitID) }
            return GraphRoutePlanner(graph: graph, boothUnitsByHall: boothUnits)
        } catch {
            logger.error("SETEC 통로를 읽을 수 없어요: \(error.localizedDescription, privacy: .public)")
            return nil
        }
    }()

    private static let gamesByUnitID = Dictionary(grouping: Catalog.bundled.games.compactMap { game in
        game.mapUnitID.map { (unitID: $0, game: game) }
    }, by: \.unitID).mapValues { $0.map(\.game) }
}

extension DependencyValues {
    var boothRoutingClient: BoothRoutingClient {
        get { self[BoothRoutingClient.self] }
        set { self[BoothRoutingClient.self] = newValue }
    }
}
