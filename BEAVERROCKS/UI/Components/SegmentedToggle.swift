import BeaverDesignSystem
import SwiftUI

/// 캡슐 안에서 두세 칸 중 하나를 고르는 토글.
struct SegmentedToggle<Option: Hashable>: View {
    enum Appearance {
        case map, system
    }

    /// 칸 목록 (순서대로).
    let options: [Option]
    /// 칸 이름.
    let title: (Option) -> String
    /// 고른 칸.
    @Binding var selection: Option
    var appearance: Appearance = .map
    @Namespace private var thumb
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: appearance == .system ? BeaverUI.Spacing._4 : 0) {
            ForEach(options, id: \.self) { option in
                let isSelected = option == selection
                Button {
                    withAnimation(Motion.resolved(Motion.settle, reduceMotion: reduceMotion)) { selection = option }
                } label: {
                    segmentLabel(title(option), isSelected: isSelected)
                        .frame(maxWidth: .infinity, minHeight: 28)
                        .background {
                            if isSelected {
                                Capsule()
                                    .fill(appearance == .system ? .white.opacity(0.27) : BeaverUI.ColorToken.Surface.segmentThumb)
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
        .background(trackColor, in: .capsule)
    }

    @ViewBuilder
    private func segmentLabel(_ title: String, isSelected: Bool) -> some View {
        if appearance == .system {
            Text(title)
                .font(.system(size: 13.33, weight: isSelected ? .semibold : .medium))
                .tracking(-0.08)
                .foregroundStyle(.white)
        } else {
            Text(title)
                .beaverTypography(.caption1.weight(.semibold), scaling: .fixed)
                .foregroundStyle(BeaverUI.ColorToken.Text.primary)
        }
    }

    private var trackColor: Color {
        switch appearance {
        case .map: BeaverUI.ColorToken.Surface.segmentTrack
        case .system: Color(red: 118.0 / 255, green: 118.0 / 255, blue: 128.0 / 255).opacity(0.24)
        }
    }
}
