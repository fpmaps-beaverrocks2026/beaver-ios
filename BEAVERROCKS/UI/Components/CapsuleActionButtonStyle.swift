import BeaverDesignSystem
import SwiftUI

/// 화면 아래쪽에 나란히 놓는 큰 캡슐 버튼 (「방문했어요」, 「부스 찾아가기」).
/// `.primary`는 빨간 그라데이션에 흰 글자, `.secondary`는 회색 바탕에 흐린 글자.
struct CapsuleActionButtonStyle: ButtonStyle {
    enum Kind {
        case primary, secondary
    }

    let kind: Kind
    @Environment(\.isEnabled) private var isEnabled

    /// Hi-Fi 버튼 높이.
    static let height: CGFloat = 48

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .labelStyle(ActionLabelStyle())
            .beaverTypography(.body2)
            .foregroundStyle(kind == .primary ? BeaverUI.ColorToken.Button.primaryText : BoothScreenColors.secondaryText)
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            .padding(.horizontal, BeaverUI.Spacing._12)
            .frame(maxWidth: .infinity, minHeight: Self.height)
            .background {
                Capsule()
                    .fill(kind == .primary ? Self.primaryGradient : Self.secondaryGradient)
            }
            .contentShape(.capsule)
            // 넓은 버튼은 조금만 줄인다 (같은 비율이면 가장자리가 너무 많이 움직인다).
            .modifier(PressableModifier(isPressed: configuration.isPressed, pressedScale: 0.97))
            .opacity(isEnabled || kind == .secondary ? 1 : 0.6)
    }

    private static let primaryGradient = LinearGradient(
        colors: [Color(red: 217 / 255, green: 7 / 255, blue: 18 / 255),
                 Color(red: 250 / 255, green: 88 / 255, blue: 96 / 255)],
        startPoint: .top, endPoint: .bottom
    )

    private static let secondaryGradient = LinearGradient(
        colors: [Color(white: 78 / 255), BeaverUI.ColorToken.Rating.empty],
        startPoint: .top, endPoint: .bottom
    )
}

/// 아이콘과 글자 사이를 Hi-Fi처럼 넓게 띄운다.
private struct ActionLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: BeaverUI.Spacing._8) {
            configuration.icon
                .font(.system(size: 22))
                .frame(width: 24, height: 24)
            configuration.title
        }
    }
}

extension ButtonStyle where Self == CapsuleActionButtonStyle {
    /// 빨간 주요 캡슐 버튼.
    static var capsulePrimary: Self { CapsuleActionButtonStyle(kind: .primary) }
    /// 회색 보조 캡슐 버튼.
    static var capsuleSecondary: Self { CapsuleActionButtonStyle(kind: .secondary) }
}
