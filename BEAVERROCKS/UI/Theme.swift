import BeaverDesignSystem
import SwiftUI

/// BeaverUI(패키지 `BeaverDesignSystem`)에 없는 이 앱만의 치수.
/// 색·글자·공용 간격은 `BeaverUI.ColorToken`, `.beaverTypography(_:)`, `BeaverUI.Spacing`, `BeaverUI.Radius`를 쓴다.
enum Theme {
    // MARK: - 여백 · 크기

    /// 버튼의 최소 터치 높이 (HIG 기준 44).
    static let touchMinimum: CGFloat = 44
    /// iOS 기본 떠 있는 탭 바의 화면 좌우 여백. 화면 위에 떠 있는 바(지도 검색창)도 같은 여백을 쓴다.
    static let floatingBarSide: CGFloat = 21
    /// 지도 검색창 높이 (Hi-Fi 48).
    static let searchBarHeight: CGFloat = 48
    /// 지도 위에 떠 있는 검색창 · 시트의 화면 좌우 여백 (Hi-Fi 16, 너비 370).
    static let mapFloatingSide: CGFloat = 16

    // MARK: - 라운드

    /// 진행 카드 · 목록 패널.
    static let cardRadius: CGFloat = 22
    /// 스캔 화면 뷰파인더.
    static let viewfinderRadius: CGFloat = 28
    /// 부스 상세 대표 이미지.
    static let heroRadius: CGFloat = 24
    /// 부스 상세 통계 패널.
    static let panelRadius: CGFloat = 16

    // MARK: - 썸네일

    /// 목록 한 줄, 인식 결과, 스탬프 북 칸.
    static let listThumbnail: CGFloat = 48
    /// 스캔 결과 시트의 게임 이미지.
    static let resultThumbnail: CGFloat = 72
    /// 스탬프 북 한 칸.
    static let stampCell: CGFloat = 60
}
