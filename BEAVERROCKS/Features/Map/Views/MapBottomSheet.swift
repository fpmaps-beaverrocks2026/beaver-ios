import BeaverDesignSystem
import SwiftUI

/// 지도 위 아래쪽에 붙은 시트 (Apple 지도 · 나의 찾기 시트와 같은 움직임).
///
/// - 끄는 동안에는 손가락을 1:1로 따라가고, 접힌 높이 · 펼친 높이를 넘으면 스크롤 뷰처럼 고무줄 저항을 준다.
/// - 손을 떼면 그때의 속도로 멈출 곳을 내다보고(projection) 가까운 높이를 고른 뒤, 그 속도를 이어받은 스프링으로 붙는다.
/// - 높이를 바꾸지 않고 위치(offset)만 옮겨서, 끄는 동안 안쪽 목록을 다시 배치하지 않는다.
///
/// 시트는 화면 아래에서 16 띄운 떠 있는 카드다(Hi-Fi). 탭 바 뒤까지 이어지고(탭 바 유리 너머로 비친다),
/// 펼쳤을 때 내용 끝은 탭 바 위에서 멈춘다. 아래 모서리는 시트를 끌어도 화면에 고정된 채로 둥글다.
struct MapBottomSheet<Content: View>: View {
    /// 접혔을 때 보이는 높이 (탭 바 높이 제외).
    let collapsedHeight: CGFloat
    /// 펼쳤을 때 보이는 높이 (탭 바 높이 제외).
    let expandedHeight: CGFloat
    /// 탭 바 · 홈 인디케이터에 가리는 높이.
    let bottomInset: CGFloat
    /// 펼친 상태에서도 시트 아무 곳이나 끌어 접을 수 있는지.
    /// 안쪽에 세로 스크롤 목록이 있으면 false로 두어 목록 스크롤과 겹치지 않게 한다 (손잡이로만 접는다).
    var allowsContentDrag = true
    @Binding var isExpanded: Bool
    @ViewBuilder var content: Content

    /// 지금 끌고 있는 거리 (아래로 +).
    @State private var dragTranslation: CGFloat = 0
    /// 이번 끌기가 세로 방향인지. 가로로 시작한 끌기(카드 넘기기)는 시트를 움직이지 않는다.
    @State private var isVerticalDrag: Bool?

    /// 네 모서리 (Hi-Fi 28).
    static var cornerRadius: CGFloat { 28 }
    /// 화면 아래와 시트 사이 간격 (Hi-Fi 16).
    static var bottomGap: CGFloat { 16 }

    /// 시트 아래 끝에서 탭 바 위까지의 높이. 시트가 화면 아래에서 떠 있는 만큼 줄어든다.
    private var coveredHeight: CGFloat { max(bottomInset - Self.bottomGap, 0) }

    /// 고무줄 저항이 걸린 뒤 더 늘어날 수 있는 최대 거리.
    private static var rubberBandLimit: CGFloat { 80 }
    /// 손을 뗀 속도로 멈출 곳을 내다볼 때 쓰는 감속 시간 (UIScrollView 기본 감속과 비슷한 값).
    private static var projectionSeconds: CGFloat { 0.18 }

    private var restingHeight: CGFloat { isExpanded ? expandedHeight : collapsedHeight }

    /// 손가락 위치에 고무줄 저항을 적용한 실제 보이는 높이.
    private var visibleHeight: CGFloat {
        let raw = restingHeight - dragTranslation
        if raw > expandedHeight { return expandedHeight + Self.rubberBand(raw - expandedHeight) }
        if raw < collapsedHeight { return collapsedHeight - Self.rubberBand(collapsedHeight - raw) }
        return raw
    }

    /// 시트 전체에서 끌 수 있는지. 아니면 손잡이로만 끈다.
    private var dragsWholeSheet: Bool { allowsContentDrag || !isExpanded }

    var body: some View {
        let overscroll = Self.rubberBandLimit
        VStack(spacing: 0) {
            handle
            content
                .frame(maxWidth: .infinity, minHeight: 0, maxHeight: .infinity, alignment: .top)
                // 펼쳤을 때 내용 끝이 탭 바 위에서 멈추게 한다.
                .padding(.bottom, coveredHeight + overscroll)
        }
        // 위로 고무줄처럼 늘어나도 바닥이 드러나지 않게 아래로 여유를 둔다.
        .frame(height: expandedHeight + coveredHeight + overscroll, alignment: .top)
        .background {
            // Hi-Fi: #242424 80% 위로 아래 지도가 흐리게 비친다.
            let shape = UnevenRoundedRectangle(topLeadingRadius: Self.cornerRadius,
                                               topTrailingRadius: Self.cornerRadius)
            shape.fill(.ultraThinMaterial)
                .overlay { shape.fill(BeaverUI.ColorToken.Surface.sheet) }
                .environment(\.colorScheme, .dark)
        }
        .clipShape(UnevenRoundedRectangle(topLeadingRadius: Self.cornerRadius, topTrailingRadius: Self.cornerRadius))
        .offset(y: overscroll + expandedHeight - visibleHeight)
        // 시트를 옮겨도 아래 모서리는 화면에서 16 띄운 자리에 고정해 둥글게 자른다.
        .frame(height: expandedHeight + coveredHeight + overscroll, alignment: .top)
        .clipShape(UnevenRoundedRectangle(bottomLeadingRadius: Self.cornerRadius,
                                          bottomTrailingRadius: Self.cornerRadius))
        .padding(.bottom, Self.bottomGap)
        .simultaneousGesture(dragGesture, isEnabled: dragsWholeSheet)
        .sensoryFeedback(.impact(weight: .light), trigger: isExpanded)
    }

    /// 위쪽 손잡이. 누르면 접기 · 펼치기를 바꾼다.
    private var handle: some View {
        Capsule()
            .fill(BeaverUI.ColorToken.Surface.sheetHandle)
            .frame(width: 58, height: 5)
            .frame(maxWidth: .infinity, minHeight: 28)
            .contentShape(.rect)
            .onTapGesture { settle(expanded: !isExpanded, velocity: 0) }
            // 시트 전체 끌기가 꺼져 있을 때(펼친 세로 목록)는 손잡이로 끈다.
            .gesture(dragGesture, isEnabled: !dragsWholeSheet)
            .accessibilityElement()
            .accessibilityLabel(isExpanded ? "시트 접기" : "시트 펼치기")
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { settle(expanded: !isExpanded, velocity: 0) }
    }

    private var dragGesture: some Gesture {
        DragGesture(minimumDistance: 8, coordinateSpace: .global)
            .onChanged { value in
                if isVerticalDrag == nil {
                    isVerticalDrag = abs(value.translation.height) > abs(value.translation.width)
                }
                guard isVerticalDrag == true else { return }
                // 손가락을 바로 따라가도록 애니메이션 없이 바꾼다.
                var transaction = Transaction()
                transaction.disablesAnimations = true
                withTransaction(transaction) { dragTranslation = value.translation.height }
            }
            .onEnded { value in
                defer { isVerticalDrag = nil }
                guard isVerticalDrag == true else { return }
                // 위로 올리는 속도를 +로 바꾼다.
                let velocity = -value.velocity.height
                let projected = visibleHeight + velocity * Self.projectionSeconds
                let midpoint = (collapsedHeight + expandedHeight) / 2
                settle(expanded: projected > midpoint, velocity: velocity)
            }
    }

    /// 지금 위치에서 목표 높이로, 손을 뗀 속도를 이어받아 스프링으로 붙는다.
    private func settle(expanded: Bool, velocity: CGFloat) {
        let current = visibleHeight
        let target = expanded ? expandedHeight : collapsedHeight
        let distance = target - current
        // 스프링의 처음 속도는 남은 거리에 대한 비율로 넘긴다.
        let relativeVelocity = abs(distance) > 1 ? velocity / distance : 0
        withAnimation(.interpolatingSpring(mass: 1, stiffness: 320, damping: 32,
                                           initialVelocity: min(max(relativeVelocity, -20), 20))) {
            isExpanded = expanded
            dragTranslation = 0
        }
    }

    /// UIScrollView와 같은 고무줄 곡선: 처음엔 거의 따라가다가 점점 덜 늘어난다.
    private static func rubberBand(_ distance: CGFloat) -> CGFloat {
        let limit = rubberBandLimit
        return (1 - 1 / (distance * 0.55 / limit + 1)) * limit
    }
}
