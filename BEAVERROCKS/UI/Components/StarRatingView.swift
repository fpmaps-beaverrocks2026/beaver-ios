import BeaverDesignSystem
import SwiftUI

/// 별 다섯 개 점수. 채운 별은 주요색, 빈 별은 회색. `showsLabel`이면 「4/5」를 붙인다.
struct StarRatingView: View {
    /// 채울 별 개수 (0~5).
    let stars: Int
    /// 별 한 개 크기.
    var size: CGFloat = 17
    /// 별 사이 간격.
    var spacing: CGFloat = 5
    /// 오른쪽에 「n/5」를 붙일지.
    var showsLabel = true

    static let maximum = 5

    var body: some View {
        HStack(spacing: spacing) {
            ForEach(0..<Self.maximum, id: \.self) { index in
                Image(systemName: "star.fill")
                    .font(.system(size: size))
                    .foregroundStyle(index < stars ? BeaverUI.ColorToken.Rating.filled : BeaverUI.ColorToken.Rating.empty)
            }
            if showsLabel {
                Text("\(stars)/\(Self.maximum)")
                    .beaverTypography(.caption2.weight(.semibold))
                    .foregroundStyle(BeaverUI.ColorToken.Text.primary)
                    .monospacedDigit()
                    .padding(.leading, 2)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("별 \(Self.maximum)개 중 \(stars)개")
    }
}

extension Review {
    /// 0~100 점수를 별 0~5개로 바꾼다.
    var stars: Int { min(StarRatingView.maximum, max(0, Int((Double(score) / 20).rounded()))) }
}

#Preview {
    VStack(spacing: 16) {
        StarRatingView(stars: 5)
        StarRatingView(stars: 0, size: 36, spacing: 12, showsLabel: false)
    }
    .padding()
    .background(BeaverUI.ColorToken.Surface.background)
}
