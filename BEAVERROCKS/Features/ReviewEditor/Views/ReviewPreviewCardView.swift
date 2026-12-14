import BeaverDesignSystem
import SwiftUI

/// 다른 관람객에게 보일 평론 미리보기: 등급 색 점수 박스, 등급, 「나 · 방금 · 등급 설명」, 한 줄 평, 고른 태그.
struct ReviewPreviewCardView: View {
    let score: Int
    let grade: ReviewGrade
    let text: String
    let tags: [ReviewTag]
    var byline = "나 · 방금"

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 14) {
                Text("\(score)")
                    .beaverTypography(.title1.weight(.bold), scaling: .fixed)
                    .monospacedDigit()
                    .contentTransition(.numericText(value: Double(score)))
                    .foregroundStyle(scoreForeground)
                    .frame(width: 64, height: 64)
                    .background(scoreBackground, in: .rect(cornerRadius: 16))
                VStack(alignment: .leading, spacing: 4) {
                    Text(grade.title)
                        .font(.system(size: 20, weight: .bold))
                        .foregroundStyle(BeaverUI.ColorToken.neutralPrimary)
                    Text(verbatim: "\(byline) · \(grade.summary)")
                        .beaverTypography(.caption1)
                        .foregroundStyle(BeaverUI.ColorPrimitive.Grayscale._400)
                }
            }

            Group {
                if text.isEmpty {
                    Text("한 줄 평을 쓰면 여기에 보여요")
                        .foregroundStyle(BeaverUI.ColorPrimitive.Grayscale._500)
                } else {
                    Text(verbatim: ReviewContentFilter.maskProfanity(in: text))
                        .foregroundStyle(BeaverUI.ColorToken.neutralPrimary)
                }
            }
            .beaverTypography(.body2.weight(.regular))
            .fixedSize(horizontal: false, vertical: true)

            if !tags.isEmpty {
                Text("좋았던 점 · \(tags.map(\.title).joined(separator: ", "))")
                    .beaverTypography(.caption1.weight(.semibold))
                    .foregroundStyle(BeaverUI.ColorToken.primaryLight)
            }
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(BeaverUI.ColorPrimitive.Grayscale._800, in: .rect(cornerRadius: Theme.cardRadius))
        // 등급이 바뀌면 점수 박스 색이 튀지 않고 바뀐다.
        .motion(Motion.settle, value: grade)
        .accessibilityElement(children: .combine)
    }

    /// 걸작 · 호평은 주요색(빨강), 보통은 밝은 회색, 혹평은 어두운 회색 박스.
    private var scoreBackground: Color {
        switch grade {
        case .masterpiece, .acclaimed: BeaverUI.ColorToken.primaryLight
        case .average: BeaverUI.ColorToken.neutralPrimary
        case .panned: BeaverUI.ColorPrimitive.Grayscale._600
        }
    }

    /// 주요색 박스 위 글자는 흰색, 밝은 박스 위 글자는 어두운 색, 어두운 박스 위 글자는 밝은 색.
    private var scoreForeground: Color {
        switch grade {
        case .masterpiece, .acclaimed: BeaverUI.ColorToken.Button.primaryText
        case .average: BeaverUI.ColorToken.neutralDark
        case .panned: BeaverUI.ColorToken.neutralPrimary
        }
    }
}
