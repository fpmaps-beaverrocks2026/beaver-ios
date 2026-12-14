import Foundation
import IndoorMapComponents

/// 두 방향의 통로 비용을 색인하고 실제 이동 거리 한도 안에서 경로를 고른다.
nonisolated struct GraphRoutePlanner: Sendable {
    typealias NodeID = SetecRoutingGraph.NodeID

    struct Path: Equatable, Sendable {
        let nodeIDs: [NodeID]
        let coordinates: [IndoorMapCoordinate]
        let lengthMeters: Double
    }

    struct Plan: Sendable {
        let path: Path
        let shortest: Path
        let appliedPenalty: Double
        let usedLinkedNodeFallback: Bool
    }

    private struct Traversal: Sendable {
        let from: NodeID
        let to: NodeID
        let coordinates: [IndoorMapCoordinate]
        let meters: Double
        let isAgainstFlow: Bool
    }

    let configuration: RouteFlowConfiguration
    private let graph: SetecRoutingGraph
    private let linkedNodes: Set<NodeID>
    private let points: [NodeID: RouteFlow.Point]
    private let outgoing: [NodeID: [Traversal]]
    private let boothUnitsByNode: [NodeID: [UUID]]

    init(graph: SetecRoutingGraph, boothUnitsByHall: [SetecExhibitionHall: [UUID]],
         configuration: RouteFlowConfiguration = .init()) {
        self.graph = graph
        linkedNodes = Set(graph.nodeByUnitID.values)
        self.configuration = configuration
        let origin = graph.nodes.min(by: { $0.key < $1.key })?.value
            ?? IndoorMapCoordinate(latitude: 0, longitude: 0)
        let projection = RouteFlow.Projection(origin: origin)
        let points = graph.nodes.mapValues(projection.point)
        self.points = points

        let boothNodesByHall = boothUnitsByHall.mapValues { units in units.compactMap { graph.nodeByUnitID[$0] } }
        let flow = RouteFlow(points: points, boothNodesByHall: boothNodesByHall, configuration: configuration)
        var boothUnitsByNode: [NodeID: [UUID]] = [:]
        for unit in Set(boothUnitsByHall.values.joined()).sorted(by: { $0.uuidString < $1.uuidString }) {
            if let node = graph.nodeByUnitID[unit] { boothUnitsByNode[node, default: []].append(unit) }
        }
        self.boothUnitsByNode = boothUnitsByNode

        var outgoing: [NodeID: [Traversal]] = [:]
        for edge in graph.edges {
            let shape = edge.coordinates.map(projection.point)
            let meters = zip(shape, shape.dropFirst()).reduce(0.0) { $0 + $1.0.distance(to: $1.1) }
            let direction = flow.direction(from: edge.from, to: edge.to)
            outgoing[edge.from, default: []].append(
                Traversal(from: edge.from, to: edge.to, coordinates: edge.coordinates, meters: meters,
                          isAgainstFlow: direction == .againstFlow)
            )
            outgoing[edge.to, default: []].append(
                Traversal(from: edge.to, to: edge.from, coordinates: edge.coordinates.reversed(), meters: meters,
                          isAgainstFlow: direction == .withFlow)
            )
        }
        self.outgoing = outgoing
    }

    func nodeID(for unitID: UUID) -> NodeID? { graph.nodeByUnitID[unitID] }

    func plan(from startUnitID: UUID, to destinationUnitID: UUID) -> Plan? {
        guard let start = nodeID(for: startUnitID), let destination = nodeID(for: destinationUnitID) else { return nil }
        let corridorShortest = search(from: start, to: destination, penalty: 1, allowsLinkedTransit: false)
        let usedLinkedNodeFallback = corridorShortest == nil
        guard let shortest = corridorShortest
            ?? search(from: start, to: destination, penalty: 1, allowsLinkedTransit: true) else { return nil }

        let maximum = configuration.maximumLength(shortest: shortest.lengthMeters)
        for penalty in [configuration.againstFlowPenalty] + configuration.reducedPenalties {
            if let path = search(from: start, to: destination, penalty: penalty,
                                 allowsLinkedTransit: usedLinkedNodeFallback), path.lengthMeters <= maximum {
                return Plan(path: path, shortest: shortest, appliedPenalty: penalty,
                            usedLinkedNodeFallback: usedLinkedNodeFallback)
            }
        }
        return Plan(path: shortest, shortest: shortest, appliedPenalty: 1,
                    usedLinkedNodeFallback: usedLinkedNodeFallback)
    }

    /// 경로의 통로에서 가지 하나로 연결된 부스를 처음 만나는 순서로 돌려준다.
    func passingBoothUnitIDs(along path: Path, excluding endpoints: Set<UUID>) -> [UUID] {
        var seen = endpoints
        var units: [UUID] = []
        for node in path.nodeIDs where !linkedNodes.contains(node) {
            for boothNode in outgoing[node, default: []].map(\.to).sorted() {
                for unit in boothUnitsByNode[boothNode, default: []] where seen.insert(unit).inserted {
                    units.append(unit)
                }
            }
        }
        return units
    }

    private func search(from start: NodeID, to destination: NodeID, penalty: Double,
                        allowsLinkedTransit: Bool) -> Path? {
        guard let origin = graph.nodes[start], let startPoint = points[start], let target = points[destination] else {
            return nil
        }
        var queue = RouteSearchQueue()
        queue.insert(.init(node: start, cost: 0, estimate: startPoint.distance(to: target)))
        var bestCost = [start: 0.0]
        var previous: [NodeID: Traversal] = [:]
        while let entry = queue.pop() {
            guard entry.cost == bestCost[entry.node] else { continue }
            if entry.node == destination {
                var reversed: [Traversal] = []
                var node = destination
                while let traversal = previous[node] {
                    reversed.append(traversal)
                    node = traversal.from
                }
                let traversals = reversed.reversed()
                return Path(nodeIDs: [start] + traversals.map(\.to),
                            coordinates: [origin] + traversals.flatMap { $0.coordinates.dropFirst() },
                            lengthMeters: traversals.reduce(0) { $0 + $1.meters })
            }
            guard allowsLinkedTransit || entry.node == start || !linkedNodes.contains(entry.node) else { continue }
            for traversal in outgoing[entry.node, default: []] {
                guard allowsLinkedTransit || traversal.to == destination || !linkedNodes.contains(traversal.to) else {
                    continue
                }
                let cost = entry.cost + traversal.meters * (traversal.isAgainstFlow ? penalty : 1)
                guard cost < bestCost[traversal.to, default: .infinity], let point = points[traversal.to] else {
                    continue
                }
                bestCost[traversal.to] = cost
                previous[traversal.to] = traversal
                queue.insert(.init(node: traversal.to, cost: cost, estimate: cost + point.distance(to: target)))
            }
        }
        return nil
    }
}

/// A* 후보를 예상 총비용 순으로 꺼낸다.
private nonisolated struct RouteSearchQueue {
    struct Entry {
        let node: SetecRoutingGraph.NodeID
        let cost: Double
        let estimate: Double

        func precedes(_ other: Self) -> Bool {
            if estimate != other.estimate { return estimate < other.estimate }
            if cost != other.cost { return cost < other.cost }
            return node < other.node
        }
    }

    private var entries: [Entry] = []

    mutating func insert(_ entry: Entry) {
        entries.append(entry)
        var child = entries.count - 1
        while child > 0 {
            let parent = (child - 1) / 2
            guard entries[child].precedes(entries[parent]) else { break }
            entries.swapAt(child, parent)
            child = parent
        }
    }

    mutating func pop() -> Entry? {
        guard entries.count > 1 else { return entries.popLast() }
        entries.swapAt(0, entries.count - 1)
        let first = entries.removeLast()
        var parent = 0
        while 2 * parent + 1 < entries.count {
            let left = 2 * parent + 1
            let right = left + 1
            let child = right < entries.count && entries[right].precedes(entries[left]) ? right : left
            guard entries[child].precedes(entries[parent]) else { break }
            entries.swapAt(parent, child)
            parent = child
        }
        return first
    }
}
