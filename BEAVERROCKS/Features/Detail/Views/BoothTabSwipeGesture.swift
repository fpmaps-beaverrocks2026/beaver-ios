import SwiftUI
import UIKit

/// 탭의 세로 스크롤을 유지하면서 가로로 뚜렷하게 민 동작만 받는다.
struct BoothTabSwipeGesture: UIGestureRecognizerRepresentable {
    enum Direction { case previous, next }

    let hasPreviousTab: Bool
    let hasNextTab: Bool
    let onSwipe: (Direction) -> Void

    func makeCoordinator(converter: CoordinateSpaceConverter) -> Coordinator {
        Coordinator(hasPreviousTab: hasPreviousTab, hasNextTab: hasNextTab)
    }

    func makeUIGestureRecognizer(context: Context) -> UIPanGestureRecognizer {
        let pan = UIPanGestureRecognizer()
        pan.maximumNumberOfTouches = 1
        pan.delegate = context.coordinator
        return pan
    }

    func updateUIGestureRecognizer(_ recognizer: UIPanGestureRecognizer, context: Context) {
        context.coordinator.hasPreviousTab = hasPreviousTab
        context.coordinator.hasNextTab = hasNextTab
    }

    func handleUIGestureRecognizerAction(_ pan: UIPanGestureRecognizer, context: Context) {
        guard pan.state == .ended else { return }
        let translation = pan.translation(in: pan.view)
        guard let direction = context.coordinator.direction(for: translation, in: pan.view) else { return }

        let distance = abs(translation.x)
        let velocity = pan.velocity(in: pan.view).x
        let isFlick = distance >= 18 && abs(velocity) >= 500 && velocity * translation.x > 0
        guard distance >= 48 || isFlick else { return }
        onSwipe(direction)
    }

    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        var hasPreviousTab: Bool
        var hasNextTab: Bool

        init(hasPreviousTab: Bool, hasNextTab: Bool) {
            self.hasPreviousTab = hasPreviousTab
            self.hasNextTab = hasNextTab
        }

        func direction(for movement: CGPoint, in view: UIView?) -> Direction? {
            guard abs(movement.x) > abs(movement.y) * 1.5 else { return nil }
            let isRightToLeft = view?.effectiveUserInterfaceLayoutDirection == .rightToLeft
            let movesToPrevious = (movement.x > 0) != isRightToLeft
            if movesToPrevious { return hasPreviousTab ? .previous : nil }
            return hasNextTab ? .next : nil
        }

        func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
            guard let pan = gestureRecognizer as? UIPanGestureRecognizer else { return false }
            return direction(for: pan.velocity(in: pan.view), in: pan.view) != nil
        }

        func gestureRecognizer(
            _ gestureRecognizer: UIGestureRecognizer,
            shouldRequireFailureOf otherGestureRecognizer: UIGestureRecognizer
        ) -> Bool {
            // UIKit은 두 pop 제스처를 내비게이션 컨트롤러의 뷰에 설치한다.
            guard let navigation = otherGestureRecognizer.view?.next as? UINavigationController else { return false }
            return otherGestureRecognizer === navigation.interactivePopGestureRecognizer
                || otherGestureRecognizer === navigation.interactiveContentPopGestureRecognizer
        }

        func gestureRecognizer(
            _ gestureRecognizer: UIGestureRecognizer,
            shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer
        ) -> Bool {
            guard let scrollView = otherGestureRecognizer.view as? UIScrollView else { return false }
            return otherGestureRecognizer === scrollView.panGestureRecognizer
        }
    }
}
