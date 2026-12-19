import BeaverDesignSystem
import ComposableArchitecture
import SwiftUI

/// 부스 상세. 대표 카드 → 게임 소개 → 탭(비버들의 평론 · 내 평론 · 게임 안내) 순으로 스크롤하고,
/// 아래쪽에 「방문했어요」와 탭에 맞는 주요 버튼을 띄운다.
///
/// 내비게이션 스택 안에 놓는다 (지도 · 나의 기록은 밀어 넣고, 시트로 열 때는 `GameDetailSheet`를 쓴다).
struct GameDetailView: View {
    @Bindable var store: StoreOf<GameDetailFeature>
    var hasTabBar = true
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var swipeInsertionEdge: Edge = .trailing

    private var game: CatalogGame { store.game }

    var body: some View {
        VStack(spacing: 0) {
            BoothScreenHeader(title: game.titleKo, canGoBack: !store.isDeletingReview) {
                store.send(.closeButtonTapped)
            }
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    DetailHeroView(game: game, matchPercent: store.matchPercent)
                        .padding(.top, BeaverUI.Spacing._20 + 1)
                    introduction
                        .padding(.top, BeaverUI.Spacing._24)
                    Picker("부스 상세 탭", selection: $store.selectedTab) {
                        ForEach(GameDetailFeature.Tab.allCases, id: \.self) { tab in
                            Text(tab.title).tag(tab)
                        }
                    }
                    .pickerStyle(.segmented)
                    .sensoryFeedback(.selection, trigger: store.selectedTab)
                    .padding(.top, BeaverUI.Spacing._20)
                    swipeableTabContent
                        .padding(.top, BeaverUI.Spacing._20)
                }
                .padding(.horizontal, BeaverUI.Spacing._16)
                .padding(.bottom, BeaverUI.Spacing._24)
            }
            .scrollBounceBehavior(.basedOnSize)
            .safeAreaInset(edge: .bottom, spacing: 0) { actionBar }
            .refreshable {
                guard store.selectedTab == .othersReviews else { return }
                await Task { await store.send(.reviewList(.refresh)).finish() }.value
            }
        }
        .background(BeaverUI.ColorToken.Surface.background.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
        .analyticsScreen(.boothDetail)
        .nativeSwipeBack(
            isEnabled: !store.isDeletingReview,
            allowsContentSwipe: store.selectedTab == .othersReviews
        )
        .tint(BoothScreenColors.primaryText)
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
    }

    // MARK: - 게임 소개

    /// 「게임 소개」 제목 + 핵심 한 줄 + 설명. 긴 설명은 처음에 세 줄만 보여준다.
    private var introduction: some View {
        VStack(alignment: .leading, spacing: BeaverUI.Spacing._4) {
            Text(game.isPartnerBooth ? "부스 소개" : "게임 소개")
                .beaverTypography(.caption1)
                .foregroundStyle(BoothScreenColors.primaryText)
                .accessibilityAddTraits(.isHeader)
            Text([game.coreKo, game.descKo].filter { !$0.isEmpty }.joined(separator: "\n"))
                .beaverTypography(.caption1)
                .foregroundStyle(BoothScreenColors.secondaryText)
                .lineLimit(store.showsFullDescription ? nil : 3)
            if game.descKo.count > 80 {
                Button(store.showsFullDescription ? "접기" : "더 보기") {
                    // 사용자가 펼친 크기 변화라 `morph`.
                    store.send(.descriptionToggleButtonTapped,
                               animation: Motion.resolved(Motion.morph, reduceMotion: reduceMotion))
                }
                .beaverTypography(.caption1.weight(.medium))
                .foregroundStyle(BoothScreenColors.primaryText)
                // 시안의 촘촘한 간격을 지키면서 누르는 영역은 넉넉히 둔다.
                .contentShape(.rect.inset(by: -12))
            }
        }
        .frame(maxWidth: 325, alignment: .leading)
    }

    // MARK: - 탭

    private var swipeableTabContent: some View {
        let tabs = GameDetailFeature.Tab.allCases
        let selection: Binding<GameDetailFeature.Tab> = $store.selectedTab
        let index = tabs.firstIndex(of: selection.wrappedValue) ?? 0
        let transition: AnyTransition = reduceMotion ? .opacity : .asymmetric(
            insertion: .move(edge: swipeInsertionEdge),
            removal: .opacity
        )

        return ZStack(alignment: .topLeading) {
            tabContent
                .id(selection.wrappedValue)
                .transition(transition)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .clipped()
        .contentShape(.rect)
        .gesture(BoothTabSwipeGesture(hasPreviousTab: index > 0, hasNextTab: index + 1 < tabs.count) { direction in
            let target = direction == .previous ? index - 1 : index + 1
            guard tabs.indices.contains(target) else { return }
            withAnimation(Motion.resolved(Motion.settle, reduceMotion: reduceMotion)) {
                swipeInsertionEdge = direction == .previous ? .leading : .trailing
                selection.wrappedValue = tabs[target]
            }
        })
    }

    @ViewBuilder
    private var tabContent: some View {
        switch store.selectedTab {
        case .othersReviews: othersReviews
        case .myReview: myReview
        case .gameInfo:
            GameInfoView(game: game, videoURL: store.videoURL, isPlayingVideo: store.isPlayingVideo,
                         onPlay: { store.send(.videoButtonTapped) },
                         onPlaybackStarted: { store.send(.trailerPlaybackStarted) })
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
            ReviewCardView(review: review, author: review.displayAuthor, showsModerationMenu: true)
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
        } else if store.reviewList.isLoading {
            ProgressView("내 평론 확인 중")
                .frame(maxWidth: .infinity, minHeight: 120)
        } else {
            Button {
                store.send(.reviewButtonTapped)
            } label: {
                ReviewPlaceholderCardView(message: "아직 내가 남긴 평론이 없어요.\n아래 버튼으로 평론을 작성하고 공유해보세요!")
                    .contentShape(.rect(cornerRadius: BeaverUI.Radius.bookSearch))
            }
            .buttonStyle(PressScaleButtonStyle(pressedScale: 0.98))
            .disabled(!store.canOpenReviewEditor)
            .accessibilityLabel("내 평론 남기기")
            .accessibilityHint("평론 작성 화면을 엽니다")
        }
    }

    // MARK: - 아래쪽 버튼

    /// 「방문했어요」 + 탭에 맞는 주요 버튼.
    private var actionBar: some View {
        HStack(spacing: BeaverUI.Spacing._8) {
            // 방문 도장은 게임 부스만 모은다. 파트너 부스는 평론만 남긴다.
            if !game.isPartnerBooth {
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
                .accessibilityHint(store.isVisited ? "누르면 방문 기록을 취소합니다" : "")
            }

            if store.selectedTab == .myReview {
                Button {
                    store.send(.reviewButtonTapped)
                } label: {
                    Label {
                        Text(store.myReview == nil ? "내 평론 남기기" : "내 평론 수정하기")
                    } icon: {
                        // Hi-Fi의 만년필 펜촉 아이콘.
                        Image(.reviewPen)
                            .resizable()
                            .scaledToFit()
                            .frame(width: 24, height: 24)
                    }
                }
                .buttonStyle(.capsulePrimary)
                .disabled(!store.canOpenReviewEditor)
            } else {
                Button {
                    store.send(.showOnMapButtonTapped)
                } label: {
                    Label {
                        Text("부스 찾아가기")
                    } icon: {
                        Image(systemName: "figure.walk")
                            .resizable()
                            .scaledToFit()
                            .frame(width: 14, height: 22)
                    }
                }
                .buttonStyle(.capsulePrimary)
            }
        }
        .padding(.horizontal, BeaverUI.Spacing._16)
        .padding(.top, BeaverUI.Spacing._8)
        .padding(.bottom, BeaverUI.Spacing._8 + (hasTabBar ? BeaverUI.Spacing._20 : 0))
    }
}

/// 스캔에서 시트로 여는 부스 상세.
struct GameDetailSheet: View {
    let store: StoreOf<GameDetailFeature>

    var body: some View {
        NavigationStack {
            GameDetailView(store: store, hasTabBar: false)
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
