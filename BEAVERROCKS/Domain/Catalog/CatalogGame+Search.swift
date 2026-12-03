import Foundation

extension [CatalogGame] {
    /// 부스 번호, 한글·영문 제목, 팀 이름으로 찾는다. 빈 검색어면 전체를 돌려준다.
    func searched(_ query: String) -> [CatalogGame] {
        let q = query.trimmingCharacters(in: .whitespaces)
        guard !q.isEmpty else { return self }
        if let number = Int(q) { return filter { $0.no == number } }
        return filter { game in
            [game.titleKo, game.titleEn, game.teamKo, game.teamEn].contains { $0.localizedStandardContains(q) }
        }
    }
}
