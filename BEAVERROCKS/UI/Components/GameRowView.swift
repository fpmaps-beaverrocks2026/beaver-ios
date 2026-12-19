import BeaverDesignSystem
import SwiftUI

/// 목록의 게임 한 줄 (썸네일 + 제목 + 부스·팀 + 오른쪽 보조 표시).
struct GameRowView<Trailing: View>: View {
    /// 보여줄 게임.
    let game: CatalogGame
    /// 줄 오른쪽 끝에 붙일 보조 표시.
    @ViewBuilder var trailing: Trailing

    var body: some View {
        HStack(spacing: 14) {
            GameArtThumbnailView(art: game.art)
            VStack(alignment: .leading, spacing: 0) {
                Text(game.titleKo)
                    .beaverTypography(.body1.weight(.medium))
                    .foregroundStyle(BeaverUI.ColorToken.neutralPrimary)
                    .lineLimit(1)
                Text("부스 \(game.booth) · \(game.teamKo)")
                    .beaverTypography(.caption1)
                    .foregroundStyle(BeaverUI.ColorToken.neutralPrimary.opacity(0.66))
                    .lineLimit(1)
            }
            Spacer(minLength: 8)
            trailing
        }
    }
}
