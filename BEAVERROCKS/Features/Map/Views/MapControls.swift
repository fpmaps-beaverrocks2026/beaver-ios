import BeaverDesignSystem
import IndoorMapComponents
import SwiftUI

struct MapZoomButtons: View {
    @Binding var request: IndoorMapZoomRequest

    var body: some View {
        VStack(spacing: 0) {
            zoomButton("지도 확대", symbol: "plus", scale: 1.35)
            Rectangle()
                .fill(BeaverUI.ColorToken.glassBackground)
                .frame(width: 48, height: 1)
            zoomButton("지도 축소", symbol: "minus", scale: 1 / 1.35)
        }
        .foregroundStyle(BeaverUI.ColorToken.neutralPrimary)
        .glassEffect(.regular.tint(BeaverUI.ColorToken.glassBackground),
                     in: .rect(cornerRadius: BeaverUI.Radius.mapActionButton))
        .accessibilityElement(children: .contain)
    }

    private func zoomButton(_ title: String, symbol: String, scale: Double) -> some View {
        Button {
            request = IndoorMapZoomRequest(id: request.id &+ 1, scale: scale)
        } label: {
            Label(title, systemImage: symbol)
                .labelStyle(.iconOnly)
                .font(.system(size: 10, weight: .medium))
                .frame(width: 48, height: 33.5)
                .contentShape(.rect)
        }
        .buttonStyle(PressScaleButtonStyle())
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
