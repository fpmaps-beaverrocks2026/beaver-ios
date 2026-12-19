import Foundation

/// 편의시설 종류. 지도 시트의 편의시설 칩과 구역 제목에 쓴다.
nonisolated enum FacilityCategory: String, CaseIterable, Hashable, Sendable {
    case all, toilet, lounge, nursingRoom, restaurant, infoDesk

    var title: String {
        switch self {
        case .all: "전체"
        case .toilet: "화장실"
        case .lounge: "휴게실"
        case .nursingRoom: "수유실"
        case .restaurant: "식당"
        case .infoDesk: "안내데스크"
        }
    }
}

/// 편의시설 하나 (「1층 남자화장실 · Y15부스 오른쪽 150m」).
nonisolated struct Facility: Equatable, Identifiable, Sendable {
    let id: String
    let category: FacilityCategory
    /// 시설 이름.
    let name: String
    /// 찾아가는 길 한 줄 (가까운 부스 기준 위치 · 거리).
    let direction: String?
}

extension Facility {
    /// 행사장 편의시설 목록. 배치 정보를 받으면 채운다.
    static let bundled: [Facility] = []
}
