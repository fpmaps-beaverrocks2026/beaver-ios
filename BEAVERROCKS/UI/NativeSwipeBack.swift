import SwiftUI
import UIKit

extension View {
    /// 시스템 내비게이션 바를 숨긴 화면에서도 UIKit의 인터랙티브 pop을 사용한다.
    func nativeSwipeBack(isEnabled: Bool, allowsContentSwipe: Bool = true) -> some View {
        background {
            NativeSwipeBack(isEnabled: isEnabled, allowsContentSwipe: allowsContentSwipe)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
    }
}

private struct NativeSwipeBack: UIViewControllerRepresentable {
    let isEnabled: Bool
    let allowsContentSwipe: Bool

    func makeUIViewController(context: Context) -> Controller {
        Controller()
    }

    func updateUIViewController(_ controller: Controller, context: Context) {
        controller.isSwipeEnabled = isEnabled
        controller.allowsContentSwipe = allowsContentSwipe
    }

    static func dismantleUIViewController(_ controller: Controller, coordinator: Void) {
        controller.restoreGestures()
    }

    final class Controller: UIViewController, UIGestureRecognizerDelegate {
        var isSwipeEnabled = false
        var allowsContentSwipe = false

        private weak var installedNavigationController: UINavigationController?
        private weak var owner: UIViewController?
        private var originalGestures: [GestureSettings] = []

        override func viewDidAppear(_ animated: Bool) {
            super.viewDidAppear(animated)
            guard originalGestures.isEmpty,
                  let navigationController,
                  navigationController.viewControllers.count > 1,
                  let top = navigationController.topViewController,
                  sequence(first: self as UIViewController, next: { $0.parent }).contains(where: { $0 === top })
            else { return }

            owner = top
            installedNavigationController = navigationController
            let gestures = [navigationController.interactivePopGestureRecognizer,
                            navigationController.interactiveContentPopGestureRecognizer].compactMap { $0 }
            originalGestures = gestures.map { GestureSettings(recognizer: $0) }
            for gesture in gestures {
                gesture.delegate = self
                gesture.isEnabled = true
            }
        }

        override func viewDidDisappear(_ animated: Bool) {
            super.viewDidDisappear(animated)
            restoreGestures()
        }

        func restoreGestures() {
            for settings in originalGestures where settings.recognizer.delegate === self {
                settings.recognizer.delegate = settings.delegate
                settings.recognizer.isEnabled = settings.isEnabled
            }
            originalGestures.removeAll()
            installedNavigationController = nil
            owner = nil
        }

        private func canSwipe(_ gesture: UIGestureRecognizer) -> Bool {
            guard isSwipeEnabled, let navigation = installedNavigationController, let owner,
                  navigation.topViewController === owner, navigation.viewControllers.count > 1,
                  navigation.transitionCoordinator == nil
            else { return false }
            return gesture !== navigation.interactiveContentPopGestureRecognizer || allowsContentSwipe
        }

        func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
            canSwipe(gestureRecognizer)
        }

        func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
            guard canSwipe(gestureRecognizer) else { return false }
            guard let pan = gestureRecognizer as? UIPanGestureRecognizer else { return true }
            let velocity = pan.velocity(in: pan.view)
            let isRightToLeft = pan.view?.effectiveUserInterfaceLayoutDirection == .rightToLeft
            let backVelocity = isRightToLeft ? -velocity.x : velocity.x
            return backVelocity > abs(velocity.y) * 1.5
        }

        func gestureRecognizer(
            _ gestureRecognizer: UIGestureRecognizer,
            shouldRequireFailureOf otherGestureRecognizer: UIGestureRecognizer
        ) -> Bool {
            guard let navigation = installedNavigationController else { return false }
            return gestureRecognizer === navigation.interactiveContentPopGestureRecognizer
                && otherGestureRecognizer === navigation.interactivePopGestureRecognizer
        }

        func gestureRecognizer(
            _ gestureRecognizer: UIGestureRecognizer,
            shouldBeRequiredToFailBy otherGestureRecognizer: UIGestureRecognizer
        ) -> Bool {
            // 가로로 시작한 뒤로 가기를 세로 스크롤이 먼저 가져가지 않게 한다.
            guard let scrollView = otherGestureRecognizer.view as? UIScrollView,
                  let ownerView = owner?.viewIfLoaded
            else { return false }
            return otherGestureRecognizer === scrollView.panGestureRecognizer
                && scrollView.isDescendant(of: ownerView)
        }

        private struct GestureSettings {
            let recognizer: UIGestureRecognizer
            weak var delegate: (any UIGestureRecognizerDelegate)?
            let isEnabled: Bool

            init(recognizer: UIGestureRecognizer) {
                self.recognizer = recognizer
                delegate = recognizer.delegate
                isEnabled = recognizer.isEnabled
            }
        }
    }
}
