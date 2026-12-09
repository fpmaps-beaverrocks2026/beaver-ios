import BeaverDesignSystem
import SwiftUI

/// 게임 대표 이미지를 배경으로 깐 부스 카드 (제목 · 운영 상태 · 부스 정보, 오른쪽 아래 동작 버튼).
/// 부스 상세 위쪽, 스캔 결과, 지도 시트의 부스 목록에서 같은 모양으로 쓴다.
struct BoothBannerCard<Accessory: View>: View {
    /// 보여줄 부스(게임).
    let game: CatalogGame
    /// 제목 옆에 붙는 운영 상태 (예: 「운영중」). 데이터가 없으면 nil.
    var status: String?
    /// 카드 높이 (Hi-Fi 120).
    var height: CGFloat = 120
    /// 글자 배치. 목록 카드는 위쪽, 상세 위의 큰 카드는 아래쪽에 둔다.
    var style: Style = .card
    /// 오른쪽 아래에 놓을 버튼 (예: `StartHereButton`).
    @ViewBuilder var accessory: Accessory

    var body: some View {
        GameArtBackgroundView(art: game.art)
            .frame(height: height)
            .overlay {
                // 글자가 잘 읽히도록 왼쪽을 어둡게 덮는다.
                LinearGradient(colors: [.black.opacity(0.65), .black.opacity(0.15)],
                               startPoint: .leading, endPoint: .trailing)
            }
            .overlay(alignment: style == .hero ? .bottomLeading : .topLeading) {
                VStack(alignment: .leading, spacing: style == .hero ? 6 : 4) {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text(game.titleKo)
                            .beaverTypography(style == .hero ? .title1.weight(.bold) : .title2.weight(.bold))
                            .foregroundStyle(BeaverUI.ColorToken.Text.primary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                        if let status {
                            Text(status)
                                .beaverTypography(.caption1.weight(.regular))
                                .foregroundStyle(BeaverUI.ColorToken.Text.secondary)
                        }
                    }
                    Text(game.bannerSubtitle)
                        .beaverTypography(.caption1.weight(.regular))
                        .foregroundStyle(BeaverUI.ColorToken.Text.secondary)
                        .lineLimit(1)
                }
                .padding(BeaverUI.Spacing._16)
                .accessibilityElement(children: .combine)
            }
            .overlay(alignment: .bottomTrailing) {
                accessory
                    .padding(BeaverUI.Spacing._16)
            }
            .clipShape(.rect(cornerRadius: BoothBannerMetrics.cornerRadius))
            .contentShape(.rect(cornerRadius: BoothBannerMetrics.cornerRadius))
    }

    /// 글자 배치.
    enum Style {
        /// 목록 · 스캔 결과 카드: 제목 20, 위쪽 정렬.
        case card
        /// 부스 상세 맨 위: 제목 24, 아래쪽 정렬.
        case hero
    }
}

/// 부스 카드 치수.
enum BoothBannerMetrics {
    /// 카드 모서리 (Hi-Fi 20).
    static let cornerRadius: CGFloat = 20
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
}

/// 부스 카드 오른쪽 아래의 「여기서 출발 →」 버튼 (Hi-Fi: 높이 30, 모서리 10, 빨간 바탕에 흰 글자).
struct StartHereButton: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: BeaverUI.Spacing._4) {
                Text("여기서 출발")
                Image(systemName: "arrow.right")
                    .font(.system(size: 12, weight: .medium))
            }
            .beaverTypography(.caption1.weight(.regular), scaling: .fixed)
            .foregroundStyle(BeaverUI.ColorToken.Button.primaryText)
            .padding(.horizontal, BeaverUI.Spacing._10)
            .frame(height: 30)
            .background(BeaverUI.ColorToken.primaryLight, in: .rect(cornerRadius: 10))
            .contentShape(.rect(cornerRadius: 10))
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
                withAnimation(.easeOut(duration: 0.2)) { image = decoded }
            }
    }
}

#Preview {
    VStack {
        BoothBannerCard(game: Catalog.bundled.games[0], status: "운영중")
        BoothBannerCard(game: Catalog.bundled.games[1], height: 170) {
            StartHereButton {}
        }
    }
    .padding()
    .background(BeaverUI.ColorToken.Surface.background)
}
