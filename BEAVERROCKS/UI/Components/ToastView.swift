import BeaverDesignSystem
import SwiftUI

/// 화면 아래쪽에 잠깐 떠 있는 유리 알림 (「평론을 등록했어요」).
struct ToastView: View {
    let message: String

    var body: some View {
        Label(message, systemImage: "checkmark.circle.fill")
            .beaverTypography(.body2.weight(.semibold))
            .foregroundStyle(BeaverUI.ColorToken.neutralPrimary)
            .symbolRenderingMode(.palette)
            .padding(.horizontal, 18)
            .frame(height: 48)
            .glassEffect(.regular, in: .capsule)
            .accessibilityAddTraits(.isStaticText)
    }
}

extension View {
    /// `message`가 있으면 아래쪽에 토스트를 띄운다.
    func toast(_ message: String?) -> some View {
        modifier(ToastModifier(message: message))
    }
}

/// 토스트는 아래에서 살짝 떠오르며 나타나고(관성 없는 알림이라 튀지 않는다), 사라질 때는 더 빨리 흐려진다.
private struct ToastModifier: ViewModifier {
    let message: String?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .overlay(alignment: .bottom) {
                if let message {
                    ToastView(message: message)
                        .padding(.bottom, 24)
                        .transition(.arrive(from: .bottom, reduceMotion: reduceMotion))
                }
            }
            .motion(Motion.present, value: message)
    }
}
