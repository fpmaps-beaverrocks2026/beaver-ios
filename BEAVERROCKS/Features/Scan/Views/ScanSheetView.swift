import BeaverDesignSystem
import SwiftUI

/// 결과가 나오면 뷰파인더 아래쪽에 겹쳐 올라오는 유리 시트. 스캔 단계에 따라 내용이 바뀐다.
/// 방문 기록 같은 판단은 `ScanFeature`가 하고, 여기서는 값과 동작만 받는다.
struct ScanSheetView: View {
    /// 지금 스캔 단계. 단계마다 시트 내용이 바뀐다.
    let phase: ScanFeature.Phase
    /// 「이 부스 평론하기」.
    let onReview: (CatalogGame) -> Void
    /// 「부스 정보 보기」 (방문 기록 없이 상세를 연다).
    let onShowRecognized: (CatalogGame) -> Void
    /// 후보 목록에서 한 게임을 골랐을 때.
    let onSelectCandidate: (CatalogGame) -> Void
    /// 다시 찍기.
    let onRestart: () -> Void
    /// 「목록에서 찾기」.
    let onSearch: () -> Void
    /// 카메라 권한이 없을 때 설정 앱 열기.
    let onOpenSettings: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Capsule()
                .fill(.white.opacity(0.28))
                .frame(width: 36, height: 5)
                .frame(maxWidth: .infinity)
                .padding(.top, 8)
                .accessibilityHidden(true)

            content
                .padding(.top, 16)
        }
        .padding(.horizontal, 20)
        .padding(.bottom, 20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassEffect(.regular, in: .rect(cornerRadius: BeaverUI.Radius.bottomSheet))
        // 단계가 바뀌면 시트 높이가 바뀐다 (여러 값이 한 스프링으로 함께 움직인다).
        .motion(Motion.morph, value: phase)
    }

    /// 단계별 시트 내용: 인식 결과 · 후보 목록 · 카메라 권한 없음 · 카메라 없음.
    @ViewBuilder
    private var content: some View {
        switch phase {
        case .starting, .scanning:
            EmptyView()

        case .recognized(let game):
            RecognizedResultView(
                game: game,
                onReview: { onReview(game) },
                onShow: { onShowRecognized(game) },
                onRestart: onRestart
            )

        case .candidates(let games):
            VStack(alignment: .leading, spacing: 16) {
                SheetHeaderView(title: "혹시 이 게임인가요?",
                                subtitle: "글자가 일부만 읽혔어요. 간판에 조금 더 가까이 가 보세요.")
                GameListPanelView(items: games, game: { $0 }, onSelect: onSelectCandidate) { _ in
                    Image(systemName: "chevron.right")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(BeaverUI.ColorPrimitive.Grayscale._300)
                }
            }

        case .cameraDenied:
            VStack(alignment: .leading, spacing: 20) {
                SheetHeaderView(title: "카메라 권한이 필요해요",
                                subtitle: "설정에서 카메라 접근을 허용하면 간판을 읽을 수 있어요.")
                FallbackActionsView(primaryTitle: "설정에서 카메라 허용하기",
                                    onPrimary: onOpenSettings, onSearch: onSearch)
            }

        case .cameraUnavailable:
            VStack(alignment: .leading, spacing: 20) {
                SheetHeaderView(title: "이 기기에서는 카메라를 쓸 수 없어요",
                                subtitle: "부스 목록에서 직접 찾아 볼 수 있어요.")
                Button("목록에서 찾기") { onSearch() }
                    .primaryButton()
            }
        }
    }
}

// MARK: - 인식 결과

/// 인식된 부스 한 장: 게임 요약 + 평론하기 + 부스 정보 보기 · 다시 찍기.
private struct RecognizedResultView: View {
    /// 인식된 게임.
    let game: CatalogGame
    let onReview: () -> Void
    let onShow: () -> Void
    let onRestart: () -> Void

    /// 영문 이름 · 팀. 영문 이름이 한국어 이름과 같으면 팀만 보여준다.
    private var subtitle: String {
        game.titleEn == game.titleKo ? game.teamKo : "\(game.titleEn) · \(game.teamKo)"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("부스를 찾았어요")
                .beaverTypography(.caption1.weight(.semibold))
                .foregroundStyle(BeaverUI.ColorToken.primaryLight)

            HStack(spacing: 14) {
                GameArtThumbnailView(art: game.art, size: Theme.resultThumbnail)
                VStack(alignment: .leading, spacing: 0) {
                    Text(game.titleKo)
                        .beaverTypography(.title2.weight(.bold))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                    Text(subtitle)
                        .beaverTypography(.caption1)
                        .foregroundStyle(BeaverUI.ColorToken.neutralTertiary)
                        .lineLimit(1)
                    HStack(spacing: 6) {
                        ForEach(game.genres.prefix(2), id: \.self) { genre in
                            ChipView(text: genre, small: true, onGlass: true)
                        }
                    }
                    .padding(.top, 6)
                }
            }
            .padding(.top, 8)
            .accessibilityElement(children: .combine)

            Button("이 부스 평론하기") { onReview() }
                .primaryButton()
                .padding(.top, 22)

            HStack(spacing: 8) {
                Button("부스 정보 보기") { onShow() }
                Button("다시 찍기") { onRestart() }
            }
            .secondaryButton()
            .padding(.top, 8)
        }
    }
}

// MARK: - 실패

/// 못 찾았을 때: 주요 동작 하나 + 목록에서 찾기.
private struct FallbackActionsView: View {
    /// 주요 버튼 문구 (다시 찍기, 설정에서 허용하기 등).
    let primaryTitle: String
    let onPrimary: () -> Void
    let onSearch: () -> Void

    var body: some View {
        VStack(spacing: 8) {
            Button(primaryTitle) { onPrimary() }
                .primaryButton()
            Button("목록에서 찾기") { onSearch() }
                .secondaryButton()
        }
    }
}
