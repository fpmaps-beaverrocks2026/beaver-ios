import BeaverDesignSystem
import IndoorMapComponents
import SwiftUI

struct BoothLocationPreview: View {
    let booth: EventBooth

    var body: some View {
        SetecIndoorMapView(
            highlightedUnitID: booth.unitID,
            booths: EventBooth.mapBooths,
            exhibitionHall: booth.hall
        )
        .frame(height: 156)
        .frame(maxWidth: .infinity)
        .background(BeaverUI.ColorToken.Surface.card)
        .overlay {
            // 핀 끝을 지도가 가운데에 맞춘 부스에 댄다.
            locationPin.offset(y: -12)
        }
        .clipShape(.rect(cornerRadius: BeaverUI.Radius.bookSearch))
        .allowsHitTesting(false)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("부스 위치 지도")
        .accessibilityValue("\(booth.hallName) \(booth.code)")
    }

    private var locationPin: some View {
        BoothLocationPin()
            .fill(BeaverUI.ColorToken.Pin.endBackgroundFill)
            .overlay {
                BoothLocationPin().stroke(BeaverUI.ColorToken.Pin.endStroke, lineWidth: 0.75)
            }
            .overlay(alignment: .top) {
                Text("위치")
                    .beaverTypography(.caption2.size(6).weight(.medium), scaling: .fixed)
                    .foregroundStyle(BeaverUI.ColorToken.Pin.text)
                    .padding(.top, 5)
            }
            .frame(width: 18, height: 24)
    }
}

private struct BoothLocationPin: Shape {
    func path(in rect: CGRect) -> Path {
        let left = rect.minX + 0.75
        let right = rect.maxX - 0.75
        let top = rect.minY + 0.75
        let middle = rect.minY + rect.width / 2
        let tip = CGPoint(x: rect.midX, y: rect.maxY - 0.75)

        return Path { path in
            path.move(to: tip)
            path.addQuadCurve(to: CGPoint(x: left, y: middle),
                              control: CGPoint(x: left, y: rect.midY + 3))
            path.addQuadCurve(to: CGPoint(x: rect.midX, y: top),
                              control: CGPoint(x: left, y: top))
            path.addQuadCurve(to: CGPoint(x: right, y: middle),
                              control: CGPoint(x: right, y: top))
            path.addQuadCurve(to: tip, control: CGPoint(x: right, y: rect.midY + 3))
            path.closeSubpath()
        }
    }
}
