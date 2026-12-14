import BeaverDesignSystem
import SwiftUI

/// 글자 탭을 같은 너비로 나누고 고른 탭 위에 밝은 선을 긋는 탭 바 (부스 상세의 평론 · 게임 안내).
///
/// 탭을 바꾸면 밝은 선만 미끄러져 가고, 글자 · 아래 내용은 애니메이션 없이 바로 바뀐다
/// (누를 때 흐려지거나 내용이 겹쳐 보이며 깜빡이지 않게).
struct UnderlineTabBar<Tab: Hashable>: View {
    /// 탭 목록 (순서대로).
    let tabs: [Tab]
    /// 탭 이름.
    let title: (Tab) -> String
    /// 고른 탭.
    @Binding var selection: Tab

    private var selectedIndex: Int { tabs.firstIndex(of: selection) ?? 0 }

    var body: some View {
        HStack(spacing: 0) {
            ForEach(tabs, id: \.self) { tab in
                let isSelected = tab == selection
                Button {
                    // 내용은 애니메이션 없이 바꾼다. 선은 아래 `.animation`이 따로 움직인다.
                    var transaction = Transaction()
                    transaction.disablesAnimations = true
                    withTransaction(transaction) { selection = tab }
                } label: {
                    Text(title(tab))
                        .beaverTypography(.caption2.weight(isSelected ? .medium : .regular))
                        .foregroundStyle(isSelected ? BeaverUI.ColorToken.Text.primary : BeaverUI.ColorToken.Text.tertiary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                        // Hi-Fi: 선 아래 34pt 높이의 글자 칸.
                        .frame(maxWidth: .infinity, minHeight: 34)
                        .padding(.top, 2)
                        .contentShape(.rect)
                }
                .buttonStyle(StaticButtonStyle())
                .accessibilityAddTraits(isSelected ? [.isSelected] : [])
            }
        }
        .overlay(alignment: .top) {
            GeometryReader { geometry in
                let width = geometry.size.width / CGFloat(max(tabs.count, 1))
                ZStack(alignment: .topLeading) {
                    Rectangle().fill(BeaverUI.ColorPrimitive.Grayscale._600)
                        .frame(height: 1)
                    Rectangle().fill(BeaverUI.ColorToken.Text.primary)
                        .frame(width: width, height: 2)
                        .offset(x: width * CGFloat(selectedIndex))
                        // 탭으로 바뀐 상태라 튀지 않고 멈춘다.
                        .motion(Motion.settle, value: selectedIndex)
                }
            }
            .frame(height: 2)
            .allowsHitTesting(false)
        }
        .sensoryFeedback(.selection, trigger: selection)
    }
}

/// 눌러도 모양이 바뀌지 않는 버튼.
private struct StaticButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
    }
}
