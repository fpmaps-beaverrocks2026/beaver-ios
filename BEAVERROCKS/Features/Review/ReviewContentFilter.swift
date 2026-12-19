import Foundation

/// 평론 본문과 닉네임의 금지 표현·연락처를 기기에서 검사한다.
/// 게시할 평론과 화면에 표시할 기존 평론의 비속어를 가린다.
nonisolated enum ReviewContentFilter {
    private static let koreanTerms = [
        "씨발", "씨팔", "시팔", "씨바", "씨벌", "개새끼", "병신", "븅신", "지랄", "꺼져",
        "느금마", "니애미", "애미뒤", "좆", "존나", "죽어버려", "죽여버려",
        "ㅅㅂ", "ㅆㅂ", "ㅆ발", "ㅂㅅ", "ㅈㄹ", "ㅈㄴ", "개같은", "개같네", "엿먹어",
        "섹스", "쎅스", "섹쓰", "딸딸이",
    ].map(compact)

    private static let koreanPattern: NSRegularExpression = {
        let terms = koreanTerms.sorted { $0.count > $1.count }
            .map { NSRegularExpression.escapedPattern(for: $0) }
        let alternatives = terms + ["시발"]
        return try! NSRegularExpression(pattern: alternatives.joined(separator: "|"))
    }()

    private static let englishPattern: NSRegularExpression = {
        let terms = [
            "fuck", "fucking", "motherfucker", "bitch", "asshole", "shit", "kill yourself",
            "sex", "porn", "porno", "pussy", "blowjob", "dildo", "rape", "nudes",
        ]
            .sorted { $0.count > $1.count }
            .map { compact($0).map(String.init).joined(separator: #"[^\p{L}\p{N}]*"#) }
            .joined(separator: "|")
        return try! NSRegularExpression(pattern: "(?<![a-z0-9])(?:\(terms))(?![a-z0-9])", options: .caseInsensitive)
    }()

    private static let phonePattern = try! NSRegularExpression(
        pattern: #"(?:\+82[ .-]?)?0?1[016789][ .-]?\d{3,4}[ .-]?\d{4}"#
    )
    private static let emailPattern = try! NSRegularExpression(
        pattern: #"[\w.+-]+@[\w.-]+\.[a-z]{2,}"#, options: .caseInsensitive
    )

    static func containsContactInformation(_ values: String...) -> Bool {
        values.contains { value in
            let normalized = removingIgnorables(value.precomposedStringWithCompatibilityMapping)
            let range = NSRange(normalized.startIndex..., in: normalized)
            return phonePattern.firstMatch(in: normalized, range: range) != nil
                || emailPattern.firstMatch(in: normalized, range: range) != nil
        }
    }

    /// 비속어와 그 안에 섞인 기호를 별표 세 개로 바꾼다.
    static func maskProfanity(in value: String) -> String {
        value.components(separatedBy: "***").map(maskUnredactedText).joined(separator: "***")
    }

    private static func maskUnredactedText(_ value: String) -> String {
        let matches = profanitySpans(in: value).sorted { $0.location < $1.location }
        var spans: [NSRange] = []
        for match in matches {
            if let previous = spans.last, match.location < NSMaxRange(previous) {
                spans[spans.count - 1] = NSUnionRange(previous, match)
            } else {
                spans.append(match)
            }
        }

        var result = value
        for span in spans.reversed() {
            if let range = Range(span, in: result) {
                result.replaceSubrange(range, with: "***")
            }
        }
        return result
    }

    private static func profanitySpans(in value: String) -> [NSRange] {
        var projection = TextProjection()
        var offset = 0

        for character in value {
            let original = String(character)
            let source = NSRange(location: offset, length: original.utf16.count)
            let normalizedCharacter = removingIgnorables(original.precomposedStringWithCompatibilityMapping)
            projection.append(normalizedCharacter, source: source)
            offset = NSMaxRange(source)
        }

        // 호환 자모를 변환하면서 생긴 분해형 음절을 합치고 원문 위치를 이어받는다.
        let normalized = projection.mapCharacters { $0.precomposedStringWithCanonicalMapping }
        let compacted = normalized.mapCharacters(compact)
        let koreanSpans = compacted.matches(for: koreanPattern).compactMap { match -> NSRange? in
            let source = compacted.sourceRange(of: match)
            // '시발점' 같은 합성어만 허용한다. '시발 점수'처럼 띄어 쓴 욕설은 가린다.
            if let range = Range(source, in: value),
               removingIgnorables(String(value[range]).precomposedStringWithCompatibilityMapping) == "시발" {
                let suffix = value[range.upperBound...]
                if ["점", "역", "열차", "지점"].contains(where: { suffix.hasPrefix($0) }) { return nil }
            }
            return source
        }
        return koreanSpans + normalized.matches(for: englishPattern).map { normalized.sourceRange(of: $0) }
    }

    private struct TextProjection {
        var text = ""
        var sourceRanges: [NSRange] = []

        mutating func append(_ value: String, source: NSRange) {
            text.append(value)
            sourceRanges.append(contentsOf: repeatElement(source, count: value.utf16.count))
        }

        func mapCharacters(_ transform: (String) -> String) -> Self {
            var result = Self()
            var offset = 0
            for character in text {
                let value = String(character)
                let length = value.utf16.count
                let source = sourceRange(of: NSRange(location: offset, length: length))
                result.append(transform(value), source: source)
                offset += length
            }
            return result
        }

        func matches(for pattern: NSRegularExpression) -> [NSRange] {
            pattern.matches(in: text, range: NSRange(text.startIndex..., in: text)).map(\.range)
        }

        func sourceRange(of match: NSRange) -> NSRange {
            NSUnionRange(sourceRanges[match.location], sourceRanges[NSMaxRange(match) - 1])
        }
    }

    /// 띄어쓰기·기호를 섞어 금지어를 우회하지 못하도록 글자와 숫자만 남긴다.
    private static func compact(_ text: String) -> String {
        var scalars = String.UnicodeScalarView()
        for scalar in text.precomposedStringWithCompatibilityMapping.lowercased().unicodeScalars {
            switch scalar.properties.generalCategory {
            case .uppercaseLetter, .lowercaseLetter, .titlecaseLetter, .modifierLetter, .otherLetter,
                 .decimalNumber, .letterNumber, .otherNumber:
                scalars.append(scalar)
            default:
                continue
            }
        }
        return String(scalars)
    }

    private static func removingIgnorables(_ text: String) -> String {
        var scalars = String.UnicodeScalarView()
        scalars.append(contentsOf: text.unicodeScalars.filter { !$0.properties.isDefaultIgnorableCodePoint })
        return String(scalars)
    }
}
