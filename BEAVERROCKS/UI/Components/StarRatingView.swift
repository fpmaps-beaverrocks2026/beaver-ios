import BeaverDesignSystem
import SwiftUI

/// 별 다섯 개 점수. 채운 별은 주요색, 빈 별은 회색. `showsLabel`이면 「4/5」를 붙인다.
struct StarRatingView: View {
    /// 채울 별 개수 (0~5).
    let stars: Int
    /// 별 한 개 크기.
    var size: CGFloat = 19
    /// 별 사이 간격.
    var spacing: CGFloat = 4.5
    /// 오른쪽에 「n/5」를 붙일지.
    var showsLabel = true

    static let maximum = 5

    var body: some View {
        HStack(spacing: 2) {
            HStack(spacing: spacing) {
                ForEach(0..<Self.maximum, id: \.self) { index in
                    RatingStarGlyph(isFilled: index < stars)
                        .frame(width: size, height: size)
                }
            }
            if showsLabel {
                Text("\(stars)/\(Self.maximum)")
                    .font(.system(size: 11, weight: .semibold))
                    .tracking(0.06)
                    .foregroundStyle(BoothScreenColors.primaryText)
                    .monospacedDigit()
            }
        }
        .padding(.horizontal, 3)
        .frame(minHeight: 25.5)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("별 \(Self.maximum)개 중 \(stars)개")
    }
}

struct RatingStarGlyph: View {
    let isFilled: Bool

    var body: some View {
        Group {
            if isFilled {
                RatingStarShape().fill(Self.filledGradient)
            } else {
                Image(systemName: "star.fill")
                    .resizable()
                    .scaledToFit()
                    .foregroundStyle(BeaverUI.ColorToken.Rating.empty)
            }
        }
        .aspectRatio(1, contentMode: .fit)
        .accessibilityHidden(true)
    }

    private static let filledGradient = LinearGradient(
        colors: [BeaverUI.ColorToken.primaryDark, BeaverUI.ColorToken.Rating.filled, Color(red: 1, green: 0.40, blue: 0.41)],
        startPoint: .topLeading, endPoint: .bottomTrailing
    )
}

private struct RatingStarShape: Shape {
    private static let outline: [CGPoint] = [
        .init(x: 0.50, y: 0.02), .init(x: 0.62, y: 0.37), .init(x: 1.00, y: 0.37),
        .init(x: 0.70, y: 0.60), .init(x: 0.82, y: 0.97), .init(x: 0.50, y: 0.75),
        .init(x: 0.18, y: 0.97), .init(x: 0.30, y: 0.60), .init(x: 0.00, y: 0.37),
        .init(x: 0.38, y: 0.37)
    ]

    func path(in rect: CGRect) -> Path {
        Path { path in
            let points = Self.outline.map { point in
                CGPoint(x: rect.minX + point.x * rect.width, y: rect.minY + point.y * rect.height)
            }
            path.addLines(points)
            path.closeSubpath()
        }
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
