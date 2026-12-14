import BeaverDesignSystem
import SwiftUI

struct StampCellView: View {
    let game: CatalogGame
    let isVisited: Bool

    private let cornerRadius: CGFloat = 15

    /// 지도에서 쓰는 번호를 가져와 한 자리에는 0을 붙인다.
    private var boothNumber: String {
        guard let label = game.eventBooth?.mapBooth.label else { return game.booth }
        return label.count == 1 && Int(label) != nil ? "0\(label)" : label
    }

    var body: some View {
        GeometryReader { geometry in
            if isVisited {
                GameArtThumbnailView(art: game.art, size: geometry.size.width, cornerRadius: cornerRadius)
            } else {
                RoundedRectangle(cornerRadius: cornerRadius)
                    .strokeBorder(BeaverUI.ColorToken.Surface.outline, style: StrokeStyle(lineWidth: 2, dash: [4, 4]))
                    .overlay {
                        Text(boothNumber)
                            .beaverTypography(.body2, scaling: .fixed)
                            .foregroundStyle(BeaverUI.ColorToken.Text.secondary)
                    }
            }
        }
        .aspectRatio(1, contentMode: .fit)
        .contentShape(.rect(cornerRadius: cornerRadius))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("부스 \(game.displayBooth) \(game.titleKo)")
        .accessibilityValue(isVisited ? "방문 완료" : "방문 전")
    }
}
