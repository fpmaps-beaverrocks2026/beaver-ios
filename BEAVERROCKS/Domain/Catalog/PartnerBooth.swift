import Foundation

/// 배치도의 파트너 · 스페셜 · 기타 부스(P, S, O 번호). 게임 카탈로그에는 없지만 평론을 남기고 검색할 수 있다.
///
/// 이름이 같은 이웃 칸(P001–P002 「아하오호」처럼)은 부스 하나로 묶는다.
/// 평론은 게임 번호(`gameNo`)로 저장하므로 겹치지 않는 고정 번호를 붙인다:
/// P는 1000, S는 2000, O는 3000에 묶음의 첫 칸 번호를 더한다 (P001 → 1001, S002 → 2002).
/// 이미 저장된 평론이 다른 부스로 옮겨 가지 않게, 한 번 붙인 번호는 바꾸지 않는다.
nonisolated enum PartnerBooth {
    /// 파트너 부스 번호는 이 값 이상이다. 게임 번호(1~106)와 겹치지 않는다.
    static let firstNumber = 1000

    /// 파트너 부스 칩과 목록에 쓰는 이름.
    static let categoryTitle = "파트너 부스"

    private static let numberBase: [Character: Int] = ["P": 1000, "S": 2000, "O": 3000]

    /// 파트너 부스 묶음 하나.
    struct Group: Sendable {
        let game: CatalogGame
        let booths: [EventBooth]

        /// 「P001」 또는 「P001~P002」.
        var codeText: String {
            guard let first = booths.first?.code, let last = booths.last?.code, first != last else {
                return booths.first?.code ?? ""
            }
            return "\(first)~\(last)"
        }
    }

    /// 배치도에서 만든 파트너 부스 묶음 (첫 칸 번호 순).
    static let groups: [Group] = makeGroups(from: EventBooth.bundled)

    /// 평론 · 검색에 쓰는 파트너 부스 목록.
    static let games: [CatalogGame] = groups.map(\.game)

    private static let groupsByNumber = Dictionary(uniqueKeysWithValues: groups.map { ($0.game.no, $0) })
    private static let numbersByCode = Dictionary(uniqueKeysWithValues: groups.flatMap { group in
        group.booths.map { ($0.code, group.game.no) }
    })

    /// 이 번호의 파트너 부스 묶음.
    static func group(_ number: Int) -> Group? { groupsByNumber[number] }

    /// 배치도 칸 번호(P003 등)에 해당하는 파트너 부스.
    static func game(forCode code: String) -> CatalogGame? {
        numbersByCode[code].flatMap { groupsByNumber[$0]?.game }
    }

    /// P · S · O 칸을 이름이 같은 이웃끼리 묶어 부스로 만든다.
    static func makeGroups(from booths: [EventBooth]) -> [Group] {
        let partnerBooths = booths
            .filter { $0.gameID == nil && $0.code.first.flatMap { numberBase[$0] } != nil }
            .sorted { $0.code.localizedStandardCompare($1.code) == .orderedAscending }

        var runs: [[EventBooth]] = []
        for booth in partnerBooths {
            if let last = runs.last?.last,
               last.code.first == booth.code.first,
               last.title == booth.title,
               last.subtitle == booth.subtitle,
               let lastNumber = Int(last.code.dropFirst()), let number = Int(booth.code.dropFirst()),
               number == lastNumber + 1 {
                runs[runs.count - 1].append(booth)
            } else {
                runs.append([booth])
            }
        }

        return runs.compactMap { run in
            guard let first = run.first,
                  let prefix = first.code.first, let base = numberBase[prefix],
                  let number = Int(first.code.dropFirst())
            else { return nil }
            let codes = run.map(\.code)
            let shortCodes = run.compactMap { booth in Int(booth.code.dropFirst()).map { "\(prefix)\($0)" } }
            let game = CatalogGame(
                no: base + number,
                titleKo: first.title,
                titleEn: first.title,
                teamKo: first.title,
                teamEn: first.title,
                country: "",
                platform: "",
                genres: [],
                coreKo: first.subtitle ?? categoryTitle,
                descKo: "",
                youtubeId: nil,
                childFriendly: true,
                art: "",
                aliases: codes + shortCodes,
                unitId: first.unitID.uuidString
            )
            return Group(game: game, booths: run)
        }
    }
}

extension Catalog {
    /// 평론을 남기고 검색할 수 있는 모든 부스: 게임 부스 다음에 파트너 부스.
    nonisolated static let reviewableGames: [CatalogGame] = bundled.games + PartnerBooth.games

    /// 게임 번호로 게임 부스나 파트너 부스를 찾는다 (평론의 `gameNo` 등).
    nonisolated static func game(_ number: Int) -> CatalogGame? {
        number >= PartnerBooth.firstNumber ? PartnerBooth.group(number)?.game : bundled.games.booth(number)
    }
}

extension CatalogGame {
    /// 게임 카탈로그 밖의 파트너 · 스페셜 · 기타 부스인지.
    nonisolated var isPartnerBooth: Bool { no >= PartnerBooth.firstNumber }
}
