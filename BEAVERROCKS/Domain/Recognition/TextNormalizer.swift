import Foundation

/// 비교용 문자열 정규화.
///
/// 1. NFKC로 전각·호환 문자를 통일하고 소문자로 바꾼다.
/// 2. 글자와 숫자만 남긴다 (띄어쓰기, 하이픈, 콜론, 괄호, 느낌표 등 제거).
/// 3. NFD로 한글 음절을 자모로 나눈다. "텀"과 "턴"이 1글자 전체가 아니라 받침 하나 차이가 된다.
///
/// 결과는 유니코드 스칼라 값 배열이다. `Character`로 비교하면 Swift가 자모를 다시 한 글자로 묶어
/// 분해한 의미가 사라지므로 반드시 스칼라 단위로 다룬다.
nonisolated enum TextNormalizer {
    /// 문자열을 비교용 스칼라 배열로 바꾼다. 예: "Re:Boot!" → "reboot"의 스칼라.
    static func scalars(_ text: String) -> [UInt32] {
        let folded = text.precomposedStringWithCompatibilityMapping.lowercased()
        var result: [UInt32] = []
        result.reserveCapacity(folded.unicodeScalars.count * 2)
        for character in folded where character.isLetter || character.isNumber {
            for scalar in String(character).decomposedStringWithCanonicalMapping.unicodeScalars {
                result.append(scalar.value)
            }
        }
        return result
    }

    /// 순서 있는 두 글자 묶음. 편집 거리 계산 전에 관계없는 키를 빠르게 거르는 데 쓴다.
    static func bigrams(_ scalars: [UInt32]) -> Set<UInt64> {
        guard scalars.count >= 2 else { return [] }
        var set = Set<UInt64>(minimumCapacity: scalars.count)
        for i in 0..<(scalars.count - 1) {
            set.insert(UInt64(scalars[i]) << 32 | UInt64(scalars[i + 1]))
        }
        return set
    }

    /// 팀 이름에서 회사 형태를 나타내는 말을 뺀다.
    static func strippingCompanyWords(_ text: String) -> String {
        var t = text
        for word in ["주식회사", "(주)", "㈜", "co.,ltd.", "co., ltd.", "co.,ltd", "co., ltd", "inc.", "corp.", "ltd."] {
            t = t.replacingOccurrences(of: word, with: " ", options: .caseInsensitive)
        }
        return t.trimmingCharacters(in: .whitespaces)
    }

    /// "제목: 부제", "제목 - 부제", "제목 -부제-" 를 (제목, 부제)로 나눈다.
    /// 영문 콜론(`:`)은 "KIN:D", "MODULE:BERSERK"처럼 단어 안에 쓰이므로 한쪽 이상 공백이 있을 때만 나눈다.
    static func splitSubtitle(_ title: String) -> (main: String, sub: String?) {
        let pattern = #"\s*：\s*|\s+:\s*|\s*:\s+|\s+-\s*|\s*-\s+"#
        guard let range = title.range(of: pattern, options: .regularExpression) else { return (title, nil) }
        let main = String(title[..<range.lowerBound]).trimmingCharacters(in: .whitespaces)
        let sub = String(title[range.upperBound...])
            .trimmingCharacters(in: CharacterSet(charactersIn: " -"))
        guard !main.isEmpty else { return (title, nil) }
        return (main, sub.isEmpty ? nil : sub)
    }
}
