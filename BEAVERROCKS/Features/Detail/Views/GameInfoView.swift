import BeaverDesignSystem
import SwiftUI

struct GameInfoView: View {
    let game: CatalogGame
    let videoURL: URL?
    let isPlayingVideo: Bool
    let onPlay: () -> Void
    let onPlaybackStarted: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: BeaverUI.Spacing._20) {
            if let videoURL {
                VStack(alignment: .leading, spacing: BeaverUI.Spacing._8) {
                    sectionTitle("게임 소개 영상")
                    video(videoURL)
                        .frame(height: 138)
                        .clipShape(.rect(cornerRadius: BeaverUI.Radius.bookSearch))
                        .motion(Motion.swap, value: isPlayingVideo)
                }
            }

            VStack(alignment: .leading, spacing: BeaverUI.Spacing._8) {
                sectionTitle("부스 위치 정보")
                if let booth = game.eventBooth {
                    BoothLocationPreview(booth: booth)
                } else {
                    Text("등록된 부스 위치 정보가 없어요.")
                        .beaverTypography(.caption1)
                        .foregroundStyle(BoothScreenColors.secondaryText)
                }
            }

            if let url = OfficialLinks.bundled[game.no] {
                Link(destination: url) {
                    HStack(spacing: BeaverUI.Spacing._12) {
                        Text("공식 링크")
                        Text("↗").accessibilityHidden(true)
                    }
                    .beaverTypography(.caption1)
                    .foregroundStyle(BoothScreenColors.primaryText)
                    .frame(minHeight: Theme.touchMinimum, alignment: .topLeading)
                    .contentShape(.rect)
                }
                .analyticsLink(.officialGameSite)
            }
        }
    }

    @ViewBuilder
    private func video(_ url: URL) -> some View {
        if isPlayingVideo {
            InlineVideoPlayerView(url: url, onPlaybackStarted: onPlaybackStarted)
                .accessibilityLabel("게임 소개 영상")
        } else {
            Button(action: onPlay) {
                GameArtBackgroundView(art: game.art)
                    .overlay { BeaverUI.ColorToken.Surface.card.opacity(0.6) }
                    .overlay {
                        Image(systemName: "play.fill")
                            .font(.system(size: 28))
                            .foregroundStyle(BoothScreenColors.primaryText)
                    }
                    .contentShape(.rect)
            }
            .buttonStyle(PressScaleButtonStyle(pressedScale: 0.98))
            .accessibilityLabel("게임 소개 영상 재생")
        }
    }

    private func sectionTitle(_ title: String) -> some View {
        Text(title)
            .beaverTypography(.caption1)
            .foregroundStyle(BoothScreenColors.primaryText)
            .accessibilityAddTraits(.isHeader)
    }
}

/// 카탈로그에 공식 링크가 들어 있는 부스만 연결한다.
private struct OfficialLinks: Decodable {
    struct Entry: Decodable {
        let no: Int
        let officialURL: String?

        var link: URL? {
            guard let officialURL, let url = URL(string: officialURL),
                  let scheme = url.scheme?.lowercased(), ["http", "https"].contains(scheme),
                  let host = url.host, !host.isEmpty
            else { return nil }
            return url
        }
    }

    let games: [Entry]

    static let bundled: [Int: URL] = {
        guard let file = Bundle.main.url(forResource: "catalog", withExtension: "json"),
              let data = try? Data(contentsOf: file),
              let catalog = try? JSONDecoder().decode(Self.self, from: data)
        else { return [:] }
        return Dictionary(uniqueKeysWithValues: catalog.games.compactMap { entry in
            entry.link.map { (entry.no, $0) }
        })
    }()
}
