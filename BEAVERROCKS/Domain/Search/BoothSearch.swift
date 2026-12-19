import Foundation

/// 부스 검색 (서버 없이 내장 카탈로그만으로).
///
/// - 부스 번호, 한글·영문 제목, 현장 별칭, 팀 이름, 장르에서 찾는다.
/// - 띄어쓰기 · 대소문자 · 문장 부호를 무시한다 ("비주얼 노벨" = "비주얼노벨").
/// - 카탈로그마다 다르게 적힌 장르 표기를 같은 말로 본다 (어드벤쳐 = 어드벤처, 공포 = 호러 등).
/// - 자음만 입력하면 글자마다 첫소리로 찾는다 ("ㄱㄱㅇ" → "경계의 전당포").
/// - 제목에 맞으면 팀 이름보다, 팀 이름에 맞으면 장르보다 앞에 둔다. 앞부분이 맞으면 중간에 맞는 것보다 앞에 둔다.
nonisolated enum BoothSearch {
    /// 검색 결과: 관련도 높은 순, 같으면 부스 번호 순.
    static func games(matching query: String, in games: [CatalogGame]) -> [CatalogGame] {
        let key = Key(query)
        guard !key.isEmpty else { return [] }
        if let number = Int(key.text), let booth = games.first(where: { $0.no == number }) {
            return [booth]
        }
        return games
            .compactMap { game in score(game, key).map { (game, $0) } }
            .sorted { $0.1 != $1.1 ? $0.1 > $1.1 : $0.0.no < $1.0.no }
            .map(\.0)
    }

    /// 입력 중에 보여줄 추천 검색어 (게임 제목, 팀 이름, 장르). 관련도 높은 순으로 `limit`개까지.
    static func suggestions(for query: String, in games: [CatalogGame], limit: Int = 8) -> [String] {
        let key = Key(query)
        guard !key.isEmpty else { return [] }
        if let number = Int(key.text), let booth = games.first(where: { $0.no == number }) {
            return [booth.titleKo]
        }
        var best: [String: Int] = [:]
        for game in games {
            for field in fields(of: game) {
                guard let score = field.score(key) else { continue }
                best[field.text] = max(best[field.text] ?? 0, score)
            }
        }
        return best
            .sorted { $0.value != $1.value ? $0.value > $1.value : $0.key.localizedStandardCompare($1.key) == .orderedAscending }
            .prefix(limit)
            .map(\.key)
    }

    // MARK: - 점수

    /// 게임에서 가장 잘 맞는 칸의 점수. 아무 칸도 안 맞으면 nil.
    private static func score(_ game: CatalogGame, _ key: Key) -> Int? {
        fields(of: game).compactMap { $0.score(key) }.max()
    }

    /// 검색 대상 칸과 가중치. 제목 3, 팀 2, 장르 1.
    private static func fields(of game: CatalogGame) -> [Field] {
        var seen = Set<String>()
        var fields: [Field] = []
        func add(_ text: String, weight: Int) {
            let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty, seen.insert(trimmed).inserted else { return }
            fields.append(Field(text: trimmed, weight: weight))
        }
        if let code = game.eventBooth?.code {
            add(code, weight: 3)
            if let number = Int(code.dropFirst()) { add("\(code.prefix(1))\(number)", weight: 3) }
        }
        game.allTitles.forEach { add($0, weight: 3) }
        add(game.teamKo, weight: 2)
        add(game.teamEn, weight: 2)
        game.genres.forEach { add($0, weight: 1) }
        return fields
    }

    /// 검색 대상 칸 하나.
    private struct Field {
        let text: String
        let weight: Int

        func score(_ key: Key) -> Int? {
            let normalized = BoothSearch.normalized(text)
            let base: Int
            if key.isInitialsOnly {
                let initials = BoothSearch.initials(normalized)
                if initials.hasPrefix(key.text) { base = 40 }
                else if initials.contains(key.text) { base = 20 }
                else { return nil }
            } else if normalized == key.text { base = 100 }
            else if normalized.hasPrefix(key.text) { base = 60 }
            else if normalized.contains(key.text) { base = 30 }
            else { return nil }
            return base * weight
        }
    }

    /// 정규화한 검색어.
    private struct Key {
        let text: String
        /// 자음만 입력했는지 (초성 검색).
        let isInitialsOnly: Bool

        init(_ query: String) {
            text = BoothSearch.normalized(query)
            isInitialsOnly = !text.isEmpty && text.unicodeScalars.allSatisfy(BoothSearch.choseong.contains)
        }

        var isEmpty: Bool { text.isEmpty }
    }

    // MARK: - 정규화

    /// 같은 말로 볼 표기 (띄어쓰기를 뺀 소문자 기준). 왼쪽을 오른쪽으로 바꾼다.
    static let synonyms: [(String, String)] = [
        ("어드벤쳐", "어드벤처"),
        ("비쥬얼", "비주얼"),
        ("미스테리", "미스터리"),
        ("캐쥬얼", "캐주얼"),
        ("매트로베니아", "메트로베니아"),
        ("공포", "호러"),
        ("미연시", "연애시뮬레이션"),
        ("롤플레잉", "rpg"),
        ("알피지", "rpg"),
    ]

    /// 소문자로 바꾸고 띄어쓰기 · 문장 부호를 뺀 뒤 같은 말 표기를 맞춘다.
    static func normalized(_ text: String) -> String {
        let folded = text.precomposedStringWithCanonicalMapping.lowercased()
        var result = String(String.UnicodeScalarView(folded.unicodeScalars.filter {
            CharacterSet.alphanumerics.contains($0) || choseong.contains($0)
        }))
        for (from, to) in synonyms {
            result = result.replacingOccurrences(of: from, with: to)
        }
        return result
    }

    /// 한글 음절을 초성으로 바꾼다. 한글이 아닌 글자는 그대로 둔다.
    static func initials(_ text: String) -> String {
        String(String.UnicodeScalarView(text.unicodeScalars.map { scalar in
            let value = scalar.value
            guard (0xAC00...0xD7A3).contains(value) else { return scalar }
            return choseongList[Int((value - 0xAC00) / 588)]
        }))
    }

    /// 초성 19자 (한글 호환 자모).
    private static let choseongList: [Unicode.Scalar] = "ㄱㄲㄴㄷㄸㄹㅁㅂㅃㅅㅆㅇㅈㅉㅊㅋㅌㅍㅎ".unicodeScalars.map { $0 }
    fileprivate static let choseong = Set(choseongList)
}
