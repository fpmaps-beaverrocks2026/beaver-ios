import BeaverDesignSystem
import SwiftUI

/// 방문한 부스에 붙는 작은 주요색(라임) 체크.
struct VisitedCheckView: View {
    /// 원 지름(pt). 체크 표시는 그 절반 크기.
    var size: CGFloat = 18

    var body: some View {
        Image(systemName: "checkmark")
            .font(.system(size: size * 0.5, weight: .heavy))
            .foregroundStyle(BeaverUI.ColorToken.Button.primaryText)
            .frame(width: size, height: size)
            .background(BeaverUI.ColorToken.primaryLight, in: .circle)
            .overlay(Circle().strokeBorder(BeaverUI.ColorToken.neutralDark, lineWidth: 1.5))
            .accessibilityHidden(true)
    }
}
