import BeaverDesignSystem
import SwiftUI

struct MapBoothGridCard: View {
    let game: CatalogGame
    let openGame: () -> Void
    let findBooth: () -> Void

    var body: some View {
        Button(action: openGame) {
            VStack(alignment: .leading, spacing: 0) {
                GameArtBackgroundView(art: game.art)
                    .aspectRatio(278.0 / 120.0, contentMode: .fit)
                    .overlay { BoothBannerMetrics.imageScrim }
                    .accessibilityHidden(true)
                Text(game.titleKo)
                    .beaverTypography(.caption2.weight(.semibold))
                    .lineLimit(2, reservesSpace: true)
                    .fixedSize(horizontal: false, vertical: true)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .topLeading)
                    .padding(.horizontal, 4)
                    .padding(.top, 4)
                Text(game.displayBooth)
                    .beaverTypography(.caption2, scaling: .fixed)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                    .foregroundStyle(BeaverUI.ColorToken.Text.onOverlaySecondary)
                    .padding(.leading, 4)
                    .padding(.trailing, 30)
                    .frame(height: 30, alignment: .leading)
            }
            .background(BeaverUI.ColorToken.Surface.card)
            .clipShape(.rect(cornerRadius: BoothBannerMetrics.cornerRadius * 0.5))
        }
        .buttonStyle(PressScaleButtonStyle(pressedScale: 0.98))
        .foregroundStyle(BeaverUI.ColorToken.Text.onOverlay)
        .accessibilityLabel("\(game.titleKo), \(game.cardLocationSummary)")
        .accessibilityHint("부스 정보를 엽니다")
        .overlay(alignment: .bottomTrailing) {
            Button(action: findBooth) {
                Image(systemName: "arrow.turn.up.right")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(BeaverUI.ColorToken.Text.onOverlay)
                    .frame(width: 24, height: 24)
                    .background(BeaverUI.ColorToken.primaryLight, in: .rect(cornerRadius: 8))
                    .frame(width: 30, height: 30)
                    .contentShape(.rect)
            }
            .buttonStyle(PressScaleButtonStyle())
            .accessibilityLabel("\(game.titleKo) 찾아가기")
        }
    }
}
