import BeaverDesignSystem
import SwiftUI

struct ReviewFeedCardView: View {
    let published: PublishedReview
    var isFeatured = false

    private var game: CatalogGame? { Catalog.bundled.games.booth(published.review.gameNo) }

    var body: some View {
        VStack(alignment: .leading, spacing: isFeatured ? BeaverUI.Spacing._8 : BeaverUI.Spacing._4) {
            HStack(spacing: 2) {
                Image(systemName: "star.fill")
                    .font(.system(size: 21))
                    .foregroundStyle(BeaverUI.ColorToken.Rating.reviewGradient)
                    .frame(width: 23.3, height: 23.3)
                    .accessibilityHidden(true)
                Text(published.review.stars.formatted())
                    .beaverTypography(.body1)
                    .foregroundStyle(isFeatured
                        ? AnyShapeStyle(BeaverUI.ColorToken.primaryLight)
                        : AnyShapeStyle(BeaverUI.ColorToken.Rating.reviewGradient))
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("별 5개 중 \(published.review.stars)개")

            let comment = ReviewContentFilter.maskProfanity(in: published.review.text)
            Text(verbatim: "“\(comment)”")
                .beaverTypography(isFeatured ? .body2 : .caption1)
                .foregroundStyle(BeaverUI.ColorToken.Text.contentPrimary)
                .lineLimit(2, reservesSpace: !isFeatured)

            Text(game?.titleKo ?? "\(published.review.gameNo)번 부스")
                .beaverTypography(.caption1)
                .foregroundStyle(BeaverUI.ColorToken.Text.contentSecondary)
                .lineLimit(1)
        }
        .multilineTextAlignment(.leading)
        .padding(.horizontal, BeaverUI.Spacing._16)
        .padding(.vertical, BeaverUI.Spacing._24)
        .frame(maxWidth: .infinity, minHeight: 210, alignment: .bottomLeading)
        .background {
            ZStack {
                BeaverUI.ColorToken.Surface.reviewCardBacking
                if let game { GameArtBackgroundView(art: game.art) }
                let background = BeaverUI.ColorToken.Surface.background
                LinearGradient(stops: [
                    .init(color: background.opacity(0.1), location: 0),
                    .init(color: background, location: isFeatured ? 1 : 0.81667),
                ], startPoint: .top, endPoint: .bottom)
            }
        }
        .clipShape(.rect(cornerRadius: BeaverUI.Radius.bookSearch))
        .contentShape(.rect(cornerRadius: BeaverUI.Radius.bookSearch))
        .accessibilityElement(children: .combine)
    }
}
