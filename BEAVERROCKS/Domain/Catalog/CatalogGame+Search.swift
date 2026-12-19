import Foundation

extension [CatalogGame] {
    /// 부스 번호, 한글·영문 제목, 현장 별칭, 팀 이름으로 찾는다. 빈 검색어면 전체를 돌려준다.
    func searched(_ query: String) -> [CatalogGame] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { return self }
        if let number = Int(q) {
            let boothMatches = filter { $0.no == number }
            if !boothMatches.isEmpty { return boothMatches }
        }
        return filter { game in
            (game.allTitles + [game.teamKo, game.teamEn]).contains { $0.localizedStandardContains(q) }
        }
    }
}
