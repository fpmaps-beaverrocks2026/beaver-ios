import BeaverDesignSystem
import SwiftUI

/// 게임 대표 이미지를 배경으로 깐 부스 카드 (제목 · 운영 상태 · 부스 정보, 오른쪽 아래 동작 버튼).
/// 부스 상세 위쪽, 스캔 결과, 길안내, 지도 시트의 부스 목록에서 같은 틀로 쓴다.
struct BoothBannerCard<Accessory: View>: View {
    /// 보여줄 부스(게임).
    let game: CatalogGame
    /// 제목 옆에 붙는 운영 상태 (예: 「운영중」). 데이터가 없으면 nil.
    var status: String?
    /// 카드 높이 (Hi-Fi 120).
    var height: CGFloat = 120
    /// 글자 배치. 목록 카드는 위쪽, 상세 위의 큰 카드는 아래쪽에 둔다.
    var style: Style = .card
    /// 오른쪽 아래에 놓을 버튼.
    let accessory: Accessory
    /// 카드를 눌렀을 때 할 일 (`onTap`). 있으면 카드 전체가 버튼이 된다.
    private var action: (() -> Void)?
    /// 카드 버튼의 화면 읽기 힌트.
    private var hint: String?
    /// 카드가 눌려 있는지. 오른쪽 아래 버튼까지 함께 줄이려고 버튼 바깥에서 반응시킨다.
    @State private var isPressed = false

    init(game: CatalogGame, status: String? = nil, height: CGFloat = 120, style: Style = .card,
         @ViewBuilder accessory: () -> Accessory) {
        self.game = game
        self.status = status
        self.height = height
        self.style = style
        self.accessory = accessory()
    }

    var body: some View {
        if let action {
            // 오른쪽 아래 버튼은 카드 버튼 안에 넣지 않고 위에 얹는다 (버튼 안의 버튼은 따로 눌리지도, 읽히지도 않는다).
            Button(action: action) { card }
                .buttonStyle(PressReportingButtonStyle(isPressed: $isPressed))
                .accessibilityHint(hint ?? "")
                .overlay(alignment: .bottomTrailing) { accessoryLayer }
                // 카드와 얹힌 버튼이 함께 줄어든다. 넓은 카드라 조금만 줄인다.
                .modifier(PressableModifier(isPressed: isPressed, pressedScale: 0.98))
        } else {
            card
                .overlay(alignment: .bottomTrailing) { accessoryLayer }
        }
    }

    /// 카드 전체를 누를 수 있게 한다. 누르는 순간 카드가 어두워지며 살짝 줄어든다.
    func onTap(hint: String, perform action: @escaping () -> Void) -> Self {
        var copy = self
        copy.action = action
        copy.hint = hint
        return copy
    }

    private var accessoryLayer: some View {
        accessory
            .padding(.trailing, BeaverUI.Spacing._16)
            .padding(.bottom, 14)
    }

    /// 대표 이미지 · 어두운 덮개 · 제목.
    private var card: some View {
        GameArtBackgroundView(art: game.art)
            .frame(height: height)
            .overlay {
                // 글자가 잘 읽히도록 왼쪽을 어둡게 덮는다.
                if style == .hero {
                    LinearGradient(colors: [.black.opacity(0.65), .black.opacity(0.15)],
                                   startPoint: .leading, endPoint: .trailing)
                } else {
                    BoothBannerMetrics.imageScrim
                }
            }
            .overlay(alignment: style == .card ? .topLeading : .bottomLeading) {
                VStack(alignment: .leading, spacing: style == .hero ? 6 : 2) {
                    HStack(alignment: .firstTextBaseline, spacing: titleSpacing) {
                        Text(game.titleKo)
                            .beaverTypography(style == .hero ? .title1.weight(.bold) : .bookTitle)
                            .foregroundStyle(style == .hero ? BeaverUI.ColorToken.Text.primary : BeaverUI.ColorToken.Text.onOverlay)
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                            // 옆 글자(제작사 등)가 길면 그쪽을 먼저 줄인다.
                            .layoutPriority(1)
                        if let status {
                            Text(status)
                                .lineLimit(1)
                                .beaverTypography(style == .hero ? .caption1.weight(.regular) : .caption2)
                                .foregroundStyle(style == .hero ? BeaverUI.ColorToken.Text.secondary : BeaverUI.ColorToken.Text.onOverlaySecondary)
                        }
                    }
                    Text(style == .hero ? game.bannerSubtitle : game.cardLocationSummary)
                        .beaverTypography(style == .hero ? .caption1.weight(.regular) : .caption2)
                        .foregroundStyle(style == .hero ? BeaverUI.ColorToken.Text.secondary : BeaverUI.ColorToken.Text.onOverlaySecondary)
                        .lineLimit(1)
                    if style == .list {
                        Text(game.oneLineDescription)
                            .beaverTypography(.caption2)
                            .foregroundStyle(BeaverUI.ColorToken.Text.onOverlaySecondary)
                            .lineLimit(1)
                    }
                }
                .padding(style == .hero ? BeaverUI.Spacing._16 : BoothBannerMetrics.cardTextInset)
                .accessibilityElement(children: .combine)
            }
            .clipShape(.rect(cornerRadius: BoothBannerMetrics.cornerRadius))
            .contentShape(.rect(cornerRadius: BoothBannerMetrics.cornerRadius))
    }

    /// 제목과 옆 글자(운영 상태 · 제작사) 사이.
    private var titleSpacing: CGFloat {
        switch style {
        case .card: 2
        case .list: BeaverUI.Spacing._4
        case .hero: 6
        }
    }

    /// 글자 배치.
    enum Style {
        /// 스캔 결과 · 길안내 카드: 제목 18 · 둘째 줄 12, 안쪽 여백 14, 위쪽 정렬.
        case card
        /// 지도 시트 세로 목록: `.card`와 같은 글자에 한 줄 설명을 더하고, 아래쪽 정렬.
        case list
        /// 부스 상세 맨 위: 제목 24, 아래쪽 정렬.
        case hero
    }
}

/// 부스 카드 치수.
enum BoothBannerMetrics {
    /// 카드 모서리 (Hi-Fi 20).
    static let cornerRadius: CGFloat = 20
    /// 목록 카드 글자의 안쪽 여백 (Hi-Fi 14).
    static let cardTextInset: CGFloat = 14

    static let imageScrim = LinearGradient(
        stops: [.init(color: .black.opacity(0.7), location: 0),
                .init(color: .black.opacity(0.3), location: 0.423)],
        startPoint: .leading, endPoint: .trailing
    )
}

extension BoothBannerCard where Accessory == EmptyView {
    init(game: CatalogGame, status: String? = nil, height: CGFloat = 120, style: Style = .card) {
        self.init(game: game, status: status, height: height, style: style) { EmptyView() }
    }
}

extension CatalogGame {
    /// 부스 카드 둘째 줄: 「부스 01 · 호러」.
    var bannerSubtitle: String {
        ([eventBooth?.hallName].compactMap { $0 } + ["부스 \(displayBooth)"] + genres.prefix(1))
            .joined(separator: " · ")
    }

    /// 부스 설명을 한 줄로 이은 것. 넘치면 화면에서 말줄임한다.
    var oneLineDescription: String {
        descKo.split(whereSeparator: \.isNewline).joined(separator: " ")
    }

    var cardLocationSummary: String {
        guard let eventBooth else { return bannerSubtitle }
        return (["제\(eventBooth.hall.rawValue) 전시관", eventBooth.code] + genres.prefix(1))
            .joined(separator: " · ")
    }
}

/// 부스 카드 오른쪽 아래의 작은 동작 버튼.
struct BoothCardActionLabel: View {
    enum Kind {
        case findBooth, startHere, confirmBooth

        var title: String {
            switch self {
            case .findBooth: "이 부스 찾아가기"
            case .startHere: "여기서 출발 →"
            case .confirmBooth: "여기가 맞아요!"
            }
        }
    }

    let kind: Kind

    var body: some View {
        Text(kind.title)
            .beaverTypography(.caption2, scaling: .fixed)
            .foregroundStyle(BeaverUI.ColorToken.Text.onOverlay)
            .padding(BeaverUI.Spacing._8)
            .background(BeaverUI.ColorToken.primaryLight, in: .rect(cornerRadius: BeaverUI.Radius.mapActionButton))
    }
}

struct BoothCardButton: View {
    let kind: BoothCardActionLabel.Kind
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            BoothCardActionLabel(kind: kind)
        }
        .buttonStyle(PressScaleButtonStyle())
    }
}

/// 게임 대표 이미지를 꽉 채워 그린다. 시트가 열릴 때 끊기지 않게 메인 스레드 밖에서 디코딩한다.
struct GameArtBackgroundView: View {
    /// 번들에 든 이미지 파일 이름 (`CatalogGame.art`).
    let art: String
    @State private var image: UIImage?

    var body: some View {
        BeaverUI.ColorPrimitive.Grayscale._900
            .overlay {
                if let image {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                        .transition(.opacity)
                }
            }
            .clipped()
            // `scaledToFill`로 넘친 그림은 화면에서만 잘리고 누르는 영역은 그대로 남아
            // 이웃한 탭 · 버튼을 가린다. 누르는 영역을 틀 안으로 묶는다.
            .contentShape(.rect)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
            .task(id: art) {
                guard let path = Bundle.main.path(forResource: art, ofType: nil),
                      let decoded = await UIImage(contentsOfFile: path)?.byPreparingForDisplay()
                else { return }
                withAnimation(Motion.reveal) { image = decoded }
            }
    }
}

#Preview {
    VStack {
        BoothBannerCard(game: Catalog.bundled.games[0], status: "운영중")
        BoothBannerCard(game: Catalog.bundled.games[1], height: 170) {
            BoothCardButton(kind: .findBooth) {}
        }
    }
    .padding()
    .background(BeaverUI.ColorToken.Surface.background)
}
