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
            .beaverTypography(.body2.weight(kind == .primary ? .medium : .regular))
            .foregroundStyle(kind == .primary ? BeaverUI.ColorToken.Button.primaryText : BeaverUI.ColorToken.Button.secondaryText)
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            .padding(.horizontal, BeaverUI.Spacing._16)
            .frame(maxWidth: .infinity, minHeight: Self.height)
            .background {
                Capsule()
                    .fill(kind == .primary ? BeaverUI.ColorToken.Button.primaryGradient : BeaverUI.ColorToken.Button.secondaryGradient)
                    // 위쪽 가장자리에 옅은 빛 (Hi-Fi의 유리 느낌).
                    .overlay {
                        Capsule().strokeBorder(
                            LinearGradient(colors: [.white.opacity(0.22), .white.opacity(0)],
                                           startPoint: .top, endPoint: .center),
                            lineWidth: 1)
                    }
            }
            .contentShape(.capsule)
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .brightness(configuration.isPressed ? -0.06 : 0)
            .opacity(isEnabled ? 1 : 0.6)
            .animation(.smooth(duration: 0.18), value: configuration.isPressed)
    }
}

/// 아이콘과 글자 사이를 Hi-Fi처럼 넓게 띄운다.
private struct ActionLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: BeaverUI.Spacing._10) {
            configuration.icon
                .font(.system(size: 20, weight: .regular))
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
