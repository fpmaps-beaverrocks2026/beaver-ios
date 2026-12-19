import BeaverDesignSystem
import SwiftUI

struct ReviewCompletionView: View {
    let game: CatalogGame
    let review: Review
    let receipt: ReviewSaveReceipt
    let onBack: () -> Void
    let onContinue: () -> Void
    let onBrowse: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    #if DEBUG
    @State private var showsReceipt = false
    #endif

    var body: some View {
        VStack(spacing: 0) {
            header
            GeometryReader { geometry in
                ScrollView {
                    VStack(alignment: .leading, spacing: 36) {
                        ViewThatFits(in: .horizontal) {
                            CompletionStarRow(stars: review.stars, size: 64.89, spacing: -6.92)
                            CompletionStarRow(stars: review.stars, size: 52, spacing: -4)
                        }
                        .frame(height: 65, alignment: .topLeading)
                        reviewSummary
                    }
                    .frame(maxWidth: 312, alignment: .leading)
                    .padding(.horizontal, BeaverUI.Spacing._24)
                    .frame(maxWidth: .infinity)
                    .padding(.top, min(125, max(24, geometry.size.height * 0.2)))
                    .padding(.bottom, BeaverUI.Spacing._24)
                }
                .scrollBounceBehavior(.basedOnSize)
            }
            footer
        }
        .background {
            completionBackground
                .ignoresSafeArea()
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
    }

    private var header: some View {
        BoothScreenHeader(title: "내 평론", onBack: onBack)
        #if DEBUG
            .overlay(alignment: .trailing) {
                BeaverUI.GlassIconButton("Firebase 저장 확인", systemImage: "info.circle", action: {
                    showsReceipt = true
                })
                .padding(.trailing, BeaverUI.Spacing._16)
            }
            .sheet(isPresented: $showsReceipt) {
                VStack(alignment: .leading, spacing: BeaverUI.Spacing._12) {
                    Text("Firebase 저장 확인").font(.headline)
                    Text("Firestore에서 저장 응답을 받았어요. 콘솔에서 아래 문서의 updatedAt과 내용을 확인할 수 있어요.")
                    Text("프로젝트 \(receipt.projectID)")
                    Text(receipt.documentPath).font(.footnote.monospaced())
                        .textSelection(.enabled)
                }
                .padding(BeaverUI.Spacing._24)
                .frame(maxWidth: .infinity, alignment: .leading)
                .presentationDetents([.medium])
            }
        #endif
    }

    private var reviewSummary: some View {
        VStack(alignment: .leading, spacing: BeaverUI.Spacing._8) {
            Text(verbatim: ReviewContentFilter.maskProfanity(in: review.text))
                .beaverTypography(.title2)
                .fixedSize(horizontal: false, vertical: true)
            VStack(alignment: .leading, spacing: BeaverUI.Spacing._4) {
                Text(game.titleKo)
                    .beaverTypography(.body2.weight(.bold))
                Text(verbatim: "\(ReviewContentFilter.maskProfanity(in: review.displayAuthor)) · \(timestamp)")
                    .beaverTypography(.caption1)
                    .foregroundStyle(BoothScreenColors.secondaryText)
            }
        }
        .foregroundStyle(BoothScreenColors.primaryText)
        .accessibilityElement(children: .combine)
    }

    private var timestamp: String {
        let format = Date.VerbatimFormatStyle(
            format: "\(day: .defaultDigits)일 \(hour: .twoDigits(clock: .twentyFourHour, hourCycle: .zeroBased))시 \(minute: .twoDigits)분",
            locale: Locale(identifier: "ko_KR"),
            timeZone: .current,
            calendar: .current
        )
        return review.date.formatted(format)
    }

    private var footer: some View {
        VStack(spacing: 0) {
            Button("부스 상세로 돌아가기", action: onContinue)
                .buttonStyle(.capsulePrimary)
            Button(action: onBrowse) {
                Text("부스 평론 둘러 보기")
                    .underline()
                    .beaverTypography(.caption1)
                    .foregroundStyle(BoothScreenColors.secondaryText)
                    .frame(minWidth: Theme.touchMinimum, minHeight: Theme.touchMinimum)
                    .contentShape(.rect)
            }
            .buttonStyle(PressScaleButtonStyle(pressedScale: 1))
        }
        .padding(.horizontal, BeaverUI.Spacing._16)
        .padding(.bottom, -4)
    }

    private var completionBackground: some View {
        ZStack {
            EllipticalGradient(
                stops: [
                    .init(color: BeaverUI.ColorToken.Surface.background, location: 0),
                    .init(color: Color(red: 40 / 255, green: 28 / 255, blue: 28 / 255), location: 0.35833),
                    .init(color: Color(red: 61 / 255, green: 36 / 255, blue: 36 / 255), location: 0.71666),
                    .init(color: Color(red: 74 / 255, green: 28 / 255, blue: 28 / 255), location: 1)
                ],
                center: .top,
                endRadiusFraction: 1
            )
            TimelineView(.animation(minimumInterval: 1.0 / 30, paused: reduceMotion || scenePhase != .active)) { timeline in
                floatingCircles(at: reduceMotion ? nil : timeline.date)
            }

            Canvas { context, size in
                let scale = size.width / 402
                let tile = 43.24 * scale
                let tileColor = Color(red: 1, green: 112 / 255, blue: 112 / 255).opacity(0.1)
                let columnsByRow = [[0], [0, 1], [1, 2], [0, 1]]
                for (row, columns) in columnsByRow.enumerated() {
                    for column in columns {
                        let x = (CGFloat(column) * 52.38 - 5) * scale
                        let y = size.height * 562 / 874 + CGFloat(row) * 51.77 * scale
                        let rect = CGRect(x: x, y: y, width: tile, height: tile)
                        context.fill(Path(roundedRect: rect, cornerRadius: 5.18 * scale), with: .color(tileColor))
                    }
                }
            }
        }
    }

    private func floatingCircles(at date: Date?) -> some View {
        Canvas { context, size in
            let scale = size.width / 402
            let diameter = 471 * scale
            let upper = CGRect(x: -242 * scale, y: -diameter / 2, width: diameter, height: diameter)
            let lower = CGRect(x: 160 * scale, y: size.height * 335 / 874, width: diameter, height: diameter)
            let time = date?.timeIntervalSinceReferenceDate
            let upperPeriod = 7.0
            let lowerPeriod = 10.5
            let upperPhase = time.map { $0.truncatingRemainder(dividingBy: upperPeriod) * 2 * .pi / upperPeriod }
            let lowerPhase = time.map { .pi / 2 - $0.truncatingRemainder(dividingBy: lowerPeriod) * 2 * .pi / lowerPeriod }

            drawCircle(in: upper, phase: upperPhase, travel: CGSize(width: 46 * scale, height: 34 * scale), context: context)
            drawCircle(in: lower, phase: lowerPhase, travel: CGSize(width: 54 * scale, height: 40 * scale), context: context)
        }
    }

    private func drawCircle(in bounds: CGRect, phase: Double?, travel: CGSize, context: GraphicsContext) {
        let horizontal = phase.map(cos) ?? 0
        let vertical = phase.map(sin) ?? 0
        let pulse = phase.map { sin($0 + .pi / 3) } ?? 0
        let sizeChange = bounds.width * 0.05 * pulse
        let circle = bounds.insetBy(dx: -sizeChange / 2, dy: -sizeChange / 2)
            .offsetBy(dx: travel.width * horizontal, dy: travel.height * vertical)
        let opacity = 1 + 0.08 * horizontal
        let colors = Gradient(colors: [BeaverUI.ColorToken.primaryDark.opacity(0.06 * opacity),
                                       BeaverUI.ColorToken.primaryDark.opacity(0.22 * opacity)])
        let radius = circle.width / 2
        let gradientOffset = CGPoint(x: radius, y: -radius)
            .applying(CGAffineTransform(rotationAngle: vertical * .pi / 12))
        context.fill(Path(ellipseIn: circle), with: .linearGradient(
            colors, startPoint: CGPoint(x: circle.midX + gradientOffset.x, y: circle.midY + gradientOffset.y),
            endPoint: CGPoint(x: circle.midX - gradientOffset.x, y: circle.midY - gradientOffset.y)
        ))
    }
}

/// 완료 화면 별점. 웹 완료 화면과 같이 왼쪽부터 별이 하나씩 작게 나타나 살짝 커졌다가 제자리 크기로 돌아오고,
/// 나타나는 동안 붉은 빛이 번졌다가 사라진다. 동작 줄이기에서는 별을 한 번에 페이드로만 보여 준다.
private struct CompletionStarRow: View {
    let stars: Int
    let size: CGFloat
    /// 별 사이 간격 (Figma는 살짝 겹친다).
    var spacing: CGFloat = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// 나타난 별 (왼쪽부터의 순서).
    @State private var shown: Set<Int> = []
    /// 지금 빛이 번지는 별.
    @State private var glowing: Set<Int> = []

    /// 별 사이 등장 간격.
    private static let stagger: Duration = .milliseconds(100)
    /// 화면이 뜬 뒤 첫 별까지 기다리는 시간.
    private static let lead: Duration = .milliseconds(150)
    /// 빛이 번져 있는 시간.
    private static let glowHold: Duration = .milliseconds(180)
    /// 작게 나타나 1.15배쯤 넘쳤다가 돌아오는 튐.
    private static let pop = Animation.spring(response: 0.34, dampingFraction: 0.55)

    var body: some View {
        HStack(spacing: spacing) {
            ForEach(0..<StarRatingView.maximum, id: \.self) { index in
                let isShown = shown.contains(index)
                let isGlowing = glowing.contains(index)
                RatingStarGlyph(isFilled: index < stars,
                                filledStyle: AnyShapeStyle(BeaverUI.ColorToken.Rating.reviewGradient))
                    .frame(width: size, height: size)
                    .shadow(color: glowColor.opacity(isGlowing ? 0.9 : 0), radius: size * 0.12)
                    .shadow(color: glowColor.opacity(isGlowing ? 0.5 : 0), radius: size * 0.3)
                    .scaleEffect(isShown || reduceMotion ? 1 : 0.4)
                    .opacity(isShown ? 1 : 0)
            }
        }
        .padding(.horizontal, 3)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("별 \(StarRatingView.maximum)개 중 \(stars)개")
        .task { await play() }
    }

    private var glowColor: Color { Color(red: 1, green: 0.42, blue: 0.44) }

    private func play() async {
        guard shown.isEmpty else { return }
        let all = Set(0..<StarRatingView.maximum)
        if reduceMotion {
            withAnimation(Motion.reduced) { shown = all }
            return
        }
        try? await Task.sleep(for: Self.lead)
        for index in 0..<StarRatingView.maximum {
            guard !Task.isCancelled else { break }
            withAnimation(Self.pop) { _ = shown.insert(index) }
            withAnimation(.easeOut(duration: 0.12)) { _ = glowing.insert(index) }
            Task {
                try? await Task.sleep(for: Self.glowHold)
                withAnimation(.easeOut(duration: 0.35)) { _ = glowing.remove(index) }
            }
            try? await Task.sleep(for: Self.stagger)
        }
        // 화면을 벗어났다 돌아와도 별이 빠지지 않게 한다.
        shown = all
    }
}
