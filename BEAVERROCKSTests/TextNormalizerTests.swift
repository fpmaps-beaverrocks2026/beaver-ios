import Foundation
import Testing
@testable import BEAVERROCKS

/// `TextNormalizer`: 자모 분해, 기호 제거, 부제 나누기.
@MainActor
@Suite("텍스트 정규화")
struct TextNormalizerTests {
    @Test func 띄어쓰기와_문장부호를_무시한다() {
        #expect(TextNormalizer.scalars("니엔텀 - 오퍼스 제로") == TextNormalizer.scalars("니엔텀오퍼스제로"))
        #expect(TextNormalizer.scalars("MODULE:BERSERK") == TextNormalizer.scalars("module berserk"))
    }

    @Test func 한글을_자모로_나눠_받침_하나_차이로_본다() {
        let a = TextNormalizer.scalars("니엔텀")
        let b = TextNormalizer.scalars("니엔턴")
        #expect(TitleMatcher.infixDistance(a, in: b) == 1)
    }

    @Test func 부제를_나눈다() {
        #expect(TextNormalizer.splitSubtitle("더 코마 3: 블러드라인") == ("더 코마 3", "블러드라인"))
        #expect(TextNormalizer.splitSubtitle("혼돈의기록 - 한국편") == ("혼돈의기록", "한국편"))
        #expect(TextNormalizer.splitSubtitle("Erase -missing link-") == ("Erase", "missing link"))
        #expect(TextNormalizer.splitSubtitle("八仙：天命杀局") == ("八仙", "天命杀局"))
        #expect(TextNormalizer.splitSubtitle("다미").sub == nil)
    }

    @Test func 단어_안의_영문_콜론은_부제로_나누지_않는다() {
        #expect(TextNormalizer.splitSubtitle("KIN:D 바라빈 탐험단").sub == nil)
        #expect(TextNormalizer.splitSubtitle("MODULE:BERSERK").sub == nil)
        #expect(TextNormalizer.splitSubtitle("Re:Boot!").sub == nil)
    }
}
