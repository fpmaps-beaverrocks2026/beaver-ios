import CoreGraphics
import Foundation

/// OCR 줄들과 게임 하나가 얼마나 맞는지, 그리고 그 근거.
nonisolated struct GameMatch: Sendable, Identifiable {
    /// 맞춰 본 게임.
    let game: CatalogGame
    /// 최종 점수 (0~1).
    let score: Double
    /// 제목 키만으로 낸 점수.
    let titleScore: Double
    /// 점수에 기여한 근거 ("제목: …", "팀: …", "부스 번호").
    let evidence: [String]
    /// 제목과 가장 잘 맞은 OCR 줄의 위치 (정규화 좌표, 원점 왼쪽 위).
    let box: CGRect?
    /// 제목과 가장 잘 맞은 OCR 줄 번호. 같은 줄을 두고 경쟁하는 게임끼리만 비교한다.
    let lineIndex: Int?
    /// 제목과 맞은 OCR 글자 수 (정규화 스칼라 기준). 짧으면 우연히 비슷할 가능성이 크다.
    var titleEvidenceLength = 0
    /// 제목 외에 팀 이름·한 줄 소개·부스 번호 중 하나라도 맞았는지.
    var corroborated = false

    /// `Identifiable`: 게임 번호.
    var id: Int { game.no }
}

/// 한 번의 매칭 결과: 상위 후보, 확정된 게임, 판정.
nonisolated struct MatchResult: Sendable {
    /// 판정. 확정 > 애매함(후보만) > 없음.
    enum Verdict: Sendable, Equatable {
        /// 하나 이상 확정.
        case accepted
        /// 후보는 있지만 확정하기엔 애매함.
        case ambiguous
        /// 후보 기준 점수를 넘는 게임이 없음.
        case none
    }

    /// 점수 높은 순 상위 후보.
    let ranked: [GameMatch]
    /// 확정된 게임 (간판이 여러 개 보이면 여러 개).
    let accepted: [GameMatch]
    /// 이번 매칭의 판정.
    let verdict: Verdict

    /// 아무것도 읽지 못했을 때의 빈 결과.
    static let empty = MatchResult(ranked: [], accepted: [], verdict: .none)
}

/// OCR 줄들을 행사 게임 목록과 비교해 어떤 부스인지 고른다.
///
/// 게임마다 비교용 키를 만든다.
/// - 제목: 한글 제목, 영문 제목, 부제를 뗀 앞부분, 별칭
/// - 부제: 부제만 (조금 낮은 가중치)
/// - 팀: 한글·영문 팀 이름 (회사 형태 단어 제거)
/// - 한 줄 소개: 간판 설명 칸에 적히는 문장
///
/// 점수는 제목 일치도가 기본이고, 같은 간판에서 팀 이름·한 줄 소개·부스 번호가 함께 보이면 가산점을 준다.
nonisolated final class TitleMatcher: Sendable {
    /// 비교용 키 종류: 제목 · 부제 · 팀 이름 · 한 줄 소개.
    enum KeyKind: Sendable {
        case title, subtitle, team, core
    }

    /// 게임 하나에서 만든 비교용 문자열 하나.
    private struct Key: Sendable {
        /// `games` 안에서 이 키의 게임 위치.
        let gameIndex: Int
        /// 키 종류.
        let kind: KeyKind
        /// 원래 문자열 (근거 문구에 그대로 찍힌다).
        let label: String
        /// 정규화한 스칼라 (`TextNormalizer.scalars`).
        let scalars: [UInt32]
        /// 두 글자 묶음 집합. 역색인과 빠른 거르기에 쓴다.
        let bigrams: Set<UInt64>
        /// 여러 게임에 공통으로 쓰이는 단어("프로젝트", "스튜디오")를 뺀 고유 단어들.
        let distinctive: [[UInt32]]?
    }

    /// 카탈로그의 게임들 (키의 `gameIndex`가 가리킨다).
    let games: [CatalogGame]
    /// 확정 · 후보 판정 기준.
    let settings: Catalog.Matching
    /// 모든 게임의 비교용 키 (게임당 여러 개).
    private let keys: [Key]
    /// 두 글자 묶음 → 그 묶음을 가진 키 번호. 줄마다 840여 개 키를 전부 훑지 않고 겹치는 키만 찾는다.
    private let bigramIndex: [UInt64: [Int]]
    /// 간판마다 공통으로 붙는 글자 (행사 이름, 장르 태그). 이런 줄은 매칭에 쓰지 않는다.
    private let stopLines: Set<[UInt32]>
    /// 정규화한 행사 이름. 조금 틀리게 읽힌 행사 이름 줄도 거르는 데 쓴다.
    private let eventName: [UInt32]

    /// 카탈로그로 비교용 키와 역색인을 만든다. 앱 시작 때 한 번만 만든다.
    init(catalog: Catalog) {
        games = catalog.games
        settings = catalog.matching
        eventName = TextNormalizer.scalars(catalog.eventName)
        var stopLines = Set<[UInt32]>()
        for word in catalog.games.flatMap(\.genres) + ["steam", "indie", "인디게임", catalog.eventName] {
            stopLines.insert(TextNormalizer.scalars(word))
        }
        self.stopLines = stopLines

        // 두 게임 이상의 제목·팀 이름에 나오는 단어는 구별력이 낮다.
        var gamesPerWord: [[UInt32]: Set<Int>] = [:]
        for game in catalog.games {
            let names = game.allTitles + [game.teamKo, game.teamEn]
            for word in names.flatMap(Self.words) {
                gamesPerWord[word, default: []].insert(game.no)
            }
        }
        let commonWords = Set(gamesPerWord.filter { $0.value.count >= 2 }.keys)

        var keys: [Key] = []
        for (index, game) in catalog.games.enumerated() {
            var seen = Set<[UInt32]>()
            func add(_ text: String, _ kind: KeyKind, minLength: Int = 2) {
                let scalars = TextNormalizer.scalars(text)
                guard scalars.count >= minLength, seen.insert(scalars).inserted else { return }
                let words = Self.words(text)
                let rest = words.filter { !commonWords.contains($0) }
                let distinctive: [[UInt32]]? = rest.count < words.count && !rest.isEmpty ? rest : nil
                keys.append(Key(gameIndex: index, kind: kind, label: text, scalars: scalars,
                                bigrams: TextNormalizer.bigrams(scalars), distinctive: distinctive))
            }

            let splitTitles = game.allTitles.map { ($0, TextNormalizer.splitSubtitle($0)) }
            for (title, parts) in splitTitles {
                add(title, .title)
                add(parts.main, .title)
            }
            for (_, parts) in splitTitles {
                if let sub = parts.sub { add(sub, .subtitle, minLength: 6) }
            }
            for team in Self.teamNames(game) {
                add(team, .team, minLength: 4)
            }
            add(game.coreKo, .core, minLength: 10)
        }
        self.keys = keys
        var index: [UInt64: [Int]] = [:]
        for (keyIndex, key) in keys.enumerated() {
            for bigram in key.bigrams { index[bigram, default: []].append(keyIndex) }
        }
        bigramIndex = index
    }

    /// 띄어쓰기·문장부호로 나눈 단어들 (정규화된 스칼라).
    private static func words(_ text: String) -> [[UInt32]] {
        text.components(separatedBy: CharacterSet.alphanumerics.inverted)
            .map(TextNormalizer.scalars)
            .filter { $0.count >= 2 }
    }

    /// "5J6B Works(오장육부 웍스)" 처럼 괄호 안 표기도 따로 키로 쓴다.
    private static func teamNames(_ game: CatalogGame) -> [String] {
        var names: [String] = []
        for raw in [game.teamKo, game.teamEn] {
            let name = TextNormalizer.strippingCompanyWords(raw)
            names.append(name)
            if let open = name.firstIndex(of: "("), let close = name.lastIndex(of: ")"), open < close {
                names.append(String(name[..<open]))
                names.append(String(name[name.index(after: open)..<close]))
            }
        }
        return names
    }

    /// OCR 줄 하나가 키 하나와 맞은 기록.
    private struct Hit {
        /// 맞은 키 번호.
        let key: Int
        /// 일치도 (0~1).
        let score: Double
        /// OCR 줄 길이 (정규화 스칼라 수).
        let length: Int
    }

    /// 한 프레임의 줄들에서 모은 게임 하나의 분야별 최고 점수.
    private struct LineScores {
        var title = 0.0
        var titleLabel: String?
        var titleLine: Int?
        var titleLength = 0
        var team = 0.0
        var core = 0.0

        /// 줄 하나에서 나온 일치를 분야별 최고 점수로 모은다. 제목은 가장 잘 맞은 줄의 위치도 기억한다.
        mutating func record(_ hit: Hit, key: Key, lineIndex: Int) {
            switch key.kind {
            case .title, .subtitle:
                if hit.score > title {
                    title = hit.score
                    titleLabel = key.label
                    titleLine = lineIndex
                    titleLength = hit.length
                }
            case .team:
                team = max(team, hit.score)
            case .core:
                core = max(core, hit.score)
            }
        }

        /// 모은 점수로 최종 점수와 근거를 만든다. 0.3 이하면 후보에도 넣지 않는다.
        /// - 제목이 0.5 이상 맞으면: 팀 이름 +0.12, 한 줄 소개 +0.08, 부스 번호 +0.08.
        /// - 제목은 못 읽고 팀 이름만 맞으면: 0.5에서 시작해 부스 번호 · 한 줄 소개로 올린다.
        func makeMatch(for game: CatalogGame, boothSeen: Bool, lines: [OCRLine]) -> GameMatch? {
            var score = title
            var evidence: [String] = []
            var corroborated = false
            if let label = titleLabel {
                evidence.append(String(format: "제목 %.2f: %@", title, label))
            }
            if title >= 0.5 {
                if team >= 0.8 { score += 0.12; evidence.append(String(format: "팀 %.2f", team)) }
                if core >= 0.75 { score += 0.08; evidence.append(String(format: "소개 %.2f", core)) }
                if boothSeen { score += 0.08; evidence.append("부스 번호") }
                corroborated = team >= 0.8 || core >= 0.75 || boothSeen
            } else if team >= 0.85 {
                // 제목은 못 읽었지만 팀 이름은 읽힌 경우 (예: 한자 제목).
                // 팀 이름 + 부스 번호 + 한 줄 소개가 모두 맞아야 확정 수준까지 올라간다.
                var support = 0.5
                evidence.append(String(format: "팀 %.2f (제목 없음)", team))
                if boothSeen { support += 0.15; evidence.append("부스 번호") }
                if core >= 0.7 { support += 0.15; evidence.append(String(format: "소개 %.2f", core)) }
                score = max(score, support)
            }
            guard score > 0.3 else { return nil }
            let box = titleLine.map { lines[$0].box }
            return GameMatch(game: game, score: min(score, 1), titleScore: title,
                             evidence: evidence, box: box, lineIndex: titleLine,
                             titleEvidenceLength: titleLength, corroborated: corroborated)
        }
    }

    /// OCR 줄들을 모든 게임과 비교해 점수 순 상위 5개, 확정된 게임, 판정을 돌려준다.
    /// `candidatesPerLine`: 줄마다 OCR 해석 후보를 몇 개까지 볼지.
    func match(_ lines: [OCRLine], candidatesPerLine: Int = 2) -> MatchResult {
        let count = games.count
        var scores = [LineScores](repeating: LineScores(), count: count)
        var booths = Set<Int>()
        // 키별 겹치는 두 글자 묶음 수. 줄마다 다시 쓰므로 한 번만 만든다.
        var overlaps = [Int](repeating: 0, count: keys.count)
        var touched: [Int] = []
        touched.reserveCapacity(128)

        for (lineIndex, line) in lines.enumerated() {
            let hits = collectHits(in: line, candidatesPerLine: candidatesPerLine,
                                   booths: &booths, overlaps: &overlaps, touched: &touched)
            recordLineHits(hits, lineIndex: lineIndex, into: &scores)
        }

        var matches: [GameMatch] = []
        for index in 0..<count {
            if let match = scores[index].makeMatch(for: games[index], boothSeen: booths.contains(games[index].no), lines: lines) {
                matches.append(match)
            }
        }
        matches.sort { $0.score > $1.score }
        let ranked = Array(matches.prefix(5))
        let accepted = selectAccepted(from: matches)

        let verdict: MatchResult.Verdict
        if !accepted.isEmpty {
            verdict = .accepted
        } else if let best = ranked.first, best.score >= settings.candidateScore {
            verdict = .ambiguous
        } else {
            verdict = .none
        }
        return MatchResult(ranked: ranked, accepted: accepted, verdict: verdict)
    }

    /// 줄 하나(의 해석 후보들)가 맞은 키를 모두 찾는다. 부스 번호처럼 보이는 줄은 `booths`에 넣는다.
    /// `overlaps`·`touched`는 매번 새로 만들지 않으려고 바깥에서 넘겨받는 작업 버퍼다.
    private func collectHits(
        in line: OCRLine,
        candidatesPerLine: Int,
        booths: inout Set<Int>,
        overlaps: inout [Int],
        touched: inout [Int]
    ) -> [Hit] {
        var hits: [Hit] = []
        for candidate in line.candidates.prefix(candidatesPerLine) {
            let scalars = TextNormalizer.scalars(candidate.text)
            if let number = Self.boothNumber(scalars) { booths.insert(number) }
            guard scalars.count >= 2, !isStopLine(scalars) else { continue }
            let bigrams = TextNormalizer.bigrams(scalars)
            let confidence = 0.9 + 0.1 * Double(candidate.confidence)

            // 겹치는 두 글자 묶음을 역색인으로 센다.
            for bigram in bigrams {
                guard let owners = bigramIndex[bigram] else { continue }
                for keyIndex in owners {
                    if overlaps[keyIndex] == 0 { touched.append(keyIndex) }
                    overlaps[keyIndex] += 1
                }
            }
            defer {
                for keyIndex in touched { overlaps[keyIndex] = 0 }
                touched.removeAll(keepingCapacity: true)
            }

            for keyIndex in touched {
                if let score = scoreKey(keys[keyIndex], overlapCount: overlaps[keyIndex],
                                        scalars: scalars, bigramsCount: bigrams.count, confidence: confidence) {
                    hits.append(Hit(key: keyIndex, score: score, length: scalars.count))
                }
            }
        }
        return hits
    }

    /// OCR 줄과 키 하나의 점수. 두 글자 묶음으로 가망이 없는 키는 편집 거리를 계산하기 전에 거른다.
    private func scoreKey(_ key: Key, overlapCount: Int, scalars: [UInt32], bigramsCount: Int, confidence: Double) -> Double? {
        // 같은 두 글자 묶음이 거의 없으면 편집 거리를 계산하지 않는다.
        let shorter = min(bigramsCount, key.bigrams.count)
        guard shorter > 0, Double(overlapCount) / Double(shorter) >= 0.25 else { return nil }
        // 상한 검사: 편집 한 번은 두 글자 묶음을 최대 2개 고친다. 짧은 쪽의 묶음 중
        // 겹치지 않는 것이 많으면 편집 거리가 클 수밖에 없으므로, 점수 0.4를 넘을 수 없는 키는 건너뛴다.
        let ocrIsNeedle = scalars.count <= key.scalars.count
        let needleLength = ocrIsNeedle ? scalars.count : key.scalars.count
        let needleBigrams = ocrIsNeedle ? bigramsCount : key.bigrams.count
        let minimumEdits = max(0, needleBigrams - overlapCount + 1) / 2
        guard 1 - Double(minimumEdits) / Double(needleLength) >= 0.4 else { return nil }

        var score = Self.similarity(ocr: scalars, key: key.scalars) * confidence
        // 공통 단어만 맞고 고유한 부분이 다르면 ("프로젝트 램" vs "프로젝트 루나") 점수를 낮춘다.
        if let distinctive = key.distinctive, score > 0.5 {
            let totalLength = distinctive.reduce(0) { $0 + $1.count }
            let d = distinctive.reduce(0) { $0 + Self.infixDistance($1, in: scalars) }
            let distinctiveSimilarity = max(0, 1 - Double(d) / Double(totalLength))
            score = min(score, distinctiveSimilarity + 0.15)
        }
        if key.kind == .subtitle { score *= 0.85 }
        return score > 0.3 ? score : nil
    }

    /// 한 줄에서 나온 일치를 게임별 점수에 반영한다.
    private func recordLineHits(_ hits: [Hit], lineIndex: Int, into scores: inout [LineScores]) {
        // 한 줄은 한 게임의 글자다. 이 줄과 가장 잘 맞는 게임보다 확실히 낮은 다른 게임의 일치는 버린다.
        // 예: 팀 이름 "프로젝트 램" 줄이 다른 게임 제목 "프로젝트 루나"에 부분 일치하는 경우.
        let lineBest = hits.map(\.score).max() ?? 0
        let owners = Set(hits.filter { $0.score >= lineBest - 0.001 }.map { keys[$0.key].gameIndex })
        for hit in hits {
            let key = keys[hit.key]
            let g = key.gameIndex
            guard owners.contains(g) || hit.score >= lineBest - 0.1 else { continue }
            scores[g].record(hit, key: key, lineIndex: lineIndex)
        }
    }

    /// 점수 높은 순 후보에서 확정할 게임을 고른다. 간판이 여러 개면 줄마다 하나씩 여러 개를 확정할 수 있다.
    private func selectAccepted(from matches: [GameMatch]) -> [GameMatch] {
        // 확정: 기준 점수를 넘고, 같은 줄을 두고 경쟁하는 다른 게임보다 margin 이상 높아야 한다.
        // 기준 점수에 못 미쳐도, 제목이 어느 정도 맞고 다른 모든 후보보다 압도적으로 높으면 확정한다
        // (흔들려서 글자가 몇 개 틀린 경우). 단, 읽힌 줄이 짧으면("Cooad Cake" → "Cold Case")
        // 우연히 비슷할 수 있으므로 팀 이름·소개·부스 번호 같은 다른 근거가 함께 있어야 한다.
        var accepted: [GameMatch] = []
        for (rank, match) in matches.enumerated() {
            let runnerUp = matches.first { $0.id != match.id }?.score ?? 0
            let dominant = rank == 0
                && match.titleScore >= settings.dominanceScore
                && match.score - runnerUp >= settings.dominanceMargin
                && (match.titleEvidenceLength >= 12 || match.corroborated)
            guard match.score >= settings.acceptScore || dominant else { continue }
            let rival = matches.contains {
                $0.id != match.id && $0.lineIndex == match.lineIndex && $0.score > match.score - settings.margin
            }
            let lineTaken = accepted.contains { $0.lineIndex == match.lineIndex }
            if !rival && !lineTaken { accepted.append(match) }
        }
        return accepted
    }

    // MARK: - Scoring

    /// 숫자만 있는 짧은 줄이면 부스 번호로 본다 ("06", "89").
    private static func boothNumber(_ scalars: [UInt32]) -> Int? {
        guard (1...3).contains(scalars.count), scalars.allSatisfy({ (48...57).contains($0) }) else { return nil }
        return scalars.reduce(0) { $0 * 10 + Int($1 - 48) }
    }

    /// OCR 한 줄과 키 하나의 일치도 (0~1).
    ///
    /// - OCR이 키보다 짧으면 (제목 일부만 읽힘): OCR이 키의 어느 구간과 가장 가까운지 보고,
    ///   키를 얼마나 덮었는지(coverage)로 깎는다. "디펜스" 같은 흔한 단어가 긴 제목에 붙는 것을 막는다.
    /// - OCR이 키보다 길면 (제목에 다른 글자가 붙음): 키가 OCR의 어느 구간과 가장 가까운지 본다.
    ///   짧은 키("에버", "판타지")는 긴 문장 속에서 우연히 맞기 쉬우므로 더 많이 깎는다.
    static func similarity(ocr: [UInt32], key: [UInt32]) -> Double {
        guard !ocr.isEmpty, !key.isEmpty else { return 0 }
        if ocr.count <= key.count {
            guard ocr.count >= 8 || ocr.count == key.count else { return 0 }
            let distance = infixDistance(ocr, in: key)
            let similarity = max(0, 1 - Double(distance) / Double(ocr.count))
            let coverage = Double(ocr.count) / Double(key.count)
            return similarity * (0.3 + 0.7 * coverage)
        } else {
            let distance = infixDistance(key, in: ocr)
            let similarity = max(0, 1 - Double(distance) / Double(key.count))
            let coverage = Double(key.count) / Double(ocr.count)
            let weight: Double
            switch key.count {
            case ..<6: weight = coverage                 // "에버", "다미": 거의 그 단어만 있어야 한다
            case ..<10: weight = 0.5 + 0.5 * coverage
            default: weight = 0.8 + 0.2 * coverage
            }
            return similarity * weight
        }
    }

    /// 매칭에 쓰지 않을 줄인지 (행사 이름, 장르 태그 등 모든 간판에 공통인 글자).
    private func isStopLine(_ scalars: [UInt32]) -> Bool {
        if stopLines.contains(scalars) { return true }
        // "BEAVERROCKS 2026" 이 조금 틀리게 읽혀도 걸러낸다.
        guard !eventName.isEmpty, scalars.count <= eventName.count + 4 else { return false }
        return Self.similarity(ocr: scalars, key: eventName) >= 0.75
    }

    /// `needle`을 `haystack`의 어느 연속 구간에 맞출 때의 최소 편집 거리.
    /// haystack 앞뒤를 건너뛰는 비용은 0 (semi-global alignment).
    /// 매 프레임 수천 번 불리므로 힙 할당 없이 스택 버퍼와 포인터로 계산한다 (Debug 빌드에서도 빠르게).
    static func infixDistance(_ needle: [UInt32], in haystack: [UInt32]) -> Int {
        let n = needle.count, m = haystack.count
        guard n > 0 else { return 0 }
        guard m > 0 else { return n }
        return withUnsafeTemporaryAllocation(of: Int.self, capacity: 2 * (m + 1)) { buffer in
            // Debug 빌드에서는 `for j in 1...m`(범위 반복)이 최적화되지 않아 매우 느리므로 while을 쓴다.
            var previous = buffer.baseAddress!
            var current = previous + (m + 1)
            var j = 0
            while j <= m { previous[j] = 0; j += 1 }
            needle.withUnsafeBufferPointer { a in
                haystack.withUnsafeBufferPointer { b in
                    guard let a = a.baseAddress, let b = b.baseAddress else { return }
                    var i = 1
                    while i <= n {
                        current[0] = i
                        let ai = a[i - 1]
                        var left = i
                        var j = 1
                        while j <= m {
                            let substitution = previous[j - 1] + (ai == b[j - 1] ? 0 : 1)
                            var value = previous[j] + 1
                            if left + 1 < value { value = left + 1 }
                            if substitution < value { value = substitution }
                            current[j] = value
                            left = value
                            j += 1
                        }
                        swap(&previous, &current)
                        i += 1
                    }
                }
            }
            var best = previous[0]
            j = 1
            while j <= m {
                if previous[j] < best { best = previous[j] }
                j += 1
            }
            return best
        }
    }
}
