import BeaverDesignSystem
import SwiftUI
import UIKit

/// 지도 위 아래쪽에 붙은 시트 (Apple 지도 · 나의 찾기 시트와 같은 움직임).
///
/// - 움직이는 도중에 잡아도 화면에 보이는 자리에서 이어 잡는다 (목표 자리로 순간이동하지 않는다).
/// - 끄는 동안에는 손가락을 1:1로 따라가고, 접힌 높이 · 펼친 높이를 넘으면 스크롤 뷰처럼 고무줄 저항을 준다.
/// - 손을 떼면 마지막 0.1초 동안의 속도로 멈출 곳을 내다보고(스크롤 감속과 같은 지수 감속) 가까운 높이를 고른 뒤,
///   그 속도를 이어받은 스프링으로 붙는다. 던졌을 때만 살짝 넘치고(감쇠 0.82), 살며시 놓으면 넘치지 않는다(1.0).
/// - 높이를 바꾸지 않고 위치(offset)만 옮겨서, 끄는 동안 안쪽 목록을 다시 배치하지 않는다.
///
/// 시트는 화면 양옆과 아래에 16pt 여백을 두고 탭 바 뒤까지 이어진다.
/// 스크롤할 수 있는 높이에서는 내용 끝이 탭 바 위에서 멈춘다. 아래 모서리는 화면 모서리와 같은 중심을 갖도록(concentric) 둥글게 자르고,
/// 시트를 끌어도 화면에 고정된 채로 둔다.
struct MapBottomSheet<Content: View>: View {
    /// 접혔을 때 보이는 높이 (탭 바 높이 제외).
    let collapsedHeight: CGFloat
    /// 펼쳤을 때 보이는 높이 (탭 바 높이 제외).
    let expandedHeight: CGFloat
    /// 탭 바 · 홈 인디케이터에 가리는 높이.
    let bottomInset: CGFloat
    /// 접힌 상태에서도 목록을 스크롤하는지. 이때 시트는 손잡이로만 움직인다.
    let scrollsContentWhenCollapsed: Bool
    @Binding var isExpanded: Bool
    @ViewBuilder var content: Content

    /// 지금 끌고 있는 거리 (아래로 +). 잡은 순간 보이던 자리와 쉬는 자리의 차이에서 시작한다.
    @State private var dragTranslation: CGFloat = 0
    /// 잡은 순간 보이던 자리와 쉬는 자리의 차이. 움직이는 도중에 잡아도 튀지 않게 한다.
    @State private var grabOffset: CGFloat?
    /// 애니메이션 중 화면에 실제로 그려진 위치. `@State`는 목표만 들고 있어 따로 기록한다.
    @State private var presentedOffset = PresentedValue()
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    static var cornerRadius: CGFloat { BeaverUI.Radius.bottomSheet }
    static var sideGap: CGFloat { BeaverUI.Spacing._16 }
    static var bottomGap: CGFloat { BeaverUI.Spacing._16 }

    /// 시트 아래 끝에서 탭 바 위까지의 높이. 시트가 화면 아래에서 떠 있는 만큼 줄어든다.
    private var coveredHeight: CGFloat { max(bottomInset - Self.bottomGap, 0) }

    /// 고무줄 저항이 걸린 뒤 더 늘어날 수 있는 최대 거리.
    private static var rubberBandLimit: CGFloat { 80 }
    /// 멈출 곳을 내다볼 때 쓰는 감속률. UIScrollView 기본 감속(`.normal`)과 같은 값.
    private static var decelerationRate: CGFloat { 0.998 }
    /// 이보다 빨리 떼면 "던졌다"고 본다 (pt/s). 그보다 느리면 넘치지 않게 붙인다.
    private static var flingSpeed: CGFloat { 500 }

    private var restingHeight: CGFloat { isExpanded ? expandedHeight : collapsedHeight }

    /// 손가락 위치에 고무줄 저항을 적용한 실제 보이는 높이.
    private var visibleHeight: CGFloat {
        let raw = restingHeight - dragTranslation
        if raw > expandedHeight { return expandedHeight + Self.rubberBand(raw - expandedHeight) }
        if raw < collapsedHeight { return collapsedHeight - Self.rubberBand(collapsedHeight - raw) }
        return raw
    }

    /// 시트 전체에서 끌 수 있는지. 아니면 손잡이로만 끈다.
    private var dragsWholeSheet: Bool { !isExpanded && !scrollsContentWhenCollapsed }

    var body: some View {
        let overscroll = Self.rubberBandLimit
        let hiddenContentHeight = scrollsContentWhenCollapsed ? expandedHeight - restingHeight : 0
        VStack(spacing: 0) {
            handle
            content
                .frame(maxWidth: .infinity, minHeight: 0, maxHeight: .infinity, alignment: .top)
                // 현재 높이에서 탭 바 위까지 스크롤이 닿도록 내용 높이를 맞춘다.
                .padding(.bottom, coveredHeight + overscroll + hiddenContentHeight)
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
        .modifier(PresentedOffset(y: overscroll + expandedHeight - visibleHeight, presented: presentedOffset))
        // 시트를 옮겨도 아래 모서리는 화면에서 16 띄운 자리에 고정해 둥글게 자른다.
        .frame(height: expandedHeight + coveredHeight + overscroll, alignment: .top)
        // 아래 모서리는 화면 모서리를 따라 둥글게 자른다.
        .clipShape(ConcentricRectangle(uniformTopCorners: .fixed(0),
                                       uniformBottomCorners: .concentric(minimum: .fixed(Self.cornerRadius))))
        .padding(.bottom, Self.bottomGap)
        .gesture(VerticalPanGesture(isEnabled: dragsWholeSheet, onChanged: dragChanged, onEnded: dragEnded))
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
            .gesture(VerticalPanGesture(isEnabled: !dragsWholeSheet, onChanged: dragChanged, onEnded: dragEnded))
            .accessibilityElement()
            .accessibilityLabel(isExpanded ? "시트 접기" : "시트 펼치기")
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { settle(expanded: !isExpanded, velocity: 0) }
    }

    /// 손가락을 1:1로 따라간다. 움직이는 도중이면 화면에 보이던 자리에서 잡는다.
    private func dragChanged(_ translation: CGFloat) {
        if grabOffset == nil {
            let drawnHeight = Self.rubberBandLimit + expandedHeight - presentedOffset.value
            grabOffset = restingHeight - drawnHeight
        }
        // 손가락을 바로 따라가도록 애니메이션 없이 바꾼다.
        var transaction = Transaction()
        transaction.disablesAnimations = true
        withTransaction(transaction) { dragTranslation = (grabOffset ?? 0) + translation }
    }

    /// 손을 뗀 속도(아래로 +)로 멈출 곳을 내다보고 가까운 높이에 붙는다.
    private func dragEnded(_ downwardVelocity: CGFloat) {
        guard grabOffset != nil else { return }
        grabOffset = nil
        // 위로 올리는 속도를 +로 바꾼다.
        let velocity = -downwardVelocity
        let projected = visibleHeight + Self.project(velocity)
        let midpoint = (collapsedHeight + expandedHeight) / 2
        settle(expanded: projected > midpoint, velocity: velocity)
    }

    /// 지금 위치에서 목표 높이로, 손을 뗀 속도를 이어받아 스프링으로 붙는다.
    private func settle(expanded: Bool, velocity: CGFloat) {
        let current = visibleHeight
        let target = expanded ? expandedHeight : collapsedHeight
        let distance = target - current
        // 스프링의 처음 속도는 남은 거리에 대한 비율로 넘긴다.
        let relativeVelocity = abs(distance) > 1 ? velocity / distance : 0
        // 던졌을 때만 남은 기세로 살짝 넘친다. 살며시 놓거나 손잡이를 누르면 넘치지 않는다.
        let isFlung = abs(velocity) > Self.flingSpeed
        let animation = reduceMotion
            ? Motion.reduced
            : Motion.flick(response: 0.42,
                           damping: isFlung ? 0.82 : 1.0,
                           velocity: min(max(relativeVelocity, -20), 20))
        withAnimation(animation) {
            isExpanded = expanded
            dragTranslation = 0
        }
    }

    /// 이 속도로 계속 미끄러졌다면 더 갈 거리. 스크롤 감속과 같은 지수 감속이다.
    private static func project(_ velocity: CGFloat) -> CGFloat {
        velocity / 1000 * decelerationRate / (1 - decelerationRate)
    }

    /// UIScrollView와 같은 고무줄 곡선: 처음엔 거의 따라가다가 점점 덜 늘어난다.
    private static func rubberBand(_ distance: CGFloat) -> CGFloat {
        let limit = rubberBandLimit
        return (1 - 1 / (distance * 0.55 / limit + 1)) * limit
    }
}

/// 세로로 끌 때만 시작하는 팬 제스처. UIScrollView처럼 움직임이 시작되면 안쪽 버튼의 터치를 취소한다.
///
/// SwiftUI `DragGesture`는 안쪽 버튼을 취소하지 못한다. 시트가 손가락을 따라 올라가 손가락이 처음 누른 카드 위에
/// 그대로 남으면, 끌기를 마치고 손을 뗄 때 그 카드가 눌린 것으로 처리된다. 가로로 시작한 끌기는 시작하지 않아
/// 안쪽 가로 스크롤(카드 넘기기)이 그대로 받는다. 손을 뗀 속도도 UIKit이 잰 값을 쓴다.
private struct VerticalPanGesture: UIGestureRecognizerRepresentable {
    var isEnabled: Bool
    /// 누른 자리에서 움직인 거리 (아래로 +).
    var onChanged: (CGFloat) -> Void
    /// 손을 뗀 속도 (pt/s, 아래로 +). 취소되면 0.
    var onEnded: (CGFloat) -> Void

    func makeCoordinator(converter: CoordinateSpaceConverter) -> Coordinator { Coordinator() }

    func makeUIGestureRecognizer(context: Context) -> UIPanGestureRecognizer {
        let pan = UIPanGestureRecognizer()
        pan.maximumNumberOfTouches = 1
        pan.delegate = context.coordinator
        return pan
    }

    func updateUIGestureRecognizer(_ recognizer: UIPanGestureRecognizer, context: Context) {
        recognizer.isEnabled = isEnabled
    }

    func handleUIGestureRecognizerAction(_ recognizer: UIPanGestureRecognizer, context: Context) {
        switch recognizer.state {
        case .began, .changed:
            onChanged(recognizer.translation(in: recognizer.view).y)
        case .ended:
            onEnded(recognizer.velocity(in: recognizer.view).y)
        case .cancelled, .failed:
            onEnded(0)
        default:
            break
        }
    }

    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        /// 세로로 더 빨리 움직일 때만 시작한다.
        func gestureRecognizerShouldBegin(_ recognizer: UIGestureRecognizer) -> Bool {
            guard let pan = recognizer as? UIPanGestureRecognizer else { return true }
            let velocity = pan.velocity(in: pan.view)
            return abs(velocity.y) > abs(velocity.x)
        }
    }
}

/// 화면에 실제로 그려진 값. 참조라서 매 프레임 써도 다시 그리지 않는다.
final class PresentedValue {
    var value: CGFloat = 0
}

/// 세로 위치를 그리면서 애니메이션 중인 프레임의 값을 `PresentedValue`에 남긴다.
private struct PresentedOffset: ViewModifier, Animatable {
    var y: CGFloat
    let presented: PresentedValue

    nonisolated var animatableData: CGFloat {
        get { y }
        set { y = newValue }
    }

    func body(content: Content) -> some View {
        presented.value = y
        return content.offset(y: y)
    }
}
