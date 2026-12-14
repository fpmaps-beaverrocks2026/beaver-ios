import BeaverDesignSystem
import SwiftUI

struct StampCellView: View {
    let game: CatalogGame
    let isVisited: Bool

    private let cornerRadius: CGFloat = 15

    /// 도면 코드는 구역 글자와 두 자리 번호로 줄인다.
    private var boothNumber: String {
        let code = game.displayBooth
        guard let zone = code.first, zone.isLetter, let number = Int(code.dropFirst()) else { return code }
        return "\(zone)\(number < 10 ? "0" : "")\(number)"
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
                            .beaverTypography(.caption1.weight(.medium), scaling: .fixed)
                            .foregroundStyle(BeaverUI.ColorToken.Text.contentSecondary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                            .padding(.horizontal, BeaverUI.Spacing._4)
                    }
            }
        }
        .aspectRatio(1, contentMode: .fit)
        .contentShape(.rect(cornerRadius: cornerRadius))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("부스 \(boothNumber) \(game.titleKo)")
        .accessibilityValue(isVisited ? "방문 완료" : "방문 전")
    }
}
