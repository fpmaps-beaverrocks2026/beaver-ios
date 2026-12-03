import BeaverDesignSystem
import SwiftUI

/// 결과 시트 맨 위: 제목 + 한 줄 설명.
struct SheetHeaderView: View {
    /// 시트 제목.
    let title: String
    /// 제목 아래 한 줄 설명.
    let subtitle: String

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .beaverTypography(.body1.weight(.bold))
                .foregroundStyle(.white)
            Text(subtitle)
                .beaverTypography(.caption1)
                .foregroundStyle(BeaverUI.ColorToken.neutralTertiary)
                .contentTransition(.opacity)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}
