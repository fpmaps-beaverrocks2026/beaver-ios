import ComposableArchitecture
import Foundation

extension SharedKey where Self == FileStorageKey<[String]>.Default {
    /// 최근 검색어 (기기에만 저장, 최근 것이 앞).
    static var recentSearches: Self {
        Self[.fileStorage(.documentsDirectory.appending(component: "recent-searches.json")), default: []]
    }
}

/// 최근 검색어 목록 다루기.
nonisolated enum RecentSearches {
    /// 남겨 둘 최대 개수.
    static let limit = 10

    /// 검색어를 맨 앞에 넣는다. 같은 검색어(띄어쓰기 · 대소문자 무시)는 하나만 남긴다.
    static func adding(_ term: String, to list: [String]) -> [String] {
        let trimmed = term.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return list }
        let key = BoothSearch.normalized(trimmed)
        let rest = list.filter { BoothSearch.normalized($0) != key }
        return Array(([trimmed] + rest).prefix(limit))
    }
}
