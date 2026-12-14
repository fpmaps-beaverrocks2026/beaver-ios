import Testing
@testable import BEAVERROCKS

@Suite("평론 표시 필터")
struct ReviewContentFilterTests {
    @Test(arguments: [
        ("시발 점수는 좋았어요", "*** 점수는 좋았어요"),
        ("게임의 시발점인 역을 재현했어요.", "게임의 시발점인 역을 재현했어요."),
        ("🎮 앞에 시 . 발, 뒤에 병\u{200B}신!", "🎮 앞에 ***, 뒤에 ***!"),
        ("ㅆ ㅂ 게임 후기", "*** 게임 후기"),
        ("ㅅㅣ발 게임 후기", "*** 게임 후기"),
        ("f u c k i n g arcade", "*** arcade"),
        ("ＦＵＣＫ / Shitake", "*** / Shitake"),
        ("씨발병신", "******"),
        ("e\u{301}와 시발, 💚", "e\u{301}와 ***, 💚"),
        ("이미 가려진 ** 표시는 유지", "이미 가려진 ** 표시는 유지"),
        ("씨 [fuck] 발", "씨 [***] 발"),
        ("섹스", "***"),
        ("섹 스", "***"),
        ("섹.스", "***"),
        ("쎅스", "***"),
        ("섹쓰", "***"),
        ("딸딸이", "***"),
        ("sex", "***"),
        ("ＳＥＸ", "***"),
        ("S E X", "***"),
        ("p.o.r.n", "***"),
        ("porn", "***"),
        ("porno", "***"),
        ("pussy", "***"),
        ("blowjob", "***"),
        ("dildo", "***"),
        ("rape", "***"),
        ("nudes", "***"),
    ])
    func 비속어에_해당하는_원문_범위를_별표로_가린다(text: String, expected: String) {
        #expect(ReviewContentFilter.maskProfanity(in: text) == expected)
        #expect(ReviewContentFilter.maskProfanity(in: expected) == expected)
    }

    @Test(arguments: [
        "보지 마세요", "자지 마", "자위대", "섹시한 디자인", "야스오", "땅따먹기", "ㅅㅅ", "씹는 맛",
        "sexy", "Sussex", "sextant", "grape", "scrape", "cockpit",
        "눌러야 동작해요", "싱가포르 노선", "한강 간 느낌이에요",
    ])
    func 일상_표현은_가리지_않는다(text: String) {
        #expect(ReviewContentFilter.maskProfanity(in: text) == text)
    }

    @Test func 연락처와_비속어는_별도로_검사한다() {
        #expect(!ReviewContentFilter.containsContactInformation("시발 점수는 좋았어요"))
        #expect(ReviewContentFilter.containsContactInformation("연락처 010-1234-5678"))
        #expect(ReviewContentFilter.containsContactInformation("shit@example.test"))
    }
}
