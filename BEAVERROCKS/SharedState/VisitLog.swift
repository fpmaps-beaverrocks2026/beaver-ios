import ComposableArchitecture
import Foundation

/// 방문 기록: 게임 번호 → 처음 방문(인식)한 시각.
/// 상세의 「방문했어요」나 길찾기의 도착 버튼으로 남기고, 앱을 다시 켜도 유지된다(`@Shared(.visitLog)`).
nonisolated struct VisitLog: Equatable, Sendable {
    /// 게임 번호 → 처음 방문한 시각.
    private(set) var visits: [Int: Date] = [:]

    /// 방문한 부스인지.
    func isVisited(_ game: CatalogGame) -> Bool {
        visits[game.no] != nil
    }

    /// 처음 방문한 시각 (방문 전이면 nil).
    func visitDate(of game: CatalogGame) -> Date? {
        visits[game.no]
    }

    /// 방문한 게임, 최근 방문 순.
    func visitedGames(in catalog: Catalog) -> [VisitedGame] {
        catalog.games
            .compactMap { game in visits[game.no].map { VisitedGame(game: game, date: $0) } }
            .sorted { $0.date > $1.date }
    }

    /// 몇 번째로 방문한 부스인지 (1부터).
    func visitOrder(of game: CatalogGame) -> Int? {
        guard let date = visits[game.no] else { return nil }
        return visits.values.filter { $0 <= date }.count
    }

    /// 방문을 기록한다. 처음 방문이면 true (이미 방문한 부스는 처음 시각을 유지한다).
    @discardableResult
    mutating func markVisited(_ game: CatalogGame, at date: Date) -> Bool {
        guard visits[game.no] == nil else { return false }
        visits[game.no] = date
        return true
    }

    /// 방문 기록을 지운다. 방문한 부스였으면 true.
    @discardableResult
    mutating func unmarkVisited(_ game: CatalogGame) -> Bool {
        visits.removeValue(forKey: game.no) != nil
    }
}

/// 방문한 게임 하나와 처음 방문한 시각.
nonisolated struct VisitedGame: Equatable, Sendable, Identifiable {
    let game: CatalogGame
    let date: Date
    var id: Int { game.no }
}

/// 방문 기록을 `UserDefaults`에 저장하는 공유 키.
/// TitleScanner와 같은 키(`visits.v1`)와 형식(`[Int: Date]` JSON)을 써서 기존 기록을 그대로 읽는다.
/// 저장소는 TCA `defaultAppStorage` 의존성을 따르므로 테스트에서는 임시 저장소를 쓴다.
nonisolated struct VisitLogKey: SharedKey {
    /// 저장 키. 저장 형식이 바뀌면 버전을 올린다.
    static let storageKey = "visits.v1"

    private let store: UncheckedSendable<UserDefaults>

    init() {
        @Dependency(\.defaultAppStorage) var store
        self.store = UncheckedSendable(store)
    }

    /// 같은 저장소의 같은 키는 하나의 공유 값으로 묶는다.
    var id: ID { ID(store: ObjectIdentifier(store.wrappedValue)) }

    struct ID: Hashable {
        let store: ObjectIdentifier
    }

    func load(context: LoadContext<VisitLog>, continuation: LoadContinuation<VisitLog>) {
        guard let data = store.wrappedValue.data(forKey: Self.storageKey),
              let visits = try? JSONDecoder().decode([Int: Date].self, from: data)
        else {
            continuation.resumeReturningInitialValue()
            return
        }
        var log = VisitLog()
        for (number, date) in visits {
            log.restore(number: number, date: date)
        }
        continuation.resume(returning: log)
    }

    /// 이 앱만 쓰는 키라 바깥 변경을 구독하지 않는다.
    func subscribe(context: LoadContext<VisitLog>, subscriber: SharedSubscriber<VisitLog>) -> SharedSubscription {
        SharedSubscription {}
    }

    func save(_ value: VisitLog, context: SaveContext, continuation: SaveContinuation) {
        if let data = try? JSONEncoder().encode(value.visits) {
            store.wrappedValue.set(data, forKey: Self.storageKey)
        }
        continuation.resume()
    }
}

extension VisitLog {
    /// 저장된 값을 되살린다 (`VisitLogKey` 전용).
    nonisolated fileprivate mutating func restore(number: Int, date: Date) {
        visits[number] = date
    }
}

extension SharedKey where Self == VisitLogKey.Default {
    /// 앱 전체가 공유하는 방문 기록.
    static var visitLog: Self {
        Self[VisitLogKey(), default: VisitLog()]
    }
}
