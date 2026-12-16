import BeaverDesignSystem
import SwiftUI

struct MapBoothSelectionSheet: View {
    let booth: EventBooth
    let close: () -> Void
    let openGame: (CatalogGame) -> Void

    var body: some View {
        let game = booth.game

        VStack(alignment: .leading, spacing: BeaverUI.Spacing._12) {
            HStack(spacing: BeaverUI.Spacing._12) {
                if let game {
                    GameArtThumbnailView(art: game.art, size: 54)
                }

                VStack(alignment: .leading, spacing: BeaverUI.Spacing._4) {
                    Text("\(booth.hallName) · \(booth.code)")
                        .beaverTypography(.caption1)
                        .foregroundStyle(BeaverUI.ColorToken.Text.secondary)
                    Text(booth.title)
                        .beaverTypography(.title2.weight(.bold))
                        .foregroundStyle(BeaverUI.ColorToken.Text.primary)
                        .accessibilityAddTraits(.isHeader)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                Button(action: close) {
                    Image(systemName: "xmark")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(BeaverUI.ColorToken.Text.primary)
                        .frame(width: Theme.touchMinimum, height: Theme.touchMinimum)
                        .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("부스 정보 닫기")
            }

            if let subtitle = game?.coreKo, !subtitle.isEmpty {
                Text(subtitle)
                    .beaverTypography(.body2)
                    .foregroundStyle(BeaverUI.ColorToken.Text.secondary)
                    .lineLimit(2)
            } else if let subtitle = booth.subtitle {
                Text(subtitle)
                    .beaverTypography(.body2)
                    .foregroundStyle(BeaverUI.ColorToken.Text.secondary)
            }

            if let game {
                Button {
                    openGame(game)
                } label: {
                    Text("부스 상세 보기")
                        .beaverTypography(.body2.weight(.semibold))
                        .foregroundStyle(BeaverUI.ColorToken.Button.primaryText)
                        .frame(maxWidth: .infinity, minHeight: Theme.touchMinimum)
                        .background(BeaverUI.ColorToken.primaryLight, in: .capsule)
                }
                .buttonStyle(PressScaleButtonStyle())
            }
        }
        .padding(BeaverUI.Spacing._16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            let shape = RoundedRectangle(cornerRadius: 28)
            shape.fill(.ultraThinMaterial).overlay { shape.fill(BeaverUI.ColorToken.Surface.sheet) }
        }
        .contentShape(.rect(cornerRadius: 28))
        .simultaneousGesture(
            DragGesture().onEnded { value in
                if let game, Self.isDetailSwipe(value.translation) {
                    openGame(game)
                }
            },
            isEnabled: game != nil
        )
        .accessibilityIdentifier("map-booth-selection-sheet")
    }

    nonisolated static func isDetailSwipe(_ translation: CGSize) -> Bool {
        let upwardDistance = -translation.height
        return upwardDistance >= 50 && upwardDistance >= abs(translation.width) * 1.25
    }
}
