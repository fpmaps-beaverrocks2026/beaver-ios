import IndoorMapComponents

extension SetecMapArea {
    /// 공식 웹 행사 안내 문구. 리워드존은 B토큰 교환소 문구를 사용한다.
    var detailDescription: String {
        switch self {
        case .creatorLounge:
            "전시 참가팀과 창작자를 위한 휴식 공간입니다."
        case .beaverFriendsLounge:
            "비버롹스 공식 팬 크리에이터인 비버프렌즈를 위한 휴식 및 교류 공간입니다."
        case .mainStage:
            "게임 토크쇼, 특별 공연, 미니게임, 사인회 및 시상식이 진행되는 공간입니다."
        case .fgtZone:
            "참가자가 게임을 직접 플레이하고 설문과 피드백을 제공하는 게임 테스트 공간입니다."
        case .rewardZone:
            "퀘스트북에 모은 스탬프를 B토큰으로 교환하는 공간입니다."
        case .smilegateIndieHall:
            "스마일게이트의 인디게임 지원 프로그램을 만나고, STOVE 게임 체험과 비버피처드 투표에 참여할 수 있는 공간입니다."
        }
    }
}
