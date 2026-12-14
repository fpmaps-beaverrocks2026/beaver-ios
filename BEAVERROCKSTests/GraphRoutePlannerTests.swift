import Foundation
import IndoorMapComponents
import Testing
@testable import BEAVERROCKS

@Suite("SETEC 통로 길찾기")
struct GraphRoutePlannerTests {
    @Test func 한도_안에서는_조금_긴_반시계_경로를_고른다() throws {
        let ring = SquareRing(scale: 1)
        let plan = try #require(ring.planner.plan(from: ring.start, to: ring.end))

        #expect(plan.shortest.nodeIDs == ["a", "nw", "ne", "east", "b"])
        #expect(plan.path.nodeIDs == ["a", "nw", "west", "sw", "se", "east", "b"])
        #expect(plan.path.lengthMeters > plan.shortest.lengthMeters)
        #expect(plan.appliedPenalty == 3)
        #expect(ring.planner.passingBoothUnitIDs(along: plan.path, excluding: [ring.start, ring.end]) == ring.counterclockwiseBooths)

        #expect(plan.path.coordinates[1] == ring.bend)
        let reverse = try #require(ring.planner.plan(from: ring.end, to: ring.start))
        #expect(reverse.path.coordinates.dropLast().last == ring.bend)
    }

    @Test func 반시계_우회가_너무_길면_순수_최단_경로를_고른다() throws {
        let ring = SquareRing(scale: 4)
        let plan = try #require(ring.planner.plan(from: ring.start, to: ring.end))

        #expect(plan.path == plan.shortest)
        #expect(plan.shortest.nodeIDs == ["a", "nw", "ne", "east", "b"])
        #expect(plan.appliedPenalty == 1.5)
    }

    @Test func 근처_추천은_최단거리보다_반시계_흐름_비용을_우선한다() throws {
        let ring = SquareRing(scale: 1)
        let clockwise = try #require(ring.planner.plan(from: ring.start, to: ring.clockwiseBooth))
        let counterclockwiseBooth = try #require(ring.counterclockwiseBooths.last)
        let counterclockwise = try #require(ring.planner.plan(from: ring.start, to: counterclockwiseBooth))
        let costs = try #require(ring.planner.flowCosts(from: ring.start))
        let clockwiseCost = try #require(costs["c"])
        let counterclockwiseCost = try #require(costs["d"])

        #expect(clockwise.shortest.lengthMeters < counterclockwise.shortest.lengthMeters)
        #expect(clockwiseCost > counterclockwiseCost)
    }

    @Test func 근처_추천_비용은_공간_링크를_목적지로만_사용한다() throws {
        let fixture = LinkedShortcut()
        let plan = try #require(fixture.planner.plan(from: fixture.start, to: fixture.end))
        let costs = try #require(fixture.planner.flowCosts(from: fixture.start))
        let endCost = try #require(costs["end"])

        #expect(endCost >= plan.shortest.lengthMeters)
        #expect(costs["shortcut"] != nil)
        #expect(costs["isolated"] == nil)
    }

    @Test func 부스_가지와_구역_밖과_전시관_중심의_통로는_중립이다() {
        let flow = RouteFlow(
            points: [
                "a": .init(x: -10, y: 10), "b": .init(x: 10, y: 10), "booth": .init(x: 11, y: 10),
                "oppositeBooth": .init(x: -11, y: -10), "outsideA": .init(x: -10, y: 25),
                "outsideB": .init(x: 10, y: 25), "centerA": .init(x: -4, y: 1), "centerB": .init(x: 4, y: 1),
            ],
            boothNodesByHall: [.first: ["booth", "oppositeBooth"]], configuration: .init()
        )
        #expect(flow.direction(from: "a", to: "b") == .againstFlow)
        #expect(flow.direction(from: "b", to: "a") == .withFlow)
        #expect(flow.direction(from: "booth", to: "b") == .neutral)
        #expect(flow.direction(from: "b", to: "booth") == .neutral)
        #expect(flow.direction(from: "outsideA", to: "outsideB") == .neutral)
        #expect(flow.direction(from: "centerA", to: "centerB") == .neutral)
    }

    @Test func 공간_링크를_가로지르는_지름길이_있어도_두_경로_모두_통로로_안내한다() throws {
        let fixture = LinkedShortcut()
        let plan = try #require(fixture.planner.plan(from: fixture.start, to: fixture.end))
        let corridor = ["start", "left", "upperLeft", "upperRight", "right", "end"]
        #expect(plan.path.nodeIDs == corridor)
        #expect(plan.shortest.nodeIDs == corridor)
        #expect(!plan.usedLinkedNodeFallback)
        #expect(fixture.planner.passingBoothUnitIDs(along: plan.path, excluding: [fixture.start, fixture.end])
                == [fixture.adjacentBooth])
    }

    @Test func 연결된_공간끼리_직행할_수_있고_통로가_없는_경우에만_링크를_경유한다() throws {
        let fixture = LinkedShortcut()
        for (start, end) in [(fixture.isolated, fixture.shortcut), (fixture.shortcut, fixture.isolated)] {
            let direct = try #require(fixture.planner.plan(from: start, to: end))
            #expect(direct.path.nodeIDs.count == 2)
            #expect(!direct.usedLinkedNodeFallback)
        }
        for (start, end) in [(fixture.isolated, fixture.end), (fixture.end, fixture.isolated)] {
            let plan = try #require(fixture.planner.plan(from: start, to: end))
            #expect(plan.usedLinkedNodeFallback)
            #expect(Array(plan.path.nodeIDs.dropFirst().dropLast()).contains("shortcut"))
            #expect(Array(plan.shortest.nodeIDs.dropFirst().dropLast()).contains("shortcut"))
        }
    }

    @Test func 모든_공식_부스_사이의_양방향_경로는_공간_링크를_경유하지_않는다() throws {
        let setec = try SetecFixture()
        #expect(setec.graph.nodes.count == 367)
        #expect(setec.graph.edges.count == 530)
        #expect(setec.linkedNodes.count == 134)
        #expect(setec.booths.count == 122)
        for booth in setec.booths {
            for other in setec.booths where other.unitID != booth.unitID {
                try setec.checkedPlan(from: booth, to: other)
            }
        }
    }

    @Test func SETEC_장애인_화장실은_공간_링크를_경유해서_양방향으로_오갈_수_있다() throws {
        let setec = try SetecFixture()
        let booth = try #require(setec.booths.first)
        let restrooms = [
            "89be8d6a-e510-47c7-ba6f-124a987d5dc3", // 남자 장애인 화장실
            "6f544bb4-3f24-46a7-a3cd-7610a3973835", // 여자 장애인 화장실
        ]
        for unitID in restrooms {
            let restroom = try #require(UUID(uuidString: unitID))
            for (start, end) in [(booth.unitID, restroom), (restroom, booth.unitID)] {
                let plan = try #require(setec.planner.plan(from: start, to: end))
                #expect(plan.usedLinkedNodeFallback)
                #expect(plan.path.nodeIDs.first == setec.graph.nodeByUnitID[start])
                #expect(plan.path.nodeIDs.last == setec.graph.nodeByUnitID[end])
                #expect(setec.passesLinkedNode(plan.path))
                #expect(setec.passesLinkedNode(plan.shortest))
            }
        }
    }

    @Test func SETEC_고정_표본_400쌍에서_우회_한도를_지키고_마주침이_감소한다() throws {
        let setec = try SetecFixture()
        let pairs = try setec.samplePairs(count: 400)
        #expect(pairs.contains { $0.0.hall != $0.1.hall })
        var ratios: [Double] = []
        var flowUse: [DirectedEdge: Int] = [:]
        var shortestUse: [DirectedEdge: Int] = [:]
        var penalties: [Double: Int] = [:]
        var linkedNodeFallbacks = 0
        for (start, end) in pairs {
            let plan = try setec.checkedPlan(from: start, to: end)
            ratios.append(plan.path.lengthMeters / plan.shortest.lengthMeters)
            for edge in DirectedEdge.along(plan.path) { flowUse[edge, default: 0] += 1 }
            for edge in DirectedEdge.along(plan.shortest) { shortestUse[edge, default: 0] += 1 }
            penalties[plan.appliedPenalty, default: 0] += 1
            if plan.usedLinkedNodeFallback { linkedNodeFallbacks += 1 }
        }
        let flowShare = headOnShare(flowUse)
        let shortestShare = headOnShare(shortestUse)
        #expect(flowShare < shortestShare)

        ratios.sort()
        let median = (ratios[199] + ratios[200]) / 2
        let p90 = ratios[359]
        let maximum = try #require(ratios.last)
        let counts = [3.0, 2.0, 1.5, 1.0].map { "\($0)=\(penalties[$0, default: 0])" }.joined(separator: " ")
        print(String(format: "SETEC 400쌍: 거리 중앙값 %.4f, p90 %.4f, 최대 %.4f, 마주침 최단 %.2f%% → 흐름 %.2f%%",
                     median, p90, maximum, shortestShare * 100, flowShare * 100))
        print("SETEC 400쌍: 적용 가중치 \(counts), 공간 링크 경유 폴백 \(linkedNodeFallbacks)건")
    }

    @Test(.enabled(if: ProcessInfo.processInfo.environment["ROUTE_FLOW_DUMP"] != nil))
    func 경로_표본_12쌍을_JSON으로_내보낸다() throws {
        struct Sample: Encodable {
            let start: String
            let end: String
            let flow: [[Double]]
            let shortest: [[Double]]
            let passesLinkedNode: Bool
            let shortestPassesLinkedNode: Bool
        }
        let setec = try SetecFixture()
        let samples = try setec.samplePairs(count: 12).map { start, end in
            let plan = try setec.checkedPlan(from: start, to: end)
            return Sample(start: start.code, end: end.code, flow: plan.path.coordinates.map { [$0.longitude, $0.latitude] },
                          shortest: plan.shortest.coordinates.map { [$0.longitude, $0.latitude] },
                          passesLinkedNode: setec.passesLinkedNode(plan.path),
                          shortestPassesLinkedNode: setec.passesLinkedNode(plan.shortest))
        }
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try encoder.encode(samples).write(to: URL(fileURLWithPath: "/tmp/bui-route-samples.json"), options: .atomic)
    }

    private func headOnShare(_ usage: [DirectedEdge: Int]) -> Double {
        let opposing = usage.reduce(0) { $0 + min($1.value, usage[$1.key.reversed, default: 0]) }
        return Double(opposing) / Double(usage.values.reduce(0, +))
    }

    private struct DirectedEdge: Hashable {
        let from: String
        let to: String
        var reversed: Self { Self(from: to, to: from) }

        static func along(_ path: GraphRoutePlanner.Path) -> [Self] {
            zip(path.nodeIDs, path.nodeIDs.dropFirst()).map { Self(from: $0, to: $1) }
        }
    }

    private struct SetecFixture {
        let graph: SetecRoutingGraph
        let linkedNodes: Set<GraphRoutePlanner.NodeID>
        let planner: GraphRoutePlanner
        let booths: [EventBooth]

        init() throws {
            graph = try SetecRoutingGraphLoader.loadBundled()
            linkedNodes = Set(graph.nodeByUnitID.values)
            booths = EventBooth.bundled.sorted { $0.code < $1.code }
            let halls = Dictionary(grouping: booths, by: \.hall).mapValues { $0.map(\.unitID) }
            planner = GraphRoutePlanner(graph: graph, boothUnitsByHall: halls)
        }

        @discardableResult
        func checkedPlan(from start: EventBooth, to end: EventBooth) throws -> GraphRoutePlanner.Plan {
            let pair = "\(start.code) → \(end.code)"
            let startNode = try #require(graph.nodeByUnitID[start.unitID], "\(pair)")
            let endNode = try #require(graph.nodeByUnitID[end.unitID], "\(pair)")
            let plan = try #require(planner.plan(from: start.unitID, to: end.unitID), "\(pair)")
            #expect(plan.path.nodeIDs.first == startNode, "\(pair)")
            #expect(plan.path.nodeIDs.last == endNode, "\(pair)")
            #expect(plan.path.coordinates.first == graph.nodes[startNode], "\(pair)")
            #expect(plan.path.coordinates.last == graph.nodes[endNode], "\(pair)")
            #expect(plan.path.lengthMeters <= planner.configuration.maximumLength(shortest: plan.shortest.lengthMeters), "\(pair)")
            #expect(!plan.usedLinkedNodeFallback, "\(pair)")
            #expect(!passesLinkedNode(plan.path), "\(pair)")
            #expect(!passesLinkedNode(plan.shortest), "\(pair)")
            return plan
        }

        func passesLinkedNode(_ path: GraphRoutePlanner.Path) -> Bool {
            !linkedNodes.isDisjoint(with: path.nodeIDs.dropFirst().dropLast())
        }

        func samplePairs(count: Int) throws -> [(EventBooth, EventBooth)] {
            let games = booths.filter { $0.gameID != nil }
            try #require(games.count == 99)
            var seed: UInt64 = 1
            func nextIndex(upperBound: Int) -> Int {
                seed = seed &* 6_364_136_223_846_793_005 &+ 1
                return Int((seed >> 32) % UInt64(upperBound))
            }
            return (0..<count).map { _ in
                let start = nextIndex(upperBound: games.count)
                let other = nextIndex(upperBound: games.count - 1)
                let end = other >= start ? other + 1 : other
                return (games[start], games[end])
            }
        }
    }

    private struct LinkedShortcut {
        let start = UUID()
        let end = UUID()
        let shortcut = UUID()
        let isolated = UUID()
        let adjacentBooth = UUID()
        let planner: GraphRoutePlanner

        init() {
            func coordinate(_ x: Double, _ y: Double) -> IndoorMapCoordinate {
                IndoorMapCoordinate(latitude: y / 111_320, longitude: x / 111_320)
            }
            let nodes = [
                "start": coordinate(-6, 0), "left": coordinate(-5, 0), "upperLeft": coordinate(-5, 10),
                "upperRight": coordinate(5, 10), "right": coordinate(5, 0), "end": coordinate(6, 0),
                "shortcut": coordinate(0, 0), "isolated": coordinate(0, -1), "adjacent": coordinate(-5, 11),
            ]
            let edges = [
                ("start", "left"), ("left", "upperLeft"), ("upperLeft", "upperRight"),
                ("upperRight", "right"), ("right", "end"), ("left", "shortcut"), ("shortcut", "right"),
                ("shortcut", "isolated"), ("upperLeft", "adjacent"),
            ].map { SetecRoutingGraph.Edge(from: $0, to: $1, coordinates: [nodes[$0]!, nodes[$1]!]) }
            let graph = SetecRoutingGraph(nodes: nodes, edges: edges, nodeByUnitID: [
                start: "start", end: "end", shortcut: "shortcut", isolated: "isolated", adjacentBooth: "adjacent",
            ])
            planner = GraphRoutePlanner(graph: graph, boothUnitsByHall: [.first: [start, end, adjacentBooth]])
        }
    }

    private struct SquareRing {
        let planner: GraphRoutePlanner
        let start: UUID
        let end: UUID
        let clockwiseBooth: UUID
        let counterclockwiseBooths: [UUID]
        let bend: IndoorMapCoordinate

        init(scale: Double) {
            func coordinate(_ x: Double, _ y: Double) -> IndoorMapCoordinate {
                IndoorMapCoordinate(latitude: y * scale / 111_320, longitude: x * scale / 111_320)
            }
            let nodes = [
                "nw": coordinate(-10, 10), "ne": coordinate(10, 10), "east": coordinate(10, 0),
                "se": coordinate(10, -10), "sw": coordinate(-10, -10), "west": coordinate(-10, 0),
                "a": coordinate(-11, 11), "b": coordinate(11, 0), "c": coordinate(11, 11),
                "d": coordinate(11, -11), "e": coordinate(-11, -11), "f": coordinate(-11, 0),
            ]
            let bend = coordinate(-10.25, 10.8)
            self.bend = bend
            let edges = [
                ("nw", "ne"), ("ne", "east"), ("east", "se"), ("se", "sw"), ("sw", "west"), ("west", "nw"),
                ("a", "nw"), ("b", "east"), ("c", "ne"), ("d", "se"), ("e", "sw"), ("f", "west"),
            ].map { from, to in
                var coordinates = [nodes[from]!, nodes[to]!]
                if from == "a" { coordinates.insert(bend, at: 1) }
                return SetecRoutingGraph.Edge(from: from, to: to, coordinates: coordinates)
            }
            let units = (0..<6).map { _ in UUID() }
            start = units[0]
            end = units[1]
            clockwiseBooth = units[2]
            counterclockwiseBooths = [units[5], units[4], units[3]]
            let links = Dictionary(uniqueKeysWithValues: zip(units, ["a", "b", "c", "d", "e", "f"]))
            let graph = SetecRoutingGraph(nodes: nodes, edges: edges, nodeByUnitID: links)
            planner = GraphRoutePlanner(graph: graph, boothUnitsByHall: [.first: units])
        }
    }
}
