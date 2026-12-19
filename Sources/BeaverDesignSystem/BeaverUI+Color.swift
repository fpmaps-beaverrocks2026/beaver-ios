import SwiftUI

extension BeaverUI {
    /// 흰색부터 검정까지의 회색과 주요 강조색을 밝기별로 모아 둡니다.
    ///
    /// 지정된 색을 밝기별로 골라야 할 때는 `BeaverUI.ColorPrimitive.Grayscale._900`처럼 꺼내 씁니다.
    public enum ColorPrimitive {
        public enum Grayscale {
            public static let _0 = Color(beaverHex: 0xFFFFFF)
            public static let _25 = Color(beaverHex: 0xF9F9F9)
            public static let _50 = Color(beaverHex: 0xF3F3F3)
            public static let _100 = Color(beaverHex: 0xE7E7E7)
            public static let _200 = Color(beaverHex: 0xDBDBDB)
            public static let _250 = Color(beaverHex: 0xD9D9D9)
            public static let _300 = Color(beaverHex: 0xB6B6B6)
            public static let _400 = Color(beaverHex: 0x999999)
            public static let _500 = Color(beaverHex: 0x777777)
            public static let _600 = Color(beaverHex: 0x555555)
            public static let _700 = Color(beaverHex: 0x333333)
            public static let _800 = Color(beaverHex: 0x2B2B2B)
            public static let _900 = Color(beaverHex: 0x242424)
            public static let _1000 = Color(beaverHex: 0x1D1D1D)
            public static let _1100 = Color(beaverHex: 0x121212)
            public static let black = Color(beaverHex: 0x000000)
        }

        /// 주요 강조색(빨강). 버튼, 별점, 선택된 칩에 쓴다.
        public enum Primary {
            public static let _100 = Color(beaverHex: 0xFDE6E7)
            public static let _200 = Color(beaverHex: 0xFAB8BB)
            public static let _300 = Color(beaverHex: 0xF5737A)
            public static let _400 = Color(beaverHex: 0xF0454E)
            public static let _500 = Color(beaverHex: 0xE50914)
            public static let _600 = Color(beaverHex: 0xC70811)
            public static let _700 = Color(beaverHex: 0x9E060E)
            public static let _800 = Color(beaverHex: 0x6E040A)
            public static let _900 = Color(beaverHex: 0x450307)
        }
    }

    /// 글자, 버튼, 입력 칸처럼 화면에서 맡은 역할에 따라 색을 고릅니다.
    ///
    /// 강조색이 필요한 곳에는 아래처럼 이름으로 색을 골라 적용합니다.
    ///
    /// ```swift
    /// Image(systemName: "star.fill")
    ///     .foregroundStyle(BeaverUI.ColorToken.primaryLight)
    /// ```
    public enum ColorToken {
        private typealias Gray = ColorPrimitive.Grayscale
        private typealias Primary = ColorPrimitive.Primary

        public static let neutralDark = Gray._1100
        public static let neutralPrimary = Gray._25
        public static let neutralSecondary = Gray._50
        public static let neutralTertiary = Gray._250
        public static let primaryLight = Primary._500
        public static let primaryDark = Primary._600
        public static let glassBackground = Gray._400.opacity(0.17)
        public static let textAvailable = Color(beaverHex: 0x34C759)
        public static let textUnavailable = Color(beaverHex: 0xFF383C)

        public enum RouteBar {
            public static let background = Gray._500
            public static let walkIconText = Gray._200
            public static let elevatorIconText = Gray._0
            public static let walkIconFill = Gray._600
            public static let walkIconStroke = Gray._700
            public static let walkGuideText = Gray._300
            public static let elevatorGuideText = Color(beaverHex: 0x005207)
        }

        public enum Tabbar {
            public static let pressedBackground = ColorToken.neutralDark
            public static let darkOverlay = Gray.black
        }

        public enum BookDetails {
            public static let background = Gray._900.opacity(0.8)
            public static let textPlace = Gray._100
            public static let textDistance = Gray._200
            public static let textAuthor = ColorToken.neutralTertiary
            public static let textStory = Gray._300
        }

        public enum MapIndicator {
            public static let text = ColorToken.neutralTertiary
        }

        public enum Button {
            public static let primaryBackground = ColorToken.primaryLight
            /// 주요 버튼 배경 그라데이션 (위 → 아래로 밝아진다).
            public static let primaryGradient = LinearGradient(
                colors: [Color(beaverHex: 0xDB0D17), Color(beaverHex: 0xF9525A)], startPoint: .top, endPoint: .bottom)
            /// 보조 버튼 배경 그라데이션 (「방문했어요」).
            public static let secondaryGradient = LinearGradient(
                colors: [Color(beaverHex: 0x4D4D4D), Color(beaverHex: 0x464646)], startPoint: .top, endPoint: .bottom)
            /// 보조 버튼 글자 (Hi-Fi #C2C2C2).
            public static let secondaryText = Color(beaverHex: 0xC2C2C2)
            public static let primaryText = Gray._0
            public static let primaryBacking = Gray._0
            public static let neutralBackground = Gray._700
            public static let neutralText = ColorToken.neutralPrimary
            public static let neutralBacking = ColorToken.neutralSecondary
            public static let neutralShadow = Gray._400.opacity(0.17)
            public static let disabledBackground = Gray._700
            public static let disabledText = Gray._500
            public static let effectDark = Gray._900
            public static let effectLight = Gray._100
        }

        public enum BookSelection {
            public static let itemBackground = Gray._800
            public static let itemTextAuthor = ColorToken.neutralTertiary
            public static let itemBorder = Gray._600
            public static let checkboxItemBorder = Gray._300
        }

        public enum Chip {
            public static let neutralBackground = Gray._900
            /// 고르지 않은 필터 칩 바탕 (Hi-Fi #3B3B3D, 85%).
            public static let filterBackground = Color(beaverHex: 0x3B3B3D).opacity(0.85)
            /// 고른 필터 칩 바탕 (Hi-Fi #5B1D1E, 85%)과 글자.
            public static let selectedBackground = Color(beaverHex: 0x5B1D1E).opacity(0.85)
            public static let selectedText = Primary._500
        }

        /// 카드, 시트, 탭처럼 바탕 위에 겹쳐 놓는 면의 색.
        public enum Surface {
            /// 화면 바탕 (Hi-Fi #141414).
            public static let background = Color(beaverHex: 0x141414)
            /// 평론 카드처럼 바탕 위에 놓이는 카드 (Hi-Fi #282828).
            public static let card = Color(beaverHex: 0x282828)
            /// 지도 위 아래쪽 시트 (Hi-Fi #242424, 80%. 아래 지도가 흐리게 비친다).
            public static let sheet = Gray._900.opacity(0.8)
            /// 시트 손잡이 (Hi-Fi #2A2A2A).
            public static let sheetHandle = Color(beaverHex: 0x2A2A2A)
            /// 시트 안의 구분 토글 바탕 (Hi-Fi #3B3B3F, 85%).
            public static let segmentTrack = Color(beaverHex: 0x3B3B3F).opacity(0.85)
            /// 구분 토글에서 고른 칸 (Hi-Fi #747476, 90%).
            public static let segmentThumb = Color(beaverHex: 0x747476).opacity(0.9)
            /// 테두리만 있는 목록 줄의 선 (Hi-Fi #5B5B5B).
            public static let outline = Color(beaverHex: 0x5B5B5B)
            /// 「방문했어요」처럼 덜 강조한 버튼 바탕 (Hi-Fi #494949).
            public static let secondaryButton = Color(beaverHex: 0x494949)
        }

        /// 제목, 본문, 보조 설명 글자 색.
        public enum Text {
            public static let primary = Gray._25
            /// 보조 글자 (Hi-Fi #C2C2C2).
            public static let secondary = Color(beaverHex: 0xC2C2C2)
            /// 고르지 않은 탭처럼 흐린 글자 (Hi-Fi #5F5F5F).
            public static let tertiary = Color(beaverHex: 0x5F5F5F)
        }

        public enum Label {
            /// 유리 검색창 아이콘 색 (`Constants.LabelsVibrantPrimary`).
            public static let vibrantPrimary = Color(beaverHex: 0x1A1A1A)
        }

        public enum SearchBar {
            public static let icon = Label.vibrantPrimary
        }

        /// 별점 색.
        public enum Rating {
            /// 채운 별 (Hi-Fi #F24B50).
            public static let filled = Color(beaverHex: 0xF24B50)
            /// 빈 별 (Hi-Fi #454545).
            public static let empty = Color(beaverHex: 0x454545)
        }

        public enum BookSticker {
            public static let bottomColor = Color(beaverHex: 0x4D71FF)
            public static let background = Gray._200
            public static let textTop = Gray.black
            public static let textMiddle = Gray._700
            public static let textLarge = Gray._0
        }

        public enum Pin {
            public static let startBackgroundFill = Color(beaverHex: 0x08C66A)
            public static let startStroke = Color(beaverHex: 0x087F4A)
            public static let endBackgroundFill = Color(beaverHex: 0xC83434)
            public static let endStroke = Color(beaverHex: 0x7D2121)
            public static let facilityBackgroundFill = Gray._0
            public static let facilityStroke = Gray._400
            public static let facilityIcon = Gray._900
            public static let text = Gray._0
        }

        public static let recommendationBackground = Primary._600.opacity(0.6)

        public static let accent = Primary._500

        public enum Field {
            public static let background = Gray._900
            public static let caption = Gray._500
            public static let actionTint = Gray._700
            public static let disabledBackground = Color(beaverHex: 0x161616)
            public static let disabledText = Gray._400
        }

        public static let fillsSecondary = Color(uiColor: .secondarySystemFill)
    }
}

extension BeaverUI.ColorToken.Text {
    public static let onOverlay = Color(beaverHex: 0xF5F5F5)
    public static let onOverlaySecondary = Color(beaverHex: 0xBDBDBD)
}

extension BeaverUI.ColorToken.Button {
    public static let routePrimaryGradient = LinearGradient(
        colors: [Color(beaverHex: 0xD90712), Color(beaverHex: 0xFA5860)],
        startPoint: .top, endPoint: .bottom
    )
}

private extension Color {
    init(beaverHex hex: UInt32) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255
        )
    }
}

extension BeaverUI.ColorToken.Text {
    public static let contentPrimary = Color(beaverHex: 0xF5F5F5)
    public static let contentSecondary = Color(beaverHex: 0xBDBDBD)
}

extension BeaverUI.ColorToken.Surface {
    public static let reviewCardBacking = Color(beaverHex: 0x444444)
}

extension BeaverUI.ColorToken.Button {
    public static let writeReviewGradient = LinearGradient(
        colors: [Color(beaverHex: 0xD90712), Color(beaverHex: 0xFA5860)],
        startPoint: .top,
        endPoint: .bottom
    )
}

extension BeaverUI.ColorToken.Rating {
    public static let reviewGradient = EllipticalGradient(
        colors: [BeaverUI.ColorToken.primaryLight, Color(beaverHex: 0xFF7E84)],
        center: UnitPoint(x: 0.32, y: 0.33),
        endRadiusFraction: 0.9
    )
}
