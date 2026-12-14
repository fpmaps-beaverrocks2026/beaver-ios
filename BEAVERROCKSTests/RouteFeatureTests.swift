import ComposableArchitecture
import Foundation
import Testing
@testable import BEAVERROCKS

/// `RouteFeature`: 출발 위치 정하기, 추천, 안내, 도착.
@MainActor
@Suite("길안내")
struct RouteFeatureTests {
    let games = Catalog.bundled.games

    @Test func 도착_부스로_열면_카메라부터_열고_간판으로_찾은_부스를_출발로_쓴다() async {
        let destination = games[10]
        let start = games[3]
        let store = TestStore(initialState: RouteFeature.State(destination: destination)) { RouteFeature() }
        #expect(store.state.phase == .locating)
        #expect(store.state.locate?.purpose == .routeStart)

        await store.send(\.locate.delegate.startLocated, start) {
            $0.locate = nil
            $0.start = start
        }
        #expect(store.state.phase == .guiding)
        #expect(store.state.path?.passing.count == 6)
        #expect(store.state.passingGames.map(\.no) == Array(start.no + 1 ..< destination.no))
    }

    @Test func 같은_전시관_안내에는_다른_전시관의_경유_부스를_그리지_않는다() throws {
        let start = try #require(games.booth(7))
        let destination = try #require(games.booth(13))
        var state = RouteFeature.State(start: start)
        state.destination = destination

        #expect(state.path?.passing == [8, 9, 10, 11, 12])
        let waypoints = [try #require(games.booth(8)?.mapUnitID), try #require(games.booth(12)?.mapUnitID)]
        #expect(state.mapWaypointUnitIDs == waypoints)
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
