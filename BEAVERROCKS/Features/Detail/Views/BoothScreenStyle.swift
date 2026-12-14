import BeaverDesignSystem
import SwiftUI

enum BoothScreenColors {
    static let primaryText = Color(red: 245 / 255, green: 245 / 255, blue: 245 / 255)
    static let secondaryText = Color(red: 189 / 255, green: 189 / 255, blue: 189 / 255)
}

struct BoothScreenHeader: View {
    let title: String
    var canGoBack = true
    let onBack: () -> Void

    var body: some View {
        Text(title)
            .font(.headline)
            .tracking(-0.34)
            .foregroundStyle(BeaverUI.ColorToken.neutralPrimary)
            .lineLimit(1)
            .padding(.horizontal, 68)
            .frame(maxWidth: .infinity, minHeight: 48)
            .accessibilityAddTraits(.isHeader)
            .overlay(alignment: .leading) {
                BeaverUI.GlassIconButton("뒤로", systemImage: "chevron.left", symbolSize: 22, action: onBack)
                    .background(BeaverUI.ColorToken.glassBackground, in: .circle)
                    .disabled(!canGoBack)
                    .padding(.leading, BeaverUI.Spacing._16)
            }
    }
}

extension CatalogGame {
    var boothDetailSubtitle: String {
        let hall = eventBooth.map { "제\($0.hall.rawValue) 전시관" }
        return [hall, displayBooth, genres.first].compactMap { $0 }.joined(separator: " · ")
    }
}
