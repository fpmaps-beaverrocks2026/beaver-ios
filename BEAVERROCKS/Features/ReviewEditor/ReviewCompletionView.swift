import BeaverDesignSystem
import SwiftUI

struct ReviewCompletionView: View {
    let game: CatalogGame
    let review: Review
    let receipt: ReviewSaveReceipt
    let onBack: () -> Void
    let onContinue: () -> Void
    let onBrowse: () -> Void
    @State private var showsReceipt = false

    var body: some View {
        VStack(spacing: 0) {
            ReviewEditorBackButton(circled: false, action: onBack)
                .frame(maxWidth: .infinity, alignment: .leading)
                .overlay(alignment: .trailing) {
                    Button("Firebase 저장 확인", systemImage: "info.circle") { showsReceipt = true }
                        .labelStyle(.iconOnly)
                        .font(.system(size: 19))
                        .frame(width: 44, height: 44)
                        .contentShape(.rect)
                        .buttonStyle(PressScaleButtonStyle())
                }
                .padding(.horizontal, 14)

            GeometryReader { geometry in
                ScrollView {
                    VStack(alignment: .leading, spacing: 25) {
                        badge
                            .frame(maxWidth: .infinity)
                        Spacer(minLength: 0)
                        reviewSummary
                    }
                    .frame(minHeight: max(0, geometry.size.height - 30))
                    .padding(.horizontal, 30)
                    .padding(.vertical, 15)
                    .frame(maxWidth: 520)
                    .frame(maxWidth: .infinity)
                }
                .scrollBounceBehavior(.basedOnSize)
            }

            VStack(spacing: 9) {
                Button("다음 탐색으로 넘어가기", action: onContinue)
                    .buttonStyle(.capsulePrimary)
                Button(action: onBrowse) {
                    Text("부스 평론 둘러 보기")
                        .font(.subheadline)
                        .underline()
                        .foregroundStyle(BeaverUI.ColorToken.Text.secondary)
                        .frame(minHeight: 44)
                        .contentShape(.rect)
                }
                // 글자 링크는 크기를 그대로 두고 어두워지기만 한다.
                .buttonStyle(PressScaleButtonStyle(pressedScale: 1))
            }
            .padding(.horizontal, 16)
            .padding(.top, 12)
        }
        .background {
            completionBackground
                .ignoresSafeArea()
                .accessibilityHidden(true)
        }
        .sheet(isPresented: $showsReceipt) {
            VStack(alignment: .leading, spacing: 12) {
                Text("Firebase 저장 확인").font(.headline)
                Text("Firestore에서 저장 응답을 받았어요. 콘솔에서 아래 문서의 updatedAt과 내용을 확인할 수 있어요.")
                Text("프로젝트 \(receipt.projectID)")
                Text(receipt.documentPath).font(.footnote.monospaced())
                    .textSelection(.enabled)
            }
            .padding(24)
            .frame(maxWidth: .infinity, alignment: .leading)
            .presentationDetents([.medium])
        }
    }

    private var badge: some View {
        Circle()
            .fill(
                LinearGradient(
                    colors: [Color(red: 0.27, green: 0.07, blue: 0.07), Color(red: 0.31, green: 0.15, blue: 0.13)],
                    startPoint: .topTrailing, endPoint: .bottomLeading
                )
            )
            .overlay {
                Circle()
                    .fill(.white.opacity(0.035))
                    .overlay { Circle().strokeBorder(.white.opacity(0.15), lineWidth: 1) }
                    .padding(30)
            }
            .overlay {
                ViewThatFits(in: .horizontal) {
                    StarRatingView(stars: review.stars, size: 43, spacing: 5, showsLabel: false)
                    StarRatingView(stars: review.stars, size: 29, spacing: 4, showsLabel: false)
                }
                .padding(18)
            }
            .frame(maxWidth: 310)
    }

    private var reviewSummary: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(verbatim: ReviewContentFilter.maskProfanity(in: review.text))
                .font(.body)
                .fixedSize(horizontal: false, vertical: true)
            Text(verbatim: ReviewContentFilter.maskProfanity(in: review.displayAuthor))
                .font(.caption)
                .foregroundStyle(BeaverUI.ColorToken.Text.secondary)
            Text(game.titleKo)
                .font(.title3.weight(.semibold))
                .padding(.top, 12)
        }
        .accessibilityElement(children: .combine)
    }

    private var completionBackground: some View {
        ZStack {
            LinearGradient(
                colors: [BeaverUI.ColorToken.Surface.background, Color(red: 0.27, green: 0.11, blue: 0.11)],
                startPoint: .top, endPoint: .bottomTrailing
            )
            Canvas { context, size in
                let tile: CGFloat = 39
                for row in 0..<4 {
                    for column in 0...row {
                        let x = CGFloat(column + 1) * (tile + 7)
                        let y = CGFloat(row) * (tile + 7)
                        let cornerTile = CGRect(x: x - 60, y: size.height - y - tile - 25, width: tile, height: tile)
                        let oppositeTile = CGRect(x: size.width - x + 13, y: y + 36, width: tile, height: tile)
                        for rect in [cornerTile, oppositeTile] {
                            context.fill(Path(roundedRect: rect, cornerRadius: 6), with: .color(BeaverUI.ColorToken.primaryLight.opacity(0.09)))
                        }
                    }
                }
            }
        }
    }
}
