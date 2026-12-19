import CoreGraphics
import Foundation
import Testing
@testable import BEAVERROCKS

/// OCR이 읽었다고 가정한 줄들. 실제 평가에서 나온 오인식 사례를 그대로 옮겼다.
private func lines(_ texts: String...) -> [OCRLine] {
    texts.enumerated().map { index, text in
        OCRLine(candidates: [OCRCandidate(text: text, confidence: 1)],
                box: CGRect(x: 0.1, y: Double(index) * 0.1, width: 0.6, height: 0.08))
    }
}

/// `TitleMatcher`: 실제 오인식 사례로 확정 · 애매함 · 거절을 확인한다.
@MainActor
@Suite("제목 매칭")
struct TitleMatcherTests {
    let matcher = TitleMatcher(catalog: .bundled)

    private func accepted(_ result: MatchResult) -> [Int] {
        result.accepted.map(\.game.no)
    }

    @Test func 정확히_읽힌_간판을_확정한다() {
        let result = matcher.match(lines("BEAVERROCKS 2026", "모듈 버서크", "스튜디오 브라키오", "25"))
        #expect(accepted(result) == [25])
    }

    @Test func 글자가_조금_틀려도_확정한다() {
        let result = matcher.match(lines("본인인증에 실패햇습니다", "프로젝트 램"))
        #expect(accepted(result) == [29])
    }

    @Test func 부제_없이_앞부분만_읽혀도_찾는다() {
        let result = matcher.match(lines("더 코마 3", "드보라 스튜디오"))
        #expect(accepted(result) == [9])
    }

    @Test func 팀_이름_줄이_다른_게임_제목으로_잡히지_않는다() {
        // "프로젝트 램"(29번 팀)이 "프로젝트 루나"(75번 제목)로 확정되면 안 된다.
        let result = matcher.match(lines("본인인증에 실패했습니다", "프로젝트 램", "29"))
        #expect(!accepted(result).contains(75))
    }

    @Test func 장르_태그는_제목으로_쓰지_않는다() {
        // "스토리" 태그가 "프로스토리"로 확정되면 안 된다.
        let result = matcher.match(lines("액션", "스토리"))
        #expect(result.accepted.isEmpty)
    }

    @Test func 짧은_제목이_긴_단어_안에서_잡히지_않는다() {
        // "REVERSED" 안의 "EVER"
        let result = matcher.match(lines("REVERSED"))
        #expect(!accepted(result).contains(43))
    }

    @Test func 행사_이름만_보이면_아무것도_고르지_않는다() {
        let result = matcher.match(lines("BEAVERROCKS 2026"))
        #expect(result.verdict == .none)
    }

    @Test func 팀_이름만_보이면_후보로만_올린다() {
        let result = matcher.match(lines("세츄레이션캐티"))
        #expect(result.accepted.isEmpty)
        #expect(result.ranked.first?.game.no == 7)
    }

    @Test func 한자_제목은_팀_부스번호_소개가_모두_맞으면_확정한다() {
        let result = matcher.match(lines(
            "White Babel Games", "98",
            "중국 설화의 만화풍 미스터리 속에서 단서를 바탕으로 불가능해 보이는 살인 사건을 해결하세요."
        ))
        #expect(accepted(result) == [98])
    }

    @Test func 흔들려서_틀린_제목도_1위가_압도적이면_확정한다() {
        // 실제 흔들림 평가에서 나온 OCR 결과 (정답: 3 김밥천국 시뮬레이터)
        let result = matcher.match(lines("김밥천과 시트레이터", "시모래이미"))
        #expect(accepted(result) == [3])
    }

    @Test func 목록에_없는_간판을_공통_단어만으로_확정하지_않는다() {
        // 29번이 목록에 없다고 가정하면, "프로젝트 램"은 "프로젝트 루나"(75)와 "프로젝트"만 같다.
        let without29 = Catalog.bundled.withoutGame(29)
        let result = TitleMatcher(catalog: without29).match(lines("본인인증에 실패했습니다", "프로젝트 램", "29"))
        #expect(result.accepted.isEmpty)
    }

    @Test func 짧게_뭉개진_영문_줄로는_압도적_확정을_하지_않는다() {
        // "Doomed Otaku"(70)가 "Cooad Cake"로 읽힌 사례. 70이 목록에 없으면 "Cold Case"(28)로 확정되면 안 된다.
        let without70 = Catalog.bundled.withoutGame(70)
        let result = TitleMatcher(catalog: without70).match(lines("Cooad Cake"))
        #expect(result.accepted.isEmpty)
    }

    @Test func 간판_두_개가_보이면_둘_다_확정한다() {
        let result = matcher.match(lines("마녀의 정원", "(주)팀타파스", "루프 마이너", "엔터더게임"))
        #expect(Set(accepted(result)) == [22, 23])
    }

    @Test func 단어_안_콜론_앞글자만으로_엉뚱한_단어를_확정하지_않는다() {
        // "KIN:D 바라빈 탐험단"(84)에서 "KIN"이 따로 잘려 "KIND"를 확정하면 안 된다.
        let result = matcher.match(lines("KIND"))
        #expect(!accepted(result).contains(84))
    }

    @Test func 공통_단어가_가운데_낀_영문_제목도_제_점수로_확정한다() {
        let result = matcher.match(lines("SEORIN: ARK OF ECHOES"))
        #expect(accepted(result) == [89])
        #expect((result.accepted.first?.score ?? 0) >= 0.99)
    }

    @Test func 부제와_같은_현장_별칭은_부제_감점_없이_제목으로_맞춘다() {
        let game = CatalogGame(
            no: 1, titleKo: "서린: 잔향의 방주", titleEn: "SEORIN: ARK OF ECHOES",
            teamKo: "팀", teamEn: "Team", country: "한국", platform: "PC",
            genres: ["액션"], coreKo: "한 줄 소개 문장입니다.", descKo: "", youtubeId: nil,
            childFriendly: true, art: "art-001.jpg", aliases: ["잔향의 방주"]
        )
        let custom = TitleMatcher(catalog: Catalog(
            version: 1, eventName: "BEAVERROCKS 2026", matching: Catalog.bundled.matching, games: [game]
        ))
        let result = custom.match(lines("잔향의 방주"))
        #expect((result.accepted.first?.score ?? 0) >= 0.99)
    }
}
