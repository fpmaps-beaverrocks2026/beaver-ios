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

    private struct SearchResult {
        var costs: [NodeID: Double]
        var previous: [NodeID: Traversal] = [:]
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
        let corridorShortest = path(from: start, to: destination, penalty: 1, allowsLinkedTransit: false)
        let usedLinkedNodeFallback = corridorShortest == nil
        guard let shortest = corridorShortest
            ?? path(from: start, to: destination, penalty: 1, allowsLinkedTransit: true) else { return nil }

        let maximum = configuration.maximumLength(shortest: shortest.lengthMeters)
        for penalty in [configuration.againstFlowPenalty] + configuration.reducedPenalties {
            if let path = path(from: start, to: destination, penalty: penalty,
                               allowsLinkedTransit: usedLinkedNodeFallback), path.lengthMeters <= maximum {
                return Plan(path: path, shortest: shortest, appliedPenalty: penalty,
                            usedLinkedNodeFallback: usedLinkedNodeFallback)
            }
        }
        return Plan(path: shortest, shortest: shortest, appliedPenalty: 1,
                    usedLinkedNodeFallback: usedLinkedNodeFallback)
    }

    /// 도달 가능한 노드까지의 반시계 흐름 비용을 한 번의 Dijkstra 탐색으로 구한다.
    func flowCosts(from startUnitID: UUID) -> [NodeID: Double]? {
        guard let start = nodeID(for: startUnitID), points[start] != nil else { return nil }
        return search(from: start, penalty: configuration.againstFlowPenalty).costs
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

    private func path(from start: NodeID, to destination: NodeID, penalty: Double,
                      allowsLinkedTransit: Bool) -> Path? {
        guard let origin = graph.nodes[start], points[destination] != nil else {
            return nil
        }
        let result = search(from: start, to: destination, penalty: penalty, allowsLinkedTransit: allowsLinkedTransit)
        guard result.costs[destination] != nil else { return nil }
        var reversed: [Traversal] = []
        var node = destination
        while let traversal = result.previous[node] {
            reversed.append(traversal)
            node = traversal.from
        }
        let traversals = reversed.reversed()
        return Path(nodeIDs: [start] + traversals.map(\.to),
                    coordinates: [origin] + traversals.flatMap { $0.coordinates.dropFirst() },
                    lengthMeters: traversals.reduce(0) { $0 + $1.meters })
    }

    private func search(from start: NodeID, to destination: NodeID? = nil, penalty: Double,
                        allowsLinkedTransit: Bool = false) -> SearchResult {
        let target = destination.flatMap { points[$0] }
        func remainingDistance(from node: NodeID) -> Double {
            guard let target, let point = points[node] else { return 0 }
            return point.distance(to: target)
        }

        var queue = RouteSearchQueue()
        queue.insert(.init(node: start, cost: 0, estimate: remainingDistance(from: start)))
        var result = SearchResult(costs: [start: 0])
        while let entry = queue.pop() {
            guard entry.cost == result.costs[entry.node] else { continue }
            if entry.node == destination { break }
            // 전체 탐색에서는 모든 공간 링크가 후보 목적지지만 경유할 수는 없다.
            guard allowsLinkedTransit || entry.node == start || !linkedNodes.contains(entry.node) else { continue }
            for traversal in outgoing[entry.node, default: []] {
                if let destination, !allowsLinkedTransit, traversal.to != destination, linkedNodes.contains(traversal.to) {
                    continue
                }
                let cost = entry.cost + traversal.meters * (traversal.isAgainstFlow ? penalty : 1)
                guard cost < result.costs[traversal.to, default: .infinity] else { continue }
                result.costs[traversal.to] = cost
                if destination != nil { result.previous[traversal.to] = traversal }
                queue.insert(.init(node: traversal.to, cost: cost, estimate: cost + remainingDistance(from: traversal.to)))
            }
        }
        return result
    }
}

/// 탐색 후보를 예상 총비용 순으로 꺼낸다.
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
