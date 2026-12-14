import BeaverDesignSystem
import SwiftUI

/// 별 다섯 개 점수. 채운 별은 주요색, 빈 별은 회색. `showsLabel`이면 「4/5」를 붙인다.
struct StarRatingView: View {
    /// 채울 별 개수 (0~5).
    let stars: Int
    /// 별 한 개 크기.
    var size: CGFloat = 20
    /// 별 사이 간격.
    var spacing: CGFloat = 4
    /// 오른쪽에 「n/5」를 붙일지.
    var showsLabel = true

    static let maximum = 5

    var body: some View {
        HStack(spacing: BeaverUI.Spacing._4) {
            HStack(spacing: spacing) {
                ForEach(0..<Self.maximum, id: \.self) { index in
                    RatingStarGlyph(isFilled: index < stars)
                        .frame(width: size, height: size)
                }
            }
            if showsLabel {
                Text("\(stars)/\(Self.maximum)")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(BoothScreenColors.primaryText)
                    .monospacedDigit()
            }
        }
        .padding(.vertical, 2)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("별 \(Self.maximum)개 중 \(stars)개")
    }
}

struct RatingStarGlyph: View {
    let isFilled: Bool

    var body: some View {
        Group {
            if isFilled {
                Canvas { context, size in
                    let points = Self.outline.map { CGPoint(x: $0.x * size.width, y: $0.y * size.height) }
                    let center = CGPoint(x: size.width / 2, y: size.height * 0.51)

                    context.fill(Self.polygon(points), with: .color(BeaverUI.ColorToken.Rating.filled))
                    for index in [0, 2, 4, 6, 8] {
                        let facet = [center, points[(index + 9) % 10], points[index]]
                        context.fill(Self.polygon(facet), with: .color(BeaverUI.ColorToken.primaryLight))
                    }
                }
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

    private static let outline: [CGPoint] = [
        .init(x: 0.50, y: 0.02), .init(x: 0.62, y: 0.37), .init(x: 1.00, y: 0.37),
        .init(x: 0.70, y: 0.60), .init(x: 0.82, y: 0.97), .init(x: 0.50, y: 0.75),
        .init(x: 0.18, y: 0.97), .init(x: 0.30, y: 0.60), .init(x: 0.00, y: 0.37),
        .init(x: 0.38, y: 0.37)
    ]

    private static func polygon(_ points: [CGPoint]) -> Path {
        Path { path in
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
