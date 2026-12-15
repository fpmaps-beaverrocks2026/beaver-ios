import Foundation

/// SETEC 지도에서 상세 정보를 열 수 있는 행사 구역입니다.
public nonisolated enum SetecMapArea: CaseIterable, Equatable, Sendable {
    case creatorLounge, beaverFriendsLounge, mainStage, fgtZone, rewardZone, smilegateIndieHall

    public var unitID: UUID {
        switch self {
        case .creatorLounge: UUID(uuidString: "415465a4-3247-4734-a6cb-d7582ebb80e2")!
        case .beaverFriendsLounge: UUID(uuidString: "045a128e-0eaa-4f28-924f-20972342b4a1")!
        case .mainStage: UUID(uuidString: "31c47358-645c-4eb2-80c3-7efb373a130d")!
        case .fgtZone: UUID(uuidString: "72f793ed-7772-4aac-8444-b098ff1981ab")!
        case .rewardZone: UUID(uuidString: "a9f5e526-f411-472f-a5fa-5a63da5d1f6e")!
        case .smilegateIndieHall: UUID(uuidString: "978452d4-574b-47a5-a3ee-3eebc21213ef")!
        }
    }

    public var title: String {
        switch self {
        case .creatorLounge: "크리에이터 라운지"
        case .beaverFriendsLounge: "비버프렌즈 라운지"
        case .mainStage: "메인 무대"
        case .fgtZone: "FGT존"
        case .rewardZone: "리워드존"
        case .smilegateIndieHall: "스마일게이트 인디관"
        }
    }

    var label: String {
        switch self {
        case .creatorLounge: "크리에이터\n라운지"
        case .beaverFriendsLounge: "비버프렌즈\n라운지"
        case .fgtZone: "FGT"
        case .smilegateIndieHall: "스마일게이트\n인디관"
        default: title
        }
    }

    var selectionLabel: String {
        switch self {
        case .creatorLounge, .beaverFriendsLounge: title
        default: label
        }
    }
}
