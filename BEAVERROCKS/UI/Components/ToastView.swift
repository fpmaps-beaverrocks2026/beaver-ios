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
        overlay(alignment: .bottom) {
            if let message {
                ToastView(message: message)
                    .padding(.bottom, 24)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(.snappy, value: message)
    }
}
