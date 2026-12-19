import BeaverDesignSystem
import SwiftUI

/// 장르·플랫폼 같은 태그. 단색 surface 바탕 (유리 위에서는 `onGlass`로 반투명 흰색).
struct ChipView: View {
    /// 칩에 보여줄 글자.
    let text: String
    /// 글자 앞에 붙일 SF Symbol 이름 (없으면 글자만).
    var systemImage: String?
    /// 작은 칩 (높이 22, 결과 시트용). 기본은 높이 30.
    var small = false
    /// 유리 위에 놓일 때 true. 단색 surface 대신 반투명 흰 바탕을 쓴다.
    var onGlass = false

    var body: some View {
        HStack(spacing: 4) {
            if let systemImage {
                Image(systemName: systemImage)
                    .imageScale(.small)
            }
            Text(text)
                .lineLimit(1)
        }
        .beaverTypography(small ? .caption2.weight(.semibold) : .caption1.weight(.medium), scaling: .fixed)
        .foregroundStyle(BeaverUI.ColorToken.neutralPrimary)
        .padding(.horizontal, small ? 8 : 12)
        .frame(height: small ? 22 : 30)
        .background(onGlass ? Color.white.opacity(0.1) : BeaverUI.ColorPrimitive.Grayscale._700, in: .capsule)
    }
}
