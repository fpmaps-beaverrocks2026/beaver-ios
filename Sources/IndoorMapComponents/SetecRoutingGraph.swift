import Foundation

/// SETEC 단층 통로와 IMDF 공간에서 통로로 연결되는 지점.
public nonisolated struct SetecRoutingGraph: Sendable {
    public typealias NodeID = String

    public struct Edge: Sendable {
        public let from: NodeID
        public let to: NodeID
        public let coordinates: [IndoorMapCoordinate]

        public init(from: NodeID, to: NodeID, coordinates: [IndoorMapCoordinate]) {
            self.from = from
            self.to = to
            self.coordinates = coordinates
        }
    }

    public let nodes: [NodeID: IndoorMapCoordinate]
    public let edges: [Edge]
    public let nodeByUnitID: [UUID: NodeID]

    public init(nodes: [NodeID: IndoorMapCoordinate], edges: [Edge], nodeByUnitID: [UUID: NodeID]) {
        self.nodes = nodes
        self.edges = edges
        self.nodeByUnitID = nodeByUnitID
    }
}
