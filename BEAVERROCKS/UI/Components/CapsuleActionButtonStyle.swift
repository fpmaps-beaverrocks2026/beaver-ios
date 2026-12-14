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
            .foregroundStyle(kind == .primary ? BoothScreenColors.primaryText : BoothScreenColors.secondaryText)
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            .padding(.horizontal, BeaverUI.Spacing._12)
            .frame(maxWidth: .infinity, minHeight: Self.height)
            .background { background }
            .contentShape(.capsule)
            // 넓은 버튼은 조금만 줄인다 (같은 비율이면 가장자리가 너무 많이 움직인다).
            .modifier(PressableModifier(isPressed: configuration.isPressed, pressedScale: 0.97))
            .opacity(isEnabled || kind == .secondary ? 1 : 0.6)
    }

    @ViewBuilder
    private var background: some View {
        if kind == .primary, let gradient = Self.primaryGradient {
            Canvas { context, size in
                context.withCGContext { context in
                    context.drawLinearGradient(gradient, start: .zero, end: CGPoint(x: 0, y: size.height), options: [])
                }
            }
            .clipShape(.capsule)
        } else if kind == .primary {
            Capsule().fill(BeaverUI.ColorToken.Button.primaryGradient)
        } else {
            Capsule().fill(Self.secondaryGradient)
        }
    }

    // Figma와 같은 sRGB 공간에서 #D90712 → #FA5860 사이를 보간한다.
    private static let primaryGradient = CGGradient(
        colorSpace: CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB(),
        colorComponents: [217 / 255, 7 / 255, 18 / 255, 1, 250 / 255, 88 / 255, 96 / 255, 1],
        locations: nil,
        count: 2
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
