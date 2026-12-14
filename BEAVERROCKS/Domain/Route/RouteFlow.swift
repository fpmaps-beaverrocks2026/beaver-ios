import Foundation
import IndoorMapComponents

/// 전시관 반시계 흐름과 우회 허용 범위.
nonisolated struct RouteFlowConfiguration: Sendable {
    var zonePaddingMeters = 8.0
    var centerClearanceMeters = 3.0
    var alignmentThreshold = 0.5
    var againstFlowPenalty = 3.0
    var reducedPenalties = [2.0, 1.5]
    var maximumDetourRatio = 1.5
    var minimumDetourAllowanceMeters = 30.0

    func maximumLength(shortest: Double) -> Double {
        max(shortest * maximumDetourRatio, shortest + minimumDetourAllowanceMeters)
    }
}

nonisolated struct RouteFlow {
    typealias NodeID = SetecRoutingGraph.NodeID

    enum Direction: Equatable {
        case withFlow
        case againstFlow
        case neutral
    }

    struct Point: Sendable {
        let x: Double
        let y: Double

        func distance(to other: Self) -> Double { hypot(x - other.x, y - other.y) }
    }

    struct Projection {
        let origin: IndoorMapCoordinate

        func point(_ coordinate: IndoorMapCoordinate) -> Point {
            let metersPerDegree = 111_320.0
            return Point(
                x: (coordinate.longitude - origin.longitude) * metersPerDegree * cos(origin.latitude * .pi / 180),
                y: (coordinate.latitude - origin.latitude) * metersPerDegree
            )
        }
    }

    private struct Zone {
        let center: Point
        let radius: Double
    }

    private let points: [NodeID: Point]
    private let boothNodes: Set<NodeID>
    private let zones: [Zone]
    private let configuration: RouteFlowConfiguration

    init(points: [NodeID: Point], boothNodesByHall: [SetecExhibitionHall: [NodeID]],
         configuration: RouteFlowConfiguration) {
        self.points = points
        self.configuration = configuration
        boothNodes = Set(boothNodesByHall.values.joined())
        zones = SetecExhibitionHall.allCases.compactMap { hall in
            let nodes = Set(boothNodesByHall[hall, default: []]).sorted().compactMap { points[$0] }
            guard !nodes.isEmpty else { return nil }
            let center = Point(x: nodes.reduce(0) { $0 + $1.x } / Double(nodes.count),
                               y: nodes.reduce(0) { $0 + $1.y } / Double(nodes.count))
            let radius = (nodes.map { center.distance(to: $0) }.max() ?? 0) + configuration.zonePaddingMeters
            return Zone(center: center, radius: radius)
        }
    }

    func direction(from: NodeID, to: NodeID) -> Direction {
        guard !boothNodes.contains(from), !boothNodes.contains(to),
              let a = points[from], let b = points[to] else { return .neutral }
        let midpoint = Point(x: (a.x + b.x) / 2, y: (a.y + b.y) / 2)
        // 구역이 겹치면 중점에서 가까운 전시관을 적용한다.
        var nearest: (zone: Zone, distance: Double)?
        for zone in zones {
            let distance = midpoint.distance(to: zone.center)
            if distance <= zone.radius, distance < (nearest?.distance ?? .infinity) {
                nearest = (zone, distance)
            }
        }
        let length = a.distance(to: b)
        guard let (zone, distance) = nearest, distance > configuration.centerClearanceMeters, length > 0 else {
            return .neutral
        }
        // 북쪽이 +y인 평면에서 중심 벡터를 90° 반시계 회전한다.
        let tangentX = -(midpoint.y - zone.center.y) / distance
        let tangentY = (midpoint.x - zone.center.x) / distance
        let alignment = ((b.x - a.x) * tangentX + (b.y - a.y) * tangentY) / length
        if alignment > configuration.alignmentThreshold { return .withFlow }
        if alignment < -configuration.alignmentThreshold { return .againstFlow }
        return .neutral
    }
}
