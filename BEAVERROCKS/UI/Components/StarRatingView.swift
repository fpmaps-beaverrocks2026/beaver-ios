import BeaverDesignSystem
import SwiftUI

/// 별 다섯 개 점수. 채운 별은 주요색, 빈 별은 회색. `showsLabel`이면 「4/5」를 붙인다.
struct StarRatingView: View {
    /// 채울 별 개수 (0~5).
    let stars: Int
    /// 별 한 개 크기.
    var size: CGFloat = 25.48
    /// 별 사이 간격.
    var spacing: CGFloat = -1.96
    /// 오른쪽에 「n/5」를 붙일지.
    var showsLabel = true
    var filledStyle: AnyShapeStyle?

    static let maximum = 5

    var body: some View {
        HStack(spacing: 2) {
            HStack(spacing: spacing) {
                ForEach(0..<Self.maximum, id: \.self) { index in
                    RatingStarGlyph(isFilled: index < stars, filledStyle: filledStyle)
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
        .frame(minHeight: 25.5)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("별 \(Self.maximum)개 중 \(stars)개")
    }
}

struct RatingStarGlyph: View {
    let isFilled: Bool
    var filledStyle: AnyShapeStyle?
    var emptyColor = BeaverUI.ColorToken.Rating.empty

    var body: some View {
        GeometryReader { geometry in
            let cardFill = RadialGradient(
                colors: [Color(red: 1, green: 117 / 255, blue: 117 / 255), BeaverUI.ColorToken.primaryLight],
                center: UnitPoint(x: 0.32, y: 0.33),
                startRadius: 0,
                endRadius: geometry.size.width * 0.6974
            )
            RatingStarShape()
                .fill(isFilled ? filledStyle ?? AnyShapeStyle(cardFill) : AnyShapeStyle(emptyColor))
        }
        .aspectRatio(1, contentMode: .fit)
        .accessibilityHidden(true)
    }
}

private struct RatingStarShape: Shape {
    func path(in rect: CGRect) -> Path {
        let outerRadius = min(rect.width, rect.height) / 2
        let cornerRadius = min(0.94, outerRadius * 0.2)
        let vertices = (0..<10).map { index in
            let angle = CGFloat(index) * .pi / 5 - .pi / 2
            let radius = index.isMultiple(of: 2) ? outerRadius : outerRadius * 0.382
            return CGPoint(x: rect.midX + cos(angle) * radius, y: rect.midY + sin(angle) * radius)
        }
        let first = vertices[0]
        let last = vertices[vertices.count - 1]
        return Path { path in
            path.move(to: CGPoint(x: (last.x + first.x) / 2, y: (last.y + first.y) / 2))
            for index in vertices.indices {
                path.addArc(tangent1End: vertices[index], tangent2End: vertices[(index + 1) % vertices.count],
                            radius: cornerRadius)
            }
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
