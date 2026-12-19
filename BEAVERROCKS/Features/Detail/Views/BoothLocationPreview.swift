import BeaverDesignSystem
import IndoorMapComponents
import SwiftUI

struct BoothLocationPreview: View {
    let booth: EventBooth

    var body: some View {
        SetecBoothLocationMap(
            unitID: booth.unitID,
            booths: EventBooth.mapBooths,
            exhibitionHall: booth.hall
        ) {
            locationPin
        }
        .frame(height: 156)
        .frame(maxWidth: .infinity)
        .background(BeaverUI.ColorToken.Surface.card)
        .clipShape(.rect(cornerRadius: BeaverUI.Radius.bookSearch))
        .allowsHitTesting(false)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("부스 위치 지도")
        .accessibilityValue("\(booth.hallName) \(booth.code)")
    }

    private var locationPin: some View {
        let size = CGSize(width: 18, height: 24)
        let inset: CGFloat = 0.75
        let strokeWidth: CGFloat = 0.75
        let diameter = size.width - 2 * inset
        let outline = IndoorMapPinShape()
        return outline
            .fill(BeaverUI.ColorToken.Pin.endBackgroundFill)
            .overlay {
                outline.stroke(BeaverUI.ColorToken.Pin.endStroke,
                               style: StrokeStyle(lineWidth: strokeWidth, lineJoin: .round))
            }
            .overlay(alignment: .top) {
                Text("위치")
                    .beaverTypography(.caption2.size(6).weight(.medium), scaling: .fixed)
                    .foregroundStyle(BeaverUI.ColorToken.Pin.text)
                    .frame(height: diameter)
            }
            .frame(width: diameter, height: size.height - 2 * inset)
            .padding(inset)
            // 테두리까지 포함한 꼬리 끝을 지도 중앙에 맞춘다.
            .offset(y: -size.height / 2 + inset - strokeWidth / 2)
    }
}
