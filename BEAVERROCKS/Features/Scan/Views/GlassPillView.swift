import BeaverDesignSystem
import SwiftUI

/// 뷰파인더 위에 떠 있는 유리 알약 ("간판 찾는 중", 안내 문구). `tinted`면 주요색(라임) 유리.
struct GlassPillView: View {
    /// 알약 글자.
    let text: String
    /// 글자 앞 아이콘 (SF Symbol).
    var systemImage: String?
    /// 글자 앞 주요색 8pt 점 (진행 중 표시).
    var showsDot = false
    /// 주요색 유리로 강조할지 (인식 완료).
    var tinted = false

    var body: some View {
        HStack(spacing: 6) {
            if showsDot {
                Circle()
                    .fill(BeaverUI.ColorToken.primaryLight)
                    .frame(width: 8, height: 8)
            }
            if let systemImage {
                Image(systemName: systemImage)
                    .font(.system(size: 14, weight: .bold))
            }
            Text(text)
                .lineLimit(1)
                .contentTransition(.opacity)
        }
        .beaverTypography(.caption1.weight(tinted ? .bold : .semibold), scaling: .fixed)
        .foregroundStyle(tinted ? BeaverUI.ColorToken.Button.primaryText : BeaverUI.ColorToken.neutralPrimary)
        .padding(.horizontal, 12)
        .frame(height: 32)
        .glassEffect(tinted ? .regular.tint(BeaverUI.ColorToken.primaryLight.opacity(0.85)) : .regular, in: .capsule)
    }
}
