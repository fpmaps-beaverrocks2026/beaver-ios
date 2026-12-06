import SwiftUI

/// 피그마 Foundation의 비버락스 색입니다.
///
/// `BeaverUI.ColorToken`은 아직 이전 프로젝트(포북)의 연두색을 쓰고 있어서, 홈 화면은 이 값을 씁니다.
/// 디자인 시스템 색이 비버락스 색으로 바뀌면 이 파일을 지우고 `BeaverUI.ColorToken`으로 옮깁니다.
enum HomePalette {
    static let background = Color(homeHex: 0x141414)
    static let surface = Color(homeHex: 0x2A2A2A)
    static let surfaceDark = Color(homeHex: 0x282828)
    static let primaryLight = Color(homeHex: 0xE50914)
    static let primaryDark = Color(homeHex: 0x831010)
    static let textPrimary = Color(homeHex: 0xF5F5F5)
    static let textSecondary = Color(homeHex: 0xBDBDBD)
    static let textMuted = Color(homeHex: 0x707070)
    /// 편의시설 줄의 테두리처럼 바탕과 구분하는 선입니다.
    static let line = Color(homeHex: 0x5B5B5B)
    /// 부스 촬영하기 버튼은 빨강에서 밝은 빨강으로 이어지는 색을 씁니다.
    static let cameraGradient = LinearGradient(
        colors: [primaryLight, Color(homeHex: 0xFC5F67)],
        startPoint: .top,
        endPoint: .bottom
    )
}

private extension Color {
    init(homeHex hex: UInt32) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255
        )
    }
}
