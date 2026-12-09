import Foundation
import Testing
@testable import BEAVERROCKS

/// `BoothSearch`와 `RecentSearches`: 번호 · 제목 · 팀 · 장르 · 초성 · 같은 말 검색과 순서.
@Suite("부스 검색")
struct BoothSearchTests {
    let games = Catalog.bundled.games

    @Test func 부스_번호는_그_부스_하나만_찾는다() {
        let game = games[4]
        #expect(BoothSearch.games(matching: "\(game.no)", in: games) == [game])
        #expect(BoothSearch.games(matching: " \(game.booth) ", in: games) == [game])
    }

    @Test func 제목은_띄어쓰기와_대소문자를_무시하고_제목이_맞는_부스를_앞에_둔다() throws {
        let game = try #require(games.first { $0.titleKo.contains(" ") })
        let squashed = game.titleKo.replacingOccurrences(of: " ", with: "")
        #expect(BoothSearch.games(matching: squashed, in: games).first == game)
        #expect(BoothSearch.games(matching: game.titleEn.uppercased(), in: games).first == game)
    }

    @Test func 초성만_입력하면_첫소리로_찾는다() throws {
        let game = try #require(games.first { $0.titleKo == "경계의 전당포" })
        #expect(BoothSearch.initials("경계의 전당포") == "ㄱㄱㅇ ㅈㄷㅍ")
        #expect(BoothSearch.games(matching: "ㄱㄱㅇㅈㄷㅍ", in: games).first == game)
    }

    @Test func 다르게_적힌_장르를_같은_말로_본다() {
        let adventure = BoothSearch.games(matching: "어드벤쳐", in: games)
        #expect(adventure == BoothSearch.games(matching: "어드벤처", in: games))
        #expect(adventure.count >= 20)
        #expect(Set(BoothSearch.games(matching: "비주얼 노벨", in: games))
            == Set(BoothSearch.games(matching: "비쥬얼노벨", in: games)))
        #expect(!BoothSearch.games(matching: "공포", in: games).isEmpty)
    }

    @Test func 추천_검색어는_앞부분이_맞는_것부터_겹치지_않게_돌려준다() {
        let suggestions = BoothSearch.suggestions(for: "어드", in: games)
        #expect(!suggestions.isEmpty)
        #expect(suggestions.count <= 8)
        #expect(Set(suggestions).count == suggestions.count)
        #expect(BoothSearch.normalized(suggestions[0]).hasPrefix("어드"))
        #expect(BoothSearch.suggestions(for: "  ", in: games).isEmpty)
    }

    @Test func 없는_검색어는_빈_결과다() {
        #expect(BoothSearch.games(matching: "zzzz없는게임", in: games).isEmpty)
    }

    @Test func 최근_검색어는_같은_말을_하나만_남기고_10개까지_맨_앞에_넣는다() {
        var list = ["퍼즐", "호러"]
        list = RecentSearches.adding(" 호 러 ", to: list)
        #expect(list == ["호 러", "퍼즐"])
        list = (0..<20).reduce(list) { RecentSearches.adding("검색\($1)", to: $0) }
        #expect(list.count == RecentSearches.limit)
        #expect(list.first == "검색19")
    }
}
