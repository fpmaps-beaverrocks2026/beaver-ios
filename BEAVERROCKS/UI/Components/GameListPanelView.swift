import BeaverDesignSystem
import SwiftUI

/// 옅은 흰 바탕 패널 안에 게임 줄들을 구분선과 함께 나열한다.
struct GameListPanelView<Item, Trailing: View>: View {
    /// 나열할 항목. 게임 그 자체이거나 (게임, 방문 시각)처럼 게임을 품은 값이다.
    let items: [Item]
    /// 항목에서 게임을 꺼내는 방법.
    let game: (Item) -> CatalogGame
    /// 줄을 눌렀을 때 그 게임을 넘긴다.
    let onSelect: (CatalogGame) -> Void
    /// 줄 오른쪽에 붙일 보조 표시 (화살표, 방문 시각 등).
    @ViewBuilder var trailing: (Item) -> Trailing

    var body: some View {
        LazyVStack(spacing: 0) {
            ForEach(items.indices, id: \.self) { index in
                let item = items[index]
                if index > 0 {
                    BeaverUI.ColorPrimitive.Grayscale._800
                        .frame(height: 1)
                        .padding(.leading, 14 + Theme.listThumbnail + 14)
                }
                Button {
                    onSelect(game(item))
                } label: {
                    GameRowView(game: game(item)) { trailing(item) }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)
                        .contentShape(.rect)
                }
                .buttonStyle(.plain)
            }
        }
        .background(.white.opacity(0.07), in: .rect(cornerRadius: Theme.cardRadius))
        .overlay(RoundedRectangle(cornerRadius: Theme.cardRadius).strokeBorder(.white.opacity(0.06)))
    }
}
