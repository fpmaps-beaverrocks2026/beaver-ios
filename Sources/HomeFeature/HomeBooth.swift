import Foundation

/// 홈 바텀시트 "놓치면 아쉬운 부스" 카드에 보여 줄 부스 하나입니다.
///
/// 전시관, 번호, 장르, 운영 여부는 지도 데이터(IMDF)에 없어서 앱이 따로 넘깁니다.
/// 카드 이미지는 부스 사진이 아니라 게임이나 기업 이미지를 씁니다.
public struct HomeBooth: Identifiable, Hashable, Sendable {
    public let id: String
    /// 지도에 적힌 부스 번호입니다. 예: `Y01`
    public var number: String
    public var name: String
    public var genre: String
    /// 부스가 있는 전시관입니다. 예: `제1 전시관`
    public var hall: String
    public var kind: HomeBoothKind
    /// 지금 운영 중인지입니다. 운영 중이면 이름 옆에 "운영중"을 붙입니다.
    public var isOpen: Bool
    public var imageURL: URL?

    public init(
        id: String,
        number: String,
        name: String,
        genre: String,
        hall: String,
        kind: HomeBoothKind,
        isOpen: Bool = true,
        imageURL: URL? = nil
    ) {
        self.id = id
        self.number = number
        self.name = name
        self.genre = genre
        self.hall = hall
        self.kind = kind
        self.isOpen = isOpen
        self.imageURL = imageURL
    }
}

/// 부스 필터 칩의 종류입니다. 비버롹스 측 부스 분류를 따릅니다.
///
/// 게임 장르는 게임마다 제각각이라 필터로 쓰지 않습니다.
public enum HomeBoothKind: String, CaseIterable, Identifiable, Hashable, Sendable {
    case mainStage = "메인 무대"
    case partner = "파트너"
    case indie = "인디게임"
    case smilegate = "스마일게이트 인디관"
    case miniGame = "미니게임 라운지"
    case outOfIndex = "OOI"
    case closeUp = "비버클로즈업"
    case specialPopup = "스페셜 팝업"
    case focusGroupTest = "FGT존"

    public var id: Self { self }
}

/// 바텀시트 "필요한 편의시설 찾기"에 보여 줄 편의시설 하나입니다.
public struct HomeAmenity: Identifiable, Hashable, Sendable {
    public let id: String
    public var kind: HomeAmenityKind
    /// 예: `1층 남자화장실`
    public var name: String
    /// 찾아가기 쉬운 위치 설명입니다. 예: `Y15부스 오른쪽 150m`
    public var locationHint: String
    /// 휴게실처럼 설명이 필요한 곳에만 넣습니다.
    public var detail: String?

    public init(id: String, kind: HomeAmenityKind, name: String, locationHint: String, detail: String? = nil) {
        self.id = id
        self.kind = kind
        self.name = name
        self.locationHint = locationHint
        self.detail = detail
    }
}

/// 편의시설 필터 칩이자 목록의 묶음 제목입니다.
public enum HomeAmenityKind: String, CaseIterable, Identifiable, Hashable, Sendable {
    case restroom = "화장실"
    case lounge = "휴게실"
    case nursingRoom = "수유실"
    case restaurant = "식당"
    /// 인포데스크, 리워드 존처럼 안내와 교환을 돕는 곳입니다.
    case support = "안내·지원"

    public var id: Self { self }
}

/// 바텀시트 맨 위의 `부스 / 편의시설` 선택입니다.
public enum HomeSheetSection: String, CaseIterable, Identifiable, Sendable {
    case booths = "부스"
    case amenities = "편의시설"

    public var id: Self { self }
}

/// 화면 아래 탭 막대의 탭입니다.
public enum HomeTab: String, CaseIterable, Identifiable, Sendable {
    case map = "지도"
    case review = "평론"
    case myRecord = "나의 기록"

    public var id: Self { self }
}

extension HomeBooth {
    /// 실제 부스 데이터가 준비되기 전까지 화면을 확인할 때 쓰는 예시 목록입니다.
    public static let samples: [HomeBooth] = [
        HomeBooth(id: "sample-y01", number: "Y01", name: "모스 라이트", genre: "호러", hall: "제1 전시관", kind: .indie),
        HomeBooth(id: "sample-b04", number: "B04", name: "오빗 포스트", genre: "어드벤처", hall: "제1 전시관", kind: .indie),
        HomeBooth(id: "sample-s01", number: "S01", name: "네온 드리프터", genre: "액션", hall: "제2 전시관", kind: .smilegate),
        HomeBooth(id: "sample-p03", number: "P03", name: "페이퍼 가든", genre: "퍼즐", hall: "제1 전시관", kind: .partner, isOpen: false),
        HomeBooth(id: "sample-o02", number: "O02", name: "딥 블루", genre: "시뮬레이션", hall: "제2 전시관", kind: .outOfIndex),
        HomeBooth(id: "sample-m01", number: "M01", name: "미니게임 라운지", genre: "캐주얼", hall: "제2 전시관", kind: .miniGame),
    ]
}

extension HomeAmenity {
    /// 실제 편의시설 데이터가 준비되기 전까지 화면을 확인할 때 쓰는 예시 목록입니다.
    public static let samples: [HomeAmenity] = [
        HomeAmenity(id: "restroom-1f-m", kind: .restroom, name: "1층 남자화장실", locationHint: "Y15부스 오른쪽 150m"),
        HomeAmenity(id: "restroom-1f-w", kind: .restroom, name: "1층 여자화장실", locationHint: "Y15부스 오른쪽 150m"),
        HomeAmenity(id: "lounge-creator", kind: .lounge, name: "크리에이터 라운지", locationHint: "1전시관 입구 왼쪽", detail: "잠시 쉬어 갈 수 있는 공간입니다."),
        HomeAmenity(id: "lounge-friends", kind: .lounge, name: "비버프렌즈 라운지", locationHint: "1전시관 입구 왼쪽", detail: "잠시 쉬어 갈 수 있는 공간입니다."),
        HomeAmenity(id: "nursing-1f", kind: .nursingRoom, name: "1층 수유실", locationHint: "로비 안내데스크 옆"),
        HomeAmenity(id: "info-desk", kind: .support, name: "인포데스크", locationHint: "로비 중앙"),
        HomeAmenity(id: "reward-zone", kind: .support, name: "리워드 존", locationHint: "2전시관 출구 앞", detail: "모은 스탬프를 리워드로 교환합니다."),
    ]
}
