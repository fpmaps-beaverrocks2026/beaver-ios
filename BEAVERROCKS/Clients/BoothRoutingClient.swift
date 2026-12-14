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
    var nearbyBooths: @Sendable (_ start: CatalogGame) -> [CatalogGame]

    static let liveValue = Self(route: { start, destination in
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
    }, nearbyBooths: { start in
        guard let hall = start.eventBooth?.hall, let startID = start.mapUnitID, let planner = bundledPlanner,
              let costs = planner.flowCosts(from: startID) else { return clockwiseBooths(from: start) }

        return gamesByHall[hall, default: []].compactMap { game -> (game: CatalogGame, cost: Double)? in
            guard game.no != start.no, let unitID = game.mapUnitID, let node = planner.nodeID(for: unitID),
                  let cost = costs[node] else { return nil }
            return (game, cost)
        }
        .sorted { ($0.cost, $0.game.no) < ($1.cost, $1.game.no) }
        .map(\.game)
    })

    static let testValue = Self(route: { _, _ in .fallback(.graphUnavailable) }, nearbyBooths: clockwiseBooths(from:))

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

    private static let gamesByHall = Dictionary(grouping: Catalog.bundled.games.compactMap { game in
        game.eventBooth.map { (hall: $0.hall, game: game) }
    }, by: \.hall).mapValues { $0.map(\.game) }

    private static func clockwiseBooths(from start: CatalogGame) -> [CatalogGame] {
        let games = start.eventBooth.map { gamesByHall[$0.hall, default: []] } ?? Catalog.bundled.games
        let numbers = BoothRoute.nextBooths(from: start.no, direction: .clockwise, boothNumbers: games.map(\.no),
                                            limit: games.count)
        return numbers.compactMap { games.booth($0) }
    }
}

extension DependencyValues {
    var boothRoutingClient: BoothRoutingClient {
        get { self[BoothRoutingClient.self] }
        set { self[BoothRoutingClient.self] = newValue }
    }
}
