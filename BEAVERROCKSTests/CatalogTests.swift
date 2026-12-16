import Foundation
import Testing
@testable import BEAVERROCKS

/// `Catalog`: 번들 카탈로그 읽기와 지도 자리(unitId) 유무.
@Suite("카탈로그")
struct CatalogTests {
    @Test func 번들_카탈로그는_배치도의_게임_100개를_번호순으로_담는다() {
        let games = Catalog.bundled.games
        #expect(games.count == 100)
        #expect(games.map(\.no) == games.map(\.no).sorted())
        #expect(Set(games.map(\.no)).count == games.count)
        #expect(games.allSatisfy { $0.eventBooth != nil })
        #expect(games[0].booth == "01")
    }

    @Test func unitId_키가_없으면_nil로_읽고_있으면_그_값을_읽는다() throws {
        let base = """
        {"no": 7, "titleKo": "제목", "titleEn": "Title", "teamKo": "팀", "teamEn": "Team",
         "country": "한국", "platform": "PC", "genres": [], "coreKo": "", "descKo": "",
         "youtubeId": null, "childFriendly": true, "art": "art-007.jpg", "aliases": []
        """
        let withoutUnit = try JSONDecoder().decode(CatalogGame.self, from: Data((base + "}").utf8))
        #expect(withoutUnit.unitId == nil)
        let withUnit = try JSONDecoder().decode(CatalogGame.self, from: Data((base + #", "unitId": "abc"}"#).utf8))
        #expect(withUnit.unitId == "abc")
    }

    @Test func 숫자가_섞인_팀_이름과_현장_별칭으로도_검색된다() {
        let games = Catalog.bundled.games
        #expect(games.searched("1") == [games[0]])
        #expect(games.searched("508").map(\.no) == [41])

        let aliased = CatalogGame(
            no: 1, titleKo: "원래 제목", titleEn: "Original",
            teamKo: "팀", teamEn: "Team", country: "한국", platform: "PC",
            genres: [], coreKo: "", descKo: "", youtubeId: nil,
            childFriendly: true, art: "art-001.jpg", aliases: ["현장약칭"]
        )
        #expect([aliased].searched("현장약칭") == [aliased])
    }
}
