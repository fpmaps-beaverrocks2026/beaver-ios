import BeaverDesignSystem
import ComposableArchitecture
import SwiftUI

/// 부스 상세. 대표 카드 → 게임 소개 → 탭(다른 비버들의 평론 · 내 평론 · 게임 안내) 순으로 스크롤하고,
/// 아래쪽에 「방문했어요」와 탭에 맞는 주요 버튼을 띄운다.
///
/// 내비게이션 스택 안에 놓는다 (지도 · 나의 기록은 밀어 넣고, 시트로 열 때는 `GameDetailSheet`를 쓴다).
struct GameDetailView: View {
    @Bindable var store: StoreOf<GameDetailFeature>
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var game: CatalogGame { store.game }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                BoothBannerCard(game: game, style: .hero)
                    .padding(.top, BeaverUI.Spacing._8)
                introduction
                    .padding(.top, BeaverUI.Spacing._24)
                UnderlineTabBar(tabs: GameDetailFeature.Tab.allCases, title: \.title, selection: $store.selectedTab)
                    .padding(.top, BeaverUI.Spacing._24)
                tabContent
                    .padding(.top, BeaverUI.Spacing._10)
            }
            .padding(.horizontal, BeaverUI.Spacing._16)
            .padding(.bottom, BeaverUI.Spacing._24)
        }
        .scrollBounceBehavior(.basedOnSize)
        .background(BeaverUI.ColorToken.Surface.background)
        .safeAreaInset(edge: .bottom) { actionBar }
        .navigationTitle(game.titleKo)
        .navigationBarTitleDisplayMode(.inline)
        // 툴바 아이콘은 주요색 대신 본문 색으로.
        .tint(BeaverUI.ColorToken.Text.primary)
        .fullScreenCover(item: $store.scope(state: \.reviewEditor, action: \.reviewEditor)) { editorStore in
            ReviewEditorView(store: editorStore)
        }
        .onAppear { store.send(.boothReviewsVisible) }
        .onChange(of: store.selectedTab) { _, _ in store.send(.boothReviewsVisible) }
        .onChange(of: store.reviewList.revision) { _, _ in store.send(.boothReviewsVisible) }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { store.send(.boothReviewsVisible) }
        }
        .modifier(ReviewModerationAlert(store: store.scope(state: \.reviewList, action: \.reviewList)))
        .refreshable {
            guard store.selectedTab == .othersReviews else { return }
            await Task { await store.send(.reviewList(.refresh)).finish() }.value
        }
    }

    // MARK: - 게임 소개

    /// 「게임 소개」 제목 + 핵심 한 줄 + 설명. 긴 설명은 처음에 세 줄만 보여준다.
    private var introduction: some View {
        VStack(alignment: .leading, spacing: BeaverUI.Spacing._8) {
            Text("게임 소개")
                .beaverTypography(.caption1.weight(.medium))
                .foregroundStyle(BeaverUI.ColorToken.Text.primary)
                .accessibilityAddTraits(.isHeader)
            Text([game.coreKo, game.descKo].filter { !$0.isEmpty }.joined(separator: "\n"))
                // Hi-Fi: 16pt, 줄 높이 19.2로 촘촘하게.
                .beaverTypography(.body2.weight(.regular).lineHeight(19.2))
                .foregroundStyle(BeaverUI.ColorToken.Text.secondary)
                .lineLimit(store.showsFullDescription ? nil : 3)
            if game.descKo.count > 80 {
                Button(store.showsFullDescription ? "접기" : "더 보기") {
                    // 사용자가 펼친 크기 변화라 `morph`.
                    store.send(.descriptionToggleButtonTapped,
                               animation: Motion.resolved(Motion.morph, reduceMotion: reduceMotion))
                }
                .beaverTypography(.caption1.weight(.medium))
                .foregroundStyle(BeaverUI.ColorToken.Text.primary)
                // 시안의 촘촘한 간격을 지키면서 누르는 영역은 넉넉히 둔다.
                .contentShape(.rect.inset(by: -12))
            }
        }
    }

    // MARK: - 탭

    @ViewBuilder
    private var tabContent: some View {
        switch store.selectedTab {
        case .othersReviews: othersReviews
        case .myReview: myReview
        case .gameInfo: gameInfo
        }
    }

    /// 다른 비버들이 남긴 평론 목록.
    @ViewBuilder
    private var othersReviews: some View {
        let list = store.scope(state: \.reviewList, action: \.reviewList)
        let others = list.visibleReviews.filter { !$0.isMine }
        if others.isEmpty {
            if list.loadFailed {
                VStack(spacing: BeaverUI.Spacing._8) {
                    ReviewPlaceholderCardView(message: "평론을 불러오지 못했어요", showsStars: false)
                    Button("다시 시도") { store.send(.reviewList(.refresh)) }
                        .buttonStyle(.capsuleSecondary)
                }
            } else if list.isLoading || !list.didLoad {
                ProgressView("평론 불러오는 중")
                    .frame(maxWidth: .infinity, minHeight: 120)
            } else if list.nextCursor != nil {
                Button("평론 더 보기") { list.send(.loadMore) }
                    .buttonStyle(.capsuleSecondary)
            } else {
                ReviewPlaceholderCardView(message: "아직 이 부스에 남긴 평론이 없어요.\n첫 평론을 남겨보세요!", showsStars: false)
            }
        } else {
            LazyVStack(spacing: BeaverUI.Spacing._12) {
                ForEach(others) { published in
                    ReviewCardView(
                        review: published.review,
                        author: published.review.authorName ?? "익명 비버",
                        showsModerationMenu: !published.isMine
                    )
                    .overlay(alignment: .topTrailing) {
                        ReviewModerationMenu(review: published, store: list)
                            .padding(.trailing, BeaverUI.Spacing._4)
                    }
                }
                if list.isLoading {
                    ProgressView().frame(maxWidth: .infinity)
                } else if list.nextCursor != nil {
                    Button("평론 더 보기") { store.send(.reviewList(.loadMore)) }
                        .buttonStyle(.capsuleSecondary)
                }
            }
        }
    }

    /// 내가 남긴 평론, 없으면 빈 별과 안내.
    @ViewBuilder
    private var myReview: some View {
        if let review = store.myReview {
            ReviewCardView(review: review, author: "나", showsModerationMenu: true)
                .overlay(alignment: .topTrailing) {
                    ReviewModerationMenu(
                        ownReview: review,
                        store: store.scope(state: \.reviewList, action: \.reviewList)
                    )
                    .padding(.trailing, BeaverUI.Spacing._4)
                }
            if store.isDeletingReview {
                ProgressView("평론 삭제 중")
                    .padding(.top, BeaverUI.Spacing._8)
            }
            Text(saveStatus(for: review))
                .beaverTypography(.caption2.weight(.regular))
                .foregroundStyle(BeaverUI.ColorToken.Text.secondary)
                .padding(.top, BeaverUI.Spacing._8)
        } else {
            ReviewPlaceholderCardView(message: "아직 내가 남긴 평론이 없어요.\n아래 버튼으로 평론을 작성하고 공유해보세요!")
        }
    }

    private func saveStatus(for review: Review) -> String {
        guard let receipt = review.saveReceipt else { return "이 기기의 저장 기록이에요. 공유하려면 평론을 다시 등록해 주세요." }
        if receipt.projectID.hasPrefix("demo-") { return "로컬 에뮬레이터에 저장했어요." }
        return "Firebase 저장을 확인했어요."
    }

    /// 게임 소개 영상 · 게임 정보.
    private var gameInfo: some View {
        VStack(alignment: .leading, spacing: BeaverUI.Spacing._24) {
            if store.videoURL != nil {
                VStack(alignment: .leading, spacing: BeaverUI.Spacing._12) {
                    sectionTitle("게임 소개 영상")
                    video
                        // 썸네일에서 재생 화면으로 바뀔 때 움직이지 않고 밝기만 바뀐다.
                        .motion(Motion.swap, value: store.isPlayingVideo)
                        .frame(height: 136)
                        .clipShape(.rect(cornerRadius: BeaverUI.Radius.bookSearch))
                }
            }

            VStack(alignment: .leading, spacing: BeaverUI.Spacing._12) {
                sectionTitle("게임 정보")
                VStack(spacing: 0) {
                    ForEach(infoItems, id: \.label) { item in
                        InfoRowView(label: item.label, value: item.value)
                    }
                }
            }
        }
    }

    /// 소개 영상. 썸네일을 누르면 그 자리에서 재생한다.
    @ViewBuilder
    private var video: some View {
        if store.isPlayingVideo, let url = store.videoURL {
            InlineVideoPlayerView(url: url)
                .accessibilityLabel("게임 소개 영상")
        } else {
            Button {
                store.send(.videoButtonTapped)
            } label: {
                GameArtBackgroundView(art: game.art)
                    .overlay { Color.black.opacity(0.35) }
                    .overlay {
                        Image(systemName: "play.fill")
                            .font(.system(size: 28))
                            .foregroundStyle(BeaverUI.ColorToken.Text.primary)
                    }
                    .contentShape(.rect(cornerRadius: BeaverUI.Radius.bookSearch))
            }
            // 넓은 썸네일이라 조금만 줄인다.
            .buttonStyle(PressScaleButtonStyle(pressedScale: 0.98))
            .accessibilityLabel("게임 소개 영상 재생")
        }
    }

    private func sectionTitle(_ title: String) -> some View {
        Text(title)
            .beaverTypography(.caption1.weight(.medium))
            .foregroundStyle(BeaverUI.ColorToken.Text.primary)
            .accessibilityAddTraits(.isHeader)
    }

    /// 게임 안내 탭의 정보 줄. 값이 있는 것만 보여준다.
    private var infoItems: [(label: String, value: String)] {
        var items: [(String, String)] = [
            ("팀", game.team),
            ("장르", game.genres.joined(separator: ", ")),
            ("플랫폼", game.platform),
            ("어린이 이용", game.childFriendly ? "가능" : "주의"),
        ]
        if let order = store.visitLog.visitOrder(of: game) {
            items.append(("방문 순서", "\(order)번째"))
        }
        if let percent = store.matchPercent {
            items.append(("간판 일치도", "\(percent)%"))
        }
        return items.filter { !$0.1.isEmpty }
    }

    // MARK: - 아래쪽 버튼

    /// 「방문했어요」 + 탭에 맞는 주요 버튼.
    private var actionBar: some View {
        HStack(spacing: BeaverUI.Spacing._8) {
            Button {
                store.send(.visitedButtonTapped, animation: Motion.resolved(Motion.settle, reduceMotion: reduceMotion))
            } label: {
                if store.isVisited {
                    Label("방문 완료", systemImage: "checkmark")
                } else {
                    Text("방문했어요")
                }
            }
            .buttonStyle(.capsuleSecondary)
            .disabled(store.isVisited)

            if store.selectedTab == .myReview {
                Button {
                    store.send(.reviewButtonTapped)
                } label: {
                    Label(store.myReview == nil ? "내 평론 남기기" : "내 평론 수정하기", systemImage: "pencil.and.scribble")
                }
                .buttonStyle(.capsulePrimary)
                .disabled(store.isDeletingReview)
            } else {
                Button {
                    store.send(.showOnMapButtonTapped)
                } label: {
                    Label("부스 찾아가기", systemImage: "figure.walk")
                }
                .buttonStyle(.capsulePrimary)
            }
        }
        .padding(.horizontal, BeaverUI.Spacing._16)
        .padding(.vertical, BeaverUI.Spacing._8)
    }
}

/// 게임 안내 탭의 「이름 — 값」 한 줄.
private struct InfoRowView: View {
    let label: String
    let value: String

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(label)
                .foregroundStyle(BeaverUI.ColorToken.Text.tertiary)
            Spacer(minLength: BeaverUI.Spacing._16)
            Text(value)
                .foregroundStyle(BeaverUI.ColorToken.Text.primary)
                .multilineTextAlignment(.trailing)
        }
        .beaverTypography(.caption1.weight(.regular))
        .padding(.vertical, BeaverUI.Spacing._10)
        .overlay(alignment: .bottom) {
            BeaverUI.ColorPrimitive.Grayscale._800.frame(height: 1)
        }
        .accessibilityElement(children: .combine)
    }
}

/// 시트로 여는 부스 상세 (스캔 화면). 내비게이션 스택과 닫기 버튼을 붙인다.
struct GameDetailSheet: View {
    let store: StoreOf<GameDetailFeature>

    var body: some View {
        NavigationStack {
            GameDetailView(store: store)
                .toolbar {
                    ToolbarItem(placement: .topBarLeading) {
                        Button(role: .close) { store.send(.closeButtonTapped) }
                    }
                }
        }
        .presentationDetents([.large])
        .presentationBackground(BeaverUI.ColorToken.Surface.background)
    }
}

#Preview {
    NavigationStack {
        GameDetailView(store: Store(initialState: GameDetailFeature.State(game: Catalog.bundled.games[0], matchPercent: 92)) {
            GameDetailFeature()
        })
    }
    .preferredColorScheme(.dark)
}
