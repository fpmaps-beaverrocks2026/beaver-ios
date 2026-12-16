import Foundation

/// 앱에 내장된 행사 게임 목록 (Resources/catalog.json, Tools/build_catalog.py 로 생성).
/// 이 폴더(Domain/Recognition/)의 파일은 Foundation·Vision만 써서 Mac 평가 도구에서도 그대로 컴파일된다.
nonisolated struct Catalog: Codable, Sendable {
    /// 확정 · 후보 판정 기준. `catalog.json`의 `matching`에서 읽는다.
    struct Matching: Codable, Sendable {
        /// 이 점수 이상이고 2위와 차이가 `margin` 이상이면 확정.
        var acceptScore: Double
        /// 이 점수 이상이면 후보로 보여준다.
        var candidateScore: Double
        /// 확정하려면 1위가 2위보다 이만큼 높아야 한다.
        var margin: Double
        /// 기준 점수 미만이어도 1위가 이 점수 이상이고 2위보다 `dominanceMargin` 이상 높으면 확정.
        var dominance: Double?
        /// `dominanceMargin`의 저장 값. 없으면 기본값을 쓴다.
        var dominanceGap: Double?

        /// `dominance`가 없을 때의 기본값 0.65.
        var dominanceScore: Double { dominance ?? 0.65 }
        var dominanceMargin: Double { dominanceGap ?? 0.3 }
    }

    /// 카탈로그 형식 버전.
    let version: Int
    /// 행사 이름. 간판마다 적힌 행사 이름 줄은 매칭에서 뺀다.
    let eventName: String
    /// 판정 기준.
    let matching: Matching
    /// 배치도에 부스가 있는 행사 게임 100개.
    let games: [CatalogGame]

    /// JSON 파일에서 카탈로그를 읽는다.
    static func load(from url: URL) throws -> Catalog {
        try JSONDecoder().decode(Catalog.self, from: Data(contentsOf: url))
    }

    /// 판정 기준만 바꾼 사본 (평가 도구에서 기준값을 실험할 때).
    func with(_ change: (inout Matching) -> Void) -> Catalog {
        var matching = self.matching
        change(&matching)
        return Catalog(version: version, eventName: eventName, matching: matching, games: games)
    }

    /// 한 게임을 뺀 사본 (카탈로그에 없는 간판을 비췄을 때를 시험할 때).
    func withoutGame(_ number: Int) -> Catalog {
        Catalog(version: version, eventName: eventName, matching: matching, games: games.filter { $0.no != number })
    }
}

/// 행사 게임(부스) 하나. 번호가 곧 부스 번호다.
nonisolated struct CatalogGame: Codable, Sendable, Identifiable, Hashable {
    /// 게임 번호 (1~106, 배치도에 없는 번호는 비어 있다).
    let no: Int
    /// 한국어 제목.
    let titleKo: String
    /// 영문 제목 (없으면 한국어 제목과 같다).
    let titleEn: String
    /// 한국어 팀 이름.
    let teamKo: String
    /// 영문 팀 이름.
    let teamEn: String
    /// 팀 국가.
    let country: String
    /// 플랫폼 (PC, 모바일 등).
    let platform: String
    /// 장르 목록.
    let genres: [String]
    /// 핵심 한 줄 소개.
    let coreKo: String
    /// 긴 설명.
    let descKo: String
    /// 소개 영상 YouTube ID (없으면 nil).
    let youtubeId: String?
    /// 어린이 이용 가능 여부.
    let childFriendly: Bool
    /// 번들 안 대표 이미지 파일 이름.
    let art: String
    /// 현장에서 확인한 추가 표기 (약칭, 다르게 인쇄된 제목 등).
    let aliases: [String]
    /// 실내 지도(IMDF)에서 이 부스 자리의 unit id. 배치표를 받기 전에는 없다 (catalog.json에 키가 없으면 nil).
    var unitId: String? = nil

    /// `Identifiable`: 부스 번호.
    var id: Int { no }

    /// 간판에 적히는 부스 번호 표기.
    var booth: String { no < 10 ? "0\(no)" : "\(no)" }

    /// 한·영 팀 이름 (같으면 하나만).
    var team: String { teamKo == teamEn ? teamKo : "\(teamKo) · \(teamEn)" }

    /// 한글·영문 제목과 현장 별칭.
    var allTitles: [String] { [titleKo, titleEn] + aliases }
}
