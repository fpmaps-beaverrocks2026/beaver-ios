import ComposableArchitecture
import Foundation
import IndoorMapComponents
import Testing
@testable import BEAVERROCKS

/// `RouteFeature`: 출발 위치 정하기, 추천, 안내, 도착.
@MainActor
@Suite("길안내")
struct RouteFeatureTests {
    let games = Catalog.bundled.games

    @Test func 간판으로_찾은_부스에서_다른_전시관까지_통로_경로를_그린다() async throws {
        let start = try #require(games.first { $0.eventBooth?.hall == .first })
        let destination = try #require(games.last { $0.eventBooth?.hall == .second })
        let route = BoothRoutingClient.liveValue.route(start, destination)
        let store = TestStore(initialState: RouteFeature.State(destination: destination)) { RouteFeature() } withDependencies: {
            $0.boothRoutingClient = .liveValue
        }
        #expect(store.state.phase == .locating)
        #expect(store.state.locate?.purpose == .routeStart)

        await store.send(\.locate.delegate.startLocated, start) {
            $0.locate = nil
            $0.start = start
            $0.routing = route
        }
        #expect(store.state.phase == .guiding)
        let coordinates = try #require(store.state.routeCoordinates)
        let graph = try SetecRoutingGraphLoader.loadBundled()
        let startUnit = try #require(start.mapUnitID)
        let endUnit = try #require(destination.mapUnitID)
        #expect(coordinates.count > 2)
        #expect(coordinates.first == graph.nodeByUnitID[startUnit].flatMap { graph.nodes[$0] })
        #expect(coordinates.last == graph.nodeByUnitID[endUnit].flatMap { graph.nodes[$0] })
        #expect(!store.state.passingGames.contains(start))
        #expect(!store.state.passingGames.contains(destination))
        #expect(store.state.mapWaypointUnitIDs == store.state.passingGames.compactMap(\.mapUnitID))

        await store.send(.relocateButtonTapped) {
            $0.locate = ScanFeature.State(purpose: .routeStart)
        }
        await store.send(.startPicked(destination)) {
            $0.locate = nil
            $0.start = destination
            $0.destination = nil
            $0.routing = nil
        }
        #expect(store.state.phase == .nearby)
        #expect(store.state.routeCoordinates == nil)
    }

    @Test func 통로_링크가_없으면_같은_전시관의_번호순_경유_부스로_폴백한다() async throws {
        var start = try #require(games.booth(7))
        start.unitId = "00000000-0000-0000-0000-000000000001"
        let destination = try #require(games.booth(13))
        let store = TestStore(initialState: RouteFeature.State(destination: destination)) { RouteFeature() } withDependencies: {
            $0.boothRoutingClient = .liveValue
        }
        await store.send(.startPicked(start)) {
            $0.locate = nil
            $0.start = start
            $0.routing = .fallback(.missingLink)
        }

        #expect(store.state.routeCoordinates == nil)
        #expect(store.state.passingGames.map(\.no) == [8, 9, 10, 11, 12])
        let waypoints = [try #require(games.booth(8)?.mapUnitID), try #require(games.booth(12)?.mapUnitID)]
        #expect(store.state.mapWaypointUnitIDs == waypoints)
    }

    @Test func 출발이_도착과_같으면_근처_부스를_추천하고_고른_부스로_안내한다() async throws {
        let destination = games[10]
        let store = TestStore(initialState: RouteFeature.State(destination: destination)) { RouteFeature() }
        await store.send(.pickStartManuallyButtonTapped) {
            $0.isStartPickerPresented = true
        }
        await store.send(.startPicked(destination)) {
            $0.isStartPickerPresented = false
            $0.locate = nil
            $0.start = destination
            $0.destination = nil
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
        let store = TestStore(initialState: RouteFeature.State(destination: games[0])) { RouteFeature() }
        await store.send(.locate(.dismiss)) {
            $0.locate = nil
        }
        await store.receive(\.delegate.close)
    }

    @Test func 추천은_방향대로_다음_부스를_주고_간_부스는_빼고_10개를_보여준다() async {
        let start = games[5]
        var state = RouteFeature.State(start: start)
        state.$visitLog.withLock { _ = $0.markVisited(games[6], at: Date(timeIntervalSince1970: 0)) }
        let store = TestStore(initialState: state) { RouteFeature() }

        #expect(store.state.recommendations.first?.no == games[7].no)
        #expect(!store.state.recommendations.contains(games[6]))
        #expect(store.state.recommendations.count == 10)

        await store.send(.binding(.set(\.direction, .counterclockwise))) {
            $0.direction = .counterclockwise
        }
        #expect(store.state.recommendations.first?.no == games[4].no)
    }
}
