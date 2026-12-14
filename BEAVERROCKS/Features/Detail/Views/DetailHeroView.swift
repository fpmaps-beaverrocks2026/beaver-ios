import BeaverDesignSystem
import SwiftUI

struct DetailHeroView: View {
    let game: CatalogGame
    let matchPercent: Int?

    var body: some View {
        GameArtBackgroundView(art: game.art)
            .frame(height: 120)
            .overlay {
                LinearGradient(
                    stops: [
                        .init(color: .black.opacity(0.7), location: 0),
                        .init(color: .black.opacity(0.3), location: 0.42308)
                    ],
                    startPoint: .leading,
                    endPoint: .trailing
                )
            }
            .overlay(alignment: .bottomLeading) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(game.titleKo)
                        .beaverTypography(.title1)
                        .foregroundStyle(BoothScreenColors.primaryText)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                    Text(game.boothDetailSubtitle)
                        .beaverTypography(.caption1)
                        .foregroundStyle(BoothScreenColors.secondaryText)
                        .lineLimit(1)
                }
                .padding(BeaverUI.Spacing._16)
                .accessibilityElement(children: .combine)
            }
            .overlay(alignment: .topTrailing) {
                if let matchPercent {
                    Text(matchPercent, format: .number)
                        .beaverTypography(.caption2)
                        .foregroundStyle(BoothScreenColors.primaryText)
                        .padding(BeaverUI.Spacing._8)
                        .background(Self.matchBadge, in: .rect(cornerRadius: 12))
                        .padding(BeaverUI.Spacing._12)
                        .accessibilityLabel("간판 일치도 \(matchPercent)퍼센트")
                }
            }
            .clipShape(.rect(cornerRadius: BeaverUI.Radius.bookSearch))
    }

    private static let matchBadge = Color(red: 34 / 255, green: 197 / 255, blue: 94 / 255)
}
