import BeaverDesignSystem
import IndoorMapComponents
import SwiftUI

struct MapZoomButtons: View {
    @Binding var request: IndoorMapZoomRequest
    @Environment(\.displayScale) private var displayScale

    var body: some View {
        VStack(spacing: 0) {
            zoomButton("지도 확대", symbol: "+", scale: 1.35)
            zoomButton("지도 축소", symbol: "-", scale: 1 / 1.35)
        }
        .foregroundStyle(BeaverUI.ColorToken.neutralPrimary)
        .overlay(alignment: .center) {
            Rectangle()
                .fill(BeaverUI.ColorToken.neutralPrimary.opacity(0.24))
                .frame(height: 1 / displayScale)
                .allowsHitTesting(false)
        }
        .glassEffect(.clear.tint(BeaverUI.ColorToken.glassBackground),
                     in: .rect(cornerRadius: BeaverUI.Radius.floorAmenitiesToggle))
        .shadow(color: .black.opacity(0.1), radius: 2.5, x: 1, y: 1)
        .accessibilityElement(children: .contain)
    }

    private func zoomButton(_ title: String, symbol: String, scale: Double) -> some View {
        Button {
            request = IndoorMapZoomRequest(id: request.id &+ 1, scale: scale)
        } label: {
            Text(symbol)
                .beaverTypography(.caption1.weight(.regular), scaling: .fixed)
                .frame(width: 49, height: 34)
                .contentShape(.rect)
        }
        .buttonStyle(PressScaleButtonStyle())
        .accessibilityLabel(title)
    }
}

struct MapHallChip: View {
    let title: String
    var interactive = false

    var body: some View {
        Text(title)
            .beaverTypography(.caption2, scaling: .fixed)
            .foregroundStyle(BeaverUI.ColorToken.neutralPrimary)
            .padding(.horizontal, BeaverUI.Spacing._16)
            .padding(.vertical, BeaverUI.Spacing._10)
            .glassEffect(.regular.tint(BeaverUI.ColorToken.glassBackground).interactive(interactive),
                         in: .rect(cornerRadius: BeaverUI.Radius.floorAmenitiesToggle))
    }
}
