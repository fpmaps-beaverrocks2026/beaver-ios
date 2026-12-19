import ComposableArchitecture
import Foundation
import Testing
@testable import BEAVERROCKS
@testable import IndoorMapComponents

/// `RouteFeature`: 출발 위치 정하기, 추천, 안내, 도착.
@MainActor
@Suite("길안내")
struct RouteFeatureTests {
    let games = Catalog.bundled.games

    @Test func 간판으로_찾은_부스에서_다른_전시관까지_통로_경로를_그린다() async throws {
        let start = try #require(games.first { $0.eventBooth?.hall == .first })
        let destination = try #require(games.last { $0.eventBooth?.hall == .second })
        let route = BoothRoutingClient.liveValue.route(start, destination)
        let store = TestStore(initialState: RouteFeature.State(destination: destination, entry: .boothDetail)) { RouteFeature() } withDependencies: {
            $0.boothRoutingClient = .liveValue
        }
        #expect(store.state.phase == .locating)
        #expect(store.state.locate?.purpose == .routeStart(.boothDetail))

        await store.send(\.locate.delegate.startLocated, start) {
            $0.locate = nil
            $0.start = start
            $0.startType = .scan
            $0.routing = route
        }
        #expect(store.state.phase == .guiding)
        let mapRoute = mapRoute(for: store.state)
        let startCenter = IndoorMapCoordinate(latitude: 37.495, longitude: 127.070)
        let destinationCenter = IndoorMapCoordinate(latitude: 37.496, longitude: 127.071)
        let path = try #require(mapRoute.drawingPath(from: startCenter, to: destinationCenter))
        let graph = try SetecRoutingGraphLoader.loadBundled()
        let startUnit = try #require(start.mapUnitID)
        let endUnit = try #require(destination.mapUnitID)
        #expect(path.points.count > 2)
        #expect(path.points == store.state.routeCoordinates)
        #expect(path.points.first == graph.nodeByUnitID[startUnit].flatMap { graph.nodes[$0] })
        #expect(path.points.last == graph.nodeByUnitID[endUnit].flatMap { graph.nodes[$0] })
        let linkedCoordinates = Set(graph.nodeByUnitID.values.compactMap { graph.nodes[$0] })
        #expect(linkedCoordinates.isDisjoint(with: path.points.dropFirst().dropLast()))

        await store.send(.relocateButtonTapped) {
            $0.locate = ScanFeature.State(purpose: .routeStart(.boothDetail))
        }
        let nearby = Array(BoothRoutingClient.liveValue.nearbyBooths(destination).prefix(10))
        await store.send(.startPicked(destination)) {
            $0.locate = nil
            $0.start = destination
            $0.startType = .list
            $0.destination = nil
            $0.routing = nil
            $0.recommendations = nearby
        }
        #expect(store.state.phase == .nearby)
        #expect(store.state.routeCoordinates == nil)
    }

    @Test func 통로_링크가_없으면_출발과_도착만_직선으로_잇는다() async throws {
        var start = try #require(games.booth(7))
        // IMDF에는 있고 통로 그래프에는 링크가 없는 공간.
        start.unitId = "9277c3ca-42d9-4c93-8b4e-7d6d65063dbe"
        let destination = try #require(games.booth(13))
        let store = TestStore(initialState: RouteFeature.State(destination: destination, entry: .boothDetail)) { RouteFeature() } withDependencies: {
            $0.boothRoutingClient = .liveValue
        }
        await store.send(.startPicked(start)) {
            $0.locate = nil
            $0.start = start
            $0.startType = .list
            $0.routing = .fallback(.missingLink)
        }

        #expect(store.state.routeCoordinates == nil)
        let startCenter = IndoorMapCoordinate(latitude: 37.495, longitude: 127.070)
        let destinationCenter = IndoorMapCoordinate(latitude: 37.496, longitude: 127.071)
        let path = try #require(mapRoute(for: store.state).drawingPath(from: startCenter, to: destinationCenter))
        #expect(path.points == [startCenter, destinationCenter])
    }

    @Test func 지도에_도착_위치가_없는_게임은_경로선을_그리지_않는다() async throws {
        let start = try #require(games.booth(7))
        // 배치도에 없는 게임 (카탈로그의 모든 게임에는 부스가 있다).
        let destination = try JSONDecoder().decode(CatalogGame.self, from: Data("""
        {"no": 999, "titleKo": "배치도 밖 게임", "titleEn": "Unplaced", "teamKo": "팀", "teamEn": "Team",
         "country": "", "platform": "", "genres": [], "coreKo": "", "descKo": "",
         "youtubeId": null, "childFriendly": false, "art": "", "aliases": []}
        """.utf8))
        let store = TestStore(initialState: RouteFeature.State(destination: destination, entry: .boothDetail)) { RouteFeature() } withDependencies: {
            $0.boothRoutingClient = .liveValue
        }
        await store.send(.startPicked(start)) {
            $0.locate = nil
            $0.start = start
            $0.startType = .list
            $0.routing = .fallback(.missingLink)
        }

        let mapRoute = mapRoute(for: store.state)
        #expect(mapRoute.destinationUnitID == nil)
        let startCenter = IndoorMapCoordinate(latitude: 37.495, longitude: 127.070)
        #expect(mapRoute.drawingPath(from: startCenter, to: nil) == nil)
    }

    @Test func 출발이_도착과_같으면_근처_부스를_추천하고_고른_부스로_안내한다() async throws {
        let destination = games[10]
        let store = TestStore(initialState: RouteFeature.State(destination: destination, entry: .boothDetail)) { RouteFeature() }
        await store.send(.pickStartManuallyButtonTapped) {
            $0.isStartPickerPresented = true
        }
        let nearby = Array(BoothRoutingClient.testValue.nearbyBooths(destination).prefix(10))
        await store.send(.startPicked(destination)) {
            $0.isStartPickerPresented = false
            $0.locate = nil
            $0.start = destination
            $0.startType = .list
            $0.destination = nil
            $0.recommendations = nearby
        }
        #expect(store.state.phase == .nearby)
        let recommendation = try #require(store.state.recommendations.first)
        await store.send(\.recommendationTapped, recommendation) {
            $0.destination = recommendation
            $0.routing = .fallback(.graphUnavailable)
        }
        #expect(store.state.phase == .guiding)
        #expect(store.state.start == destination)
    }

    @Test func 출발을_정하지_않고_카메라를_닫으면_길안내도_닫는다() async {
        let store = TestStore(initialState: RouteFeature.State(destination: games[0], entry: .boothDetail)) { RouteFeature() }
        await store.send(.locate(.dismiss)) {
            $0.locate = nil
        }
        await store.receive(\.delegate.close)
    }

    @Test func 같은_전시관에서_반시계_흐름_비용이_낮은_부스를_최대_10개_추천한다() async throws {
        let start = try #require(games.booth(9))
        let store = TestStore(initialState: RouteFeature.State(destination: start, entry: .boothDetail)) { RouteFeature() } withDependencies: {
            $0.boothRoutingClient = .liveValue
        }
        store.exhaustivity = .off
        await store.send(.startPicked(start))

        let recommendations = store.state.recommendations
        #expect(recommendations.count == 10)
        #expect(recommendations.allSatisfy { $0.eventBooth?.hall == .second })
        #expect(!recommendations.contains { $0.no == start.no })
        // R003·Y037 순서는 순수 최단거리로 정렬하면 바뀐다.
        #expect(recommendations.prefix(3).map(\.displayBooth) == ["R002", "R003", "Y037"])
    }

    @Test func 방문한_부스는_추천에_남기고_미방문_부스_뒤에_둔다() async throws {
        let start = try #require(games.booth(7))
        let ranked = try [79, 102, 8, 103].map { try #require(games.booth($0)) }
        let (visited, fresh) = ([ranked[0], ranked[2]], [ranked[1], ranked[3]])
        let state = RouteFeature.State(destination: start, entry: .boothDetail)
        state.$visitLog.withLock { log in
            for game in visited { _ = log.markVisited(game, at: Date(timeIntervalSince1970: 0)) }
        }
        let store = TestStore(initialState: state) { RouteFeature() } withDependencies: {
            $0.boothRoutingClient.nearbyBooths = { _ in ranked }
        }
        await store.send(.startPicked(start)) {
            $0.locate = nil
            $0.start = start
            $0.startType = .list
            $0.destination = nil
            $0.recommendations = fresh + visited
        }
    }

    @Test func 출발_링크가_없으면_같은_전시관의_시계_방향_번호순으로_추천한다() async throws {
        var start = try #require(games.booth(7))
        start.unitId = "00000000-0000-0000-0000-000000000001"
        let expected = try [8, 12, 13, 14, 15, 16, 18, 19, 20, 21].map { try #require(games.booth($0)) }
        #expect(Array(BoothRoutingClient.testValue.nearbyBooths(start).prefix(10)) == expected)
        let store = TestStore(initialState: RouteFeature.State(destination: start, entry: .boothDetail)) { RouteFeature() } withDependencies: {
            $0.boothRoutingClient = .liveValue
        }
        await store.send(.startPicked(start)) {
            $0.locate = nil
            $0.start = start
            $0.startType = .list
            $0.destination = nil
            $0.recommendations = expected
        }
    }

    private func mapRoute(for state: RouteFeature.State) -> IndoorMapRoute {
        IndoorMapRoute(startUnitID: state.start?.mapUnitID, destinationUnitID: state.destination?.mapUnitID,
                       polyline: state.routeCoordinates, startLabel: "출발",
                       lineColor: .red, startColor: .green, destinationColor: .blue)
    }
}
