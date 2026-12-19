import ComposableArchitecture
import Foundation
import Testing
@testable import BEAVERROCKS

/// `VisitLog`·`VisitLogKey`: 첫 방문 시각 유지, 저장 후 다시 읽기, 방문 순서, 기존 저장 형식.
@MainActor
@Suite("방문 기록")
struct VisitLogTests {
    @Test func 처음_방문만_기록하고_다시_열어도_방문_시각을_복원한다() throws {
        let defaults = try #require(UserDefaults(suiteName: "VisitLogTests.\(UUID().uuidString)"))
        let game = try #require(Catalog.bundled.games.first { $0.no == 25 })
        let firstVisit = Date(timeIntervalSinceReferenceDate: 10_000)

        try withDependencies {
            $0.defaultAppStorage = defaults
        } operation: {
            @Shared(.visitLog) var log
            #expect(!log.isVisited(game))
            #expect($log.withLock { $0.markVisited(game, at: firstVisit) } == true)
            #expect(log.isVisited(game))
            #expect(log.visitDate(of: game) == firstVisit)

            // 이미 방문한 부스는 false를 돌려주고 처음 방문 시각을 유지한다.
            #expect($log.withLock { $0.markVisited(game, at: firstVisit.addingTimeInterval(120)) } == false)
            #expect(log.visitDate(of: game) == firstVisit)

            // 저장소에 남은 값을 새로 읽어도 같다.
            let data = try #require(defaults.data(forKey: VisitLogKey.storageKey))
            let saved = try JSONDecoder().decode([Int: Date].self, from: data)
            #expect(saved == [25: firstVisit])
        }
    }

    @Test func TitleScanner가_저장한_기록을_그대로_읽는다() throws {
        let defaults = try #require(UserDefaults(suiteName: "VisitLogTests.\(UUID().uuidString)"))
        let date = Date(timeIntervalSinceReferenceDate: 30_000)
        defaults.set(try JSONEncoder().encode([7: date]), forKey: "visits.v1")
        let game = try #require(Catalog.bundled.games.first { $0.no == 7 })

        withDependencies {
            $0.defaultAppStorage = defaults
        } operation: {
            @Shared(.visitLog) var log
            #expect(log.visitDate(of: game) == date)
        }
    }

    @Test func 방문한_순서와_최근_방문순_목록을_계산한다() throws {
        let games = Catalog.bundled.games
        let g25 = try #require(games.first { $0.no == 25 })
        let g9 = try #require(games.first { $0.no == 9 })
        let g98 = try #require(games.first { $0.no == 98 })
        let unvisited = try #require(games.first { $0.no == 1 })
        let t0 = Date(timeIntervalSinceReferenceDate: 20_000)

        var log = VisitLog()
        log.markVisited(g25, at: t0)
        log.markVisited(g9, at: t0.addingTimeInterval(10))
        log.markVisited(g98, at: t0.addingTimeInterval(20))

        #expect(log.visitOrder(of: g25) == 1)
        #expect(log.visitOrder(of: g9) == 2)
        #expect(log.visitOrder(of: g98) == 3)
        #expect(log.visitOrder(of: unvisited) == nil)
        #expect(log.visitedGames(in: .bundled).map(\.game.no) == [98, 9, 25])
    }
}
