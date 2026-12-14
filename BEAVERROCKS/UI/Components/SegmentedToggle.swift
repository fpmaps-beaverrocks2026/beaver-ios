import BeaverDesignSystem
import SwiftUI

/// 캡슐 안에서 두세 칸 중 하나를 고르는 토글 (지도 시트의 부스 · 편의시설).
struct SegmentedToggle<Option: Hashable>: View {
    /// 칸 목록 (순서대로).
    let options: [Option]
    /// 칸 이름.
    let title: (Option) -> String
    /// 고른 칸.
    @Binding var selection: Option
    @Namespace private var thumb
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: 0) {
            ForEach(options, id: \.self) { option in
                let isSelected = option == selection
                Button {
                    withAnimation(Motion.resolved(Motion.settle, reduceMotion: reduceMotion)) { selection = option }
                } label: {
                    Text(title(option))
                        .beaverTypography(.caption1.weight(.semibold), scaling: .fixed)
                        .foregroundStyle(BeaverUI.ColorToken.Text.primary)
                        .frame(maxWidth: .infinity, minHeight: 28)
                        .background {
                            if isSelected {
                                Capsule()
                                    .fill(BeaverUI.ColorToken.Surface.segmentThumb)
                                    .matchedGeometryEffect(id: "thumb", in: thumb)
                            }
                        }
                        .contentShape(.capsule)
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isSelected ? [.isSelected] : [])
            }
        }
        // Hi-Fi: 높이 32, 고른 칸은 안쪽으로 2pt.
        .padding(2)
        .background(BeaverUI.ColorToken.Surface.segmentTrack, in: .capsule)
    }
}
