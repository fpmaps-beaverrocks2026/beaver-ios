import BeaverDesignSystem
import IndoorMapComponents
import SwiftUI

struct MapAreaSelectionSheet: View {
    let area: SetecMapArea
    let close: () -> Void

    var body: some View {
        MapSelectionCard(verticalPadding: BeaverUI.Spacing._12) {
            VStack(alignment: .leading, spacing: BeaverUI.Spacing._10) {
                Text(area.title)
                    .beaverTypography(.body1)
                    .foregroundStyle(BeaverUI.ColorToken.Text.primary)
                    .accessibilityAddTraits(.isHeader)
                Text(area.detailDescription)
                    .beaverTypography(.caption2)
                    .foregroundStyle(BeaverUI.ColorToken.Text.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .contentShape(.rect(cornerRadius: BeaverUI.Radius.bottomSheet))
        .gesture(DragGesture(minimumDistance: 12).onEnded { value in
            let drag = value.translation
            if drag.height > abs(drag.width), value.predictedEndTranslation.height > 44 {
                close()
            }
        })
        .accessibilityElement(children: .combine)
        .accessibilityAction(.escape, close)
        .accessibilityIdentifier("map-area-selection-sheet")
    }
}
