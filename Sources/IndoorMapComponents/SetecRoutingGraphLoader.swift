import Foundation

public nonisolated enum SetecRoutingGraphLoader {
    public static func loadBundled() throws -> SetecRoutingGraph {
        guard let bundle = Bundle.module.url(forResource: "SETEC", withExtension: "bundle") else {
            throw IndoorMapLoadError.missingResource("SETEC.bundle")
        }
        return try load(directory: bundle.appending(path: "Navigation", directoryHint: .isDirectory))
    }

    public static func load(directory: URL) throws -> SetecRoutingGraph {
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase

        func read<T: Decodable>(_ type: T.Type, _ file: String) throws -> T {
            do {
                return try decoder.decode(type, from: Data(contentsOf: directory.appending(path: file)))
            } catch {
                throw IndoorMapLoadError.invalidData(file: file, reason: error.localizedDescription)
            }
        }

        let descriptor = try read(Descriptor.self, "navigation.json")
        let file = descriptor.routingFile
        let graph = try read(Graph.self, file)
        var nodes: [SetecRoutingGraph.NodeID: IndoorMapCoordinate] = [:]
        var edges: [SetecRoutingGraph.Edge] = []
        for feature in graph.features where feature.properties.role == "node" {
            guard case let .point(coordinate) = feature.geometry, feature.properties.level == 0,
                  nodes.updateValue(coordinate, forKey: feature.id) == nil else {
                throw IndoorMapLoadError.invalidData(file: file, reason: "노드 좌표·층·ID를 확인하세요: \(feature.id)")
            }
        }
        for feature in graph.features where feature.properties.role == "edge" {
            let properties = feature.properties
            guard let from = properties.from, let to = properties.to, from != to,
                  properties.direction == "undirected", properties.category == "walkway",
                  let first = nodes[from], let last = nodes[to],
                  case let .lineString(coordinates) = feature.geometry, coordinates.count >= 2,
                  coordinates.first == first, coordinates.last == last else {
                throw IndoorMapLoadError.invalidData(file: file, reason: "통로 방향·종류·양 끝 노드를 확인하세요: \(feature.id)")
            }
            edges.append(.init(from: from, to: to, coordinates: coordinates))
        }

        let linksFile = descriptor.featureLinksFile
        let links = try read(FeatureLinks.self, linksFile)
        var nodeByUnitID: [UUID: SetecRoutingGraph.NodeID] = [:]
        for link in links.features where link.featureType == "unit" {
            guard nodes[link.nodeId] != nil, nodeByUnitID.updateValue(link.nodeId, forKey: link.featureId) == nil else {
                throw IndoorMapLoadError.invalidData(file: linksFile, reason: "공간의 연결 노드를 확인하세요: \(link.featureId)")
            }
        }
        return SetecRoutingGraph(nodes: nodes, edges: edges, nodeByUnitID: nodeByUnitID)
    }

    private struct Descriptor: Decodable {
        let routingFile: String
        let featureLinksFile: String
    }

    private struct Graph: Decodable {
        let features: [Feature]

        struct Feature: Decodable {
            let id: String
            let properties: Properties
            let geometry: Geometry
        }

        struct Properties: Decodable {
            let role: String
            let level: Int?
            let from: String?
            let to: String?
            let direction: String?
            let category: String?
        }
    }

    private enum Geometry: Decodable {
        case point(IndoorMapCoordinate)
        case lineString([IndoorMapCoordinate])

        private enum CodingKeys: String, CodingKey { case type, coordinates }

        init(from decoder: any Decoder) throws {
            let values = try decoder.container(keyedBy: CodingKeys.self)
            func coordinate(_ ordinates: [Double]) throws -> IndoorMapCoordinate {
                if ordinates.count == 2 {
                    let point = IndoorMapCoordinate(latitude: ordinates[1], longitude: ordinates[0])
                    if point.isValid { return point }
                }
                throw DecodingError.dataCorruptedError(forKey: .coordinates, in: values,
                                                       debugDescription: "경도·위도 좌표를 확인하세요.")
            }

            switch try values.decode(String.self, forKey: .type) {
            case "Point":
                self = .point(try coordinate(values.decode([Double].self, forKey: .coordinates)))
            case "LineString":
                self = .lineString(try values.decode([[Double]].self, forKey: .coordinates).map(coordinate))
            default:
                throw DecodingError.dataCorruptedError(forKey: .type, in: values, debugDescription: "지원하지 않는 통로 도형입니다.")
            }
        }
    }

    private struct FeatureLinks: Decodable {
        let features: [Link]

        struct Link: Decodable {
            let featureId: UUID
            let nodeId: SetecRoutingGraph.NodeID
            let featureType: String
        }
    }
}
