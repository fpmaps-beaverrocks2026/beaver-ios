import SwiftUI

/// 앱에서 쓰는 움직임을 종류별로 모아 둔 이름.
///
/// 새 애니메이션은 숫자를 고르지 말고 여기서 "어떤 종류의 움직임인지"를 고른다.
/// 기준은 Apple 기본 프리셋이다. 상태가 바뀐 것은 튀지 않고(감쇠 1.0), 손으로 던진 것만 조금 튄다.
enum Motion {
    /// 상태가 바뀐 사실 (토글, 필터, 정렬, 화면 전환). `.smooth` — 튐 없음.
    static let settle = Animation.smooth(duration: 0.30)

    /// 탭처럼 관성 없는 입력으로 떠오르는 카드 · 화면. 관성이 없으니 튀지 않는다.
    static let present = Animation.smooth(duration: 0.38)

    /// 사용자가 일으킨 크기 변화 (시트 높이, 펼치기). `.snappy` — 넘침 1% 미만으로 감속만 보인다.
    static let morph = Animation.snappy(duration: 0.42)

    /// 누르는 순간. 방금 한 동작이라 기다릴 이유가 없다.
    static let pressDown = Animation.easeOut(duration: 0.07)

    /// 손을 뗀 뒤 물체처럼 돌아온다.
    static let pressRelease = Animation.smooth(duration: 0.26)

    /// 사라질 때는 나타날 때보다 빨리. 내용이 먼저 비워져야 남아 있는 느낌이 없다.
    static let exit = Animation.easeIn(duration: 0.13)

    /// 글자 · 그림 · 화면 내용 바꾸기. 움직이지 않고 밝기만 바뀐다.
    static let swap = Animation.easeInOut(duration: 0.28)

    /// 늦게 불러온 그림이 자리에 나타날 때. 스크롤 중인 목록에서 기다려지지 않게 `swap`보다 짧다.
    static let reveal = Animation.easeOut(duration: 0.18)

    /// 진행 막대처럼 차오르는 면. 차오를 때는 빠르게 시작해 천천히 멈춘다.
    static let fill = Animation.easeOut(duration: 0.55)

    /// 동작 줄이기(Reduce Motion)를 켰을 때 모든 움직임 대신 쓰는 짧은 페이드.
    static let reduced = Animation.easeOut(duration: 0.2)

    /// 동작 줄이기 설정을 반영한 곡선. `withAnimation`처럼 환경을 못 읽는 곳에서 쓴다.
    static func resolved(_ animation: Animation, reduceMotion: Bool) -> Animation {
        reduceMotion ? reduced : animation
    }

    /// 손을 뗀 속도를 이어받는 스프링. `.spring()`에는 처음 속도를 넘길 수 없어 이 형태만 쓴다.
    /// - Parameters:
    ///   - response: 한 번 출렁이는 데 걸리는 시간(초).
    ///   - damping: 감쇠비. 1.0이면 넘치지 않는다.
    ///   - velocity: 남은 거리에 대한 처음 속도 비율 (`속도 / (목표 - 현재)`).
    static func flick(response: Double, damping: Double, velocity: Double) -> Animation {
        let stiffness = pow(2 * Double.pi / response, 2)
        return .interpolatingSpring(mass: 1,
                                    stiffness: stiffness,
                                    damping: 2 * damping * stiffness.squareRoot(),
                                    initialVelocity: velocity)
    }
}

/// 사라지고 나타날 때 곡선을 따로 쓰는 전환. 나타날 때는 `present`, 사라질 때는 더 빠른 `exit`.
extension AnyTransition {
    /// 위에서 살짝 내려오며 나타나는 카드 (지도 위 안내 카드).
    /// 동작 줄이기에서는 움직임을 빼고 페이드만 남긴다.
    static func arrive(from edge: Edge, reduceMotion: Bool) -> AnyTransition {
        let fade = AnyTransition.opacity
        guard !reduceMotion else { return fade.animation(Motion.reduced) }
        let offset: CGFloat = edge == .top ? -8 : 8
        let insertion = AnyTransition.opacity
            .combined(with: .offset(y: offset))
            .combined(with: .scale(scale: 0.96, anchor: edge == .top ? .top : .bottom))
            .animation(Motion.present)
        let removal = AnyTransition.opacity.animation(Motion.exit)
        return .asymmetric(insertion: insertion, removal: removal)
    }

    /// 화면 아래에서 올라오는 패널 (스캔 결과 시트). 올라온 길로 내려가고, 내려갈 때가 더 빠르다.
    /// 동작 줄이기에서는 움직임을 빼고 페이드만 남긴다.
    static func rise(reduceMotion: Bool) -> AnyTransition {
        guard !reduceMotion else { return AnyTransition.opacity.animation(Motion.reduced) }
        let slide = AnyTransition.move(edge: .bottom).combined(with: .opacity)
        return .asymmetric(insertion: slide.animation(Motion.present), removal: slide.animation(Motion.settle))
    }

    /// 움직임 없이 밝기만 바뀌는 교체. 나타날 때 `swap`, 사라질 때 `exit`.
    static var swapFade: AnyTransition {
        .asymmetric(insertion: .opacity.animation(Motion.swap), removal: .opacity.animation(Motion.exit))
    }
}

private struct AdaptiveAnimation<V: Equatable>: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let animation: Animation
    let value: V

    func body(content: Content) -> some View {
        content.animation(reduceMotion ? Motion.reduced : animation, value: value)
    }
}

extension View {
    /// `.animation(_:value:)` 대신 쓴다. 동작 줄이기를 켜면 자동으로 `Motion.reduced`로 바꾼다.
    func motion<V: Equatable>(_ animation: Animation, value: V) -> some View {
        modifier(AdaptiveAnimation(animation: animation, value: value))
    }
}

/// 누르는 순간 바로 반응하는 버튼.
///
/// 누를 때와 뗄 때 곡선을 따로 쓰고(누름은 거의 즉시, 뗌은 물체처럼), 눌림은 투명도 대신 밝기와 크기로 보여준다
/// (투명해지면 꺼진 것처럼 보인다). 포인터가 있는 iPad에서는 올려 두면 살짝 밝아진다.
struct PressableModifier: ViewModifier {
    let isPressed: Bool
    var pressedScale: CGFloat = 0.95
    var pressedBrightness: Double = -0.07

    @State private var isHovering = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .brightness(isPressed ? pressedBrightness : (isHovering ? 0.08 : 0))
            // 동작 줄이기에서는 크기 변화를 빼고 밝기만 남긴다.
            .scaleEffect(isPressed && !reduceMotion ? pressedScale : 1)
            .animation(reduceMotion ? Motion.reduced : (isPressed ? Motion.pressDown : Motion.pressRelease),
                       value: isPressed)
            .animation(.easeOut(duration: 0.15), value: isHovering)
            .onHover { isHovering = $0 }
    }
}

/// 반응형 유리(`.glassEffect(.regular.interactive())`) 위에 놓인 버튼.
///
/// 눌림 반응은 유리가 맡으니 글자는 그대로 둔다. `.plain`은 눌렀을 때 글자를 흐리게 해 유리 반응과 두 번 겹친다.
struct GlassContentButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            // 직접 만든 버튼 모양은 그려진 글자 · 아이콘만 눌린다. 기본 모양처럼 틀 전체를 누를 수 있게 한다.
            .contentShape(.rect)
            .opacity(isEnabled ? 1 : 0.35)
    }
}
