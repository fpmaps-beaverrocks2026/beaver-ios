import BeaverDesignSystem
import SwiftUI

/// 필터 칩 하나의 모양. 고르면 옅은 주요색 바탕에 주요색 글자, 아니면 회색 바탕에 흰 글자.
/// 고른 바탕은 `FilterChipRow`가 칩 사이로 미끄러지게 따로 그린다.
struct FilterChipLabel: View {
    let title: String
    let isSelected: Bool

    var body: some View {
        Text(title)
            .font(.system(size: 15, weight: isSelected ? .semibold : .regular))
            .tracking(-0.23)
            .foregroundStyle(isSelected ? BeaverUI.ColorToken.Chip.selectedText : BeaverUI.ColorToken.Text.onOverlay)
            .lineLimit(1)
            .padding(.horizontal, BeaverUI.Spacing._10)
            .frame(height: Self.height)
            .contentShape(.capsule)
    }

    /// Hi-Fi 칩 높이.
    static let height: CGFloat = 28
    static let background = Color(uiColor: .tertiarySystemFill)
    static let selectedBackground = BeaverUI.ColorToken.primaryLight.opacity(61.0 / 255)
}

/// 필터 칩을 가로로 늘어놓고, 넘치면 가로로 스크롤한다.
///
/// 고르면 주요색 바탕이 이전 칩에서 새 칩으로 미끄러져 가고(`matchedGeometryEffect`),
/// 고른 칩이 가운데로 오도록 스크롤한 뒤 가벼운 햅틱을 준다 (iOS 분할 컨트롤 · App Store 필터와 같은 움직임).
struct FilterChipRow<Option: Hashable, Leading: View>: View {
    let options: [Option]
    let title: (Option) -> String
    @Binding var selection: Option
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// 칩 앞에 놓을 버튼 (예: 정렬 버튼).
    @ViewBuilder var leading: Leading
    @Namespace private var highlight

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal) {
                HStack(spacing: BeaverUI.Spacing._8) {
                    leading
                    ForEach(options, id: \.self) { option in
                        let isSelected = option == selection
                        Button {
                            withAnimation(Motion.resolved(Motion.settle, reduceMotion: reduceMotion)) { selection = option }
                        } label: {
                            FilterChipLabel(title: title(option), isSelected: isSelected)
                                .background {
                                    if isSelected {
                                        Capsule()
                                            .fill(FilterChipLabel.selectedBackground)
                                            .matchedGeometryEffect(id: "highlight", in: highlight)
                                    } else {
                                        Capsule().fill(FilterChipLabel.background)
                                    }
                                }
                        }
                        .buttonStyle(PressScaleButtonStyle())
                        .id(option)
                        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
                    }
                }
            }
            .scrollIndicators(.hidden)
            .scrollClipDisabled()
            .onChange(of: selection) { _, new in
                withAnimation(Motion.resolved(Motion.settle, reduceMotion: reduceMotion)) { proxy.scrollTo(new, anchor: .center) }
            }
        }
        .sensoryFeedback(.selection, trigger: selection)
    }
}

extension FilterChipRow where Leading == EmptyView {
    init(options: [Option], title: @escaping (Option) -> String, selection: Binding<Option>) {
        self.init(options: options, title: title, selection: selection) { EmptyView() }
    }
}

/// 누르는 동안 살짝 작아지고 어두워지는 버튼 (칩 · 원형 아이콘 버튼 · 카드).
/// 눌림 상태를 버튼 바깥으로 알려 주는 버튼 모양. 버튼 위에 얹힌 다른 버튼까지 함께 반응시킬 때 쓴다.
struct PressReportingButtonStyle: ButtonStyle {
    @Binding var isPressed: Bool

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .onChange(of: configuration.isPressed) { _, pressed in isPressed = pressed }
    }
}

struct PressScaleButtonStyle: ButtonStyle {
    /// 눌렸을 때 크기. 넓은 카드는 0.98처럼 조금만 줄인다.
    var pressedScale: CGFloat = 0.95

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .modifier(PressableModifier(isPressed: configuration.isPressed, pressedScale: pressedScale))
    }
}
