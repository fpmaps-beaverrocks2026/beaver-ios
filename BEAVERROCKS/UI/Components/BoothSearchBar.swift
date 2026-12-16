import BeaverDesignSystem
import SwiftUI

struct BoothSearchBar<Field: View, Buttons: View>: View {
    @ViewBuilder var field: Field
    @ViewBuilder var buttons: Buttons

    var body: some View {
        HStack(spacing: 2) {
            field
            HStack(spacing: 0) { buttons }
        }
        .font(.system(size: 17))
        .foregroundStyle(BeaverUI.ColorToken.Text.onOverlay)
        .frame(height: Theme.searchBarHeight)
        .glassEffect(.regular.tint(BeaverUI.ColorToken.glassBackground).interactive(), in: .capsule)
    }
}

struct BoothSearchBarField<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: "magnifyingglass")
                .boothSearchSymbol()
                .accessibilityHidden(true)
            content
        }
        .padding(.leading, 12)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .contentShape(.rect)
    }
}

struct BoothSearchBarButton: View {
    let symbol: String
    let title: String
    var isActive = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .boothSearchSymbol(isActive: isActive)
                .frame(width: Theme.touchMinimum, height: Theme.touchMinimum)
                .contentShape(.rect)
        }
        .buttonStyle(PressScaleButtonStyle())
        .accessibilityLabel(title)
    }
}

private extension Image {
    func boothSearchSymbol(isActive: Bool = false) -> some View {
        self
            .font(.system(size: 17))
            .foregroundStyle(isActive ? BeaverUI.ColorToken.accent : BeaverUI.ColorToken.SearchBar.icon)
            .blendMode(isActive ? .normal : .plusLighter)
    }
}
