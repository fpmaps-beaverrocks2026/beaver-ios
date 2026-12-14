import BeaverDesignSystem
import ComposableArchitecture
import SwiftUI

struct ReviewTabView: View {
    let onScan: () -> Void
    @State private var store = Store(initialState: ReviewListFeature.State()) { ReviewListFeature() }

    var body: some View {
        NavigationStack {
            ReviewListView(store: store, onScan: onScan)
                .navigationDestination(for: CatalogGame.self) { game in
                    BoothReviewListView(game: game)
                }
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("간판 찍으러 가기", systemImage: "camera", action: onScan)
                            .labelStyle(.iconOnly)
                    }
                }
        }
    }
}

private struct BoothReviewListView: View {
    @State private var store: StoreOf<ReviewListFeature>

    init(game: CatalogGame) {
        _store = State(initialValue: Store(initialState: ReviewListFeature.State(game: game)) { ReviewListFeature() })
    }

    var body: some View {
        ReviewListView(store: store)
    }
}

private struct ReviewListView: View {
    let store: StoreOf<ReviewListFeature>
    var onScan: (() -> Void)? = nil
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        // 불러오는 중 → 목록처럼 내용이 바뀌면 움직이지 않고 밝기만 바뀐다 (두 화면이 같은 자리에서 겹친다).
        ZStack {
            if store.visibleReviews.isEmpty {
                emptyState
                    .transition(.swapFade)
            } else {
                reviewList
                    .transition(.swapFade)
            }
        }
        .motion(Motion.swap, value: store.visibleReviews.isEmpty)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(BeaverUI.ColorToken.neutralDark)
        .navigationTitle(store.game?.titleKo ?? "부스 평론")
        .onAppear { store.send(.refresh) }
        .onChange(of: store.revision) { _, _ in store.send(.refresh) }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { store.send(.refresh) }
        }
        .modifier(ReviewModerationAlert(store: store))
    }

    @ViewBuilder
    private var emptyState: some View {
        if store.loadFailed {
            ContentUnavailableView {
                Label("평론을 불러오지 못했어요", systemImage: "exclamationmark.circle")
            } actions: {
                Button("다시 시도") { store.send(.refresh) }
            }
        } else if store.isLoading || !store.didLoad {
            ProgressView("평론 불러오는 중")
        } else if store.nextCursor != nil {
            ContentUnavailableView {
                Label("표시할 평론이 없어요", systemImage: "pencil.tip")
            } actions: {
                Button("평론 더 보기") { store.send(.loadMore) }
            }
        } else {
            ContentUnavailableView {
                Label("아직 남긴 평론이 없어요", systemImage: "pencil.tip")
            } actions: {
                if let onScan {
                    Button("간판 찍으러 가기", action: onScan)
                        .primaryButton()
                        .padding(.horizontal, BeaverUI.Spacing._24)
                }
            }
        }
    }

    private var reviewList: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 16) {
                ForEach(store.visibleReviews) { published in
                    let review = published.review
                    let author = ReviewContentFilter.maskProfanity(in: review.displayAuthor)
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            if store.game == nil { boothTitle(for: review.gameNo) }
                            Spacer()
                            ReviewModerationMenu(review: published, store: store)
                        }
                        ReviewPreviewCardView(
                            score: review.score,
                            grade: review.grade,
                            text: review.text,
                            tags: review.tags,
                            byline: "\(author) · \(review.date.formatted(.relative(presentation: .named)))"
                        )
                    }
                }
                if store.isLoading {
                    ProgressView()
                        .frame(maxWidth: .infinity)
                } else {
                    if store.loadFailed {
                        Text("평론을 불러오지 못했어요")
                            .beaverTypography(.caption1)
                    }
                    if store.nextCursor != nil {
                        Button("평론 더 보기") { store.send(.loadMore) }
                            .frame(maxWidth: .infinity)
                    } else if store.loadFailed {
                        Button("다시 시도") { store.send(.refresh) }
                            .frame(maxWidth: .infinity)
                    }
                }
            }
            .padding(BeaverUI.Spacing._24)
        }
        .refreshable {
            // 새로 고침 도중 화면을 벗어나도 요청 결과로 로딩 상태를 정리한다.
            await Task { await store.send(.refresh).finish() }.value
        }
    }

    @ViewBuilder
    private func boothTitle(for gameNo: Int) -> some View {
        if let game = Catalog.bundled.games.first(where: { $0.no == gameNo }) {
            NavigationLink(value: game) {
                HStack {
                    Text(game.titleKo)
                    Spacer()
                    Image(systemName: "chevron.right")
                        .accessibilityHidden(true)
                }
            }
            .beaverTypography(.body1.weight(.bold))
        } else {
            Text("\(gameNo)번 부스")
                .beaverTypography(.body1.weight(.bold))
        }
    }
}
