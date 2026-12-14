import BeaverDesignSystem
import ComposableArchitecture
import SwiftUI

struct ReviewTabView: View {
    let onScan: () -> Void
    @State private var store: StoreOf<ReviewTabFeature>
    @State private var isVisible = false
    @Environment(\.scenePhase) private var scenePhase

    init(onScan: @escaping () -> Void, onShowBooth: @escaping @MainActor @Sendable (CatalogGame) -> Void) {
        self.onScan = onScan
        _store = State(initialValue: Store(initialState: ReviewTabFeature.State()) {
            ReviewTabFeature(onShowBooth: onShowBooth)
        })
    }

    private var list: StoreOf<ReviewListFeature> {
        store.scope(state: \.reviewList, action: \.reviewList)
    }

    var body: some View {
        @Bindable var store = store
        let latest = store.latestReview
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: BeaverUI.Spacing._12) {
                    header
                    if let latest {
                        featured(latest)
                            .transition(.swapFade)
                    }
                    allReviews(featuredID: latest?.id)
                }
                .padding(.horizontal, BeaverUI.Spacing._16)
                .padding(.top, BeaverUI.Spacing._16)
                .padding(.bottom, BeaverUI.Spacing._24)
            }
            .scrollBounceBehavior(.basedOnSize)
            .analyticsScreen(.reviewFeed)
            .background(BeaverUI.ColorToken.Surface.background)
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(item: $store.selectedReviewID) { id in
                VisitorReviewDetailView(reviewID: id, store: store)
            }
            .refreshable {
                await Task { await list.send(.refresh).finish() }.value
            }
        }
        .fullScreenCover(item: $store.scope(state: \.editor, action: \.editor)) { editorStore in
            ReviewEditorView(store: editorStore)
        }
        .onAppear {
            isVisible = true
            list.send(.refreshFeedIfNeeded)
        }
        .onDisappear { isVisible = false }
        .onChange(of: list.revision) { _, _ in list.send(.refreshFeedIfNeeded) }
        .onChange(of: scenePhase) { _, phase in
            if isVisible, phase == .active { list.send(.refreshFeedIfNeeded) }
        }
    }

    private var header: some View {
        HStack(spacing: BeaverUI.Spacing._4) {
            Text("모든 방문자 평론")
                .beaverTypography(.largeTitle)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: 0)
            Button(action: onScan) {
                Label("간판 찍으러 가기", systemImage: "camera")
                    .labelStyle(.iconOnly)
                    .font(.system(size: 18))
                    .foregroundStyle(BeaverUI.ColorToken.Text.secondary)
                    .frame(width: 44, height: 44)
                    .contentShape(.rect)
            }
            .buttonStyle(PressScaleButtonStyle())
        }
        .foregroundStyle(BeaverUI.ColorToken.neutralPrimary)
        .padding(.bottom, BeaverUI.Spacing._4)
    }

    private func featured(_ published: PublishedReview) -> some View {
        VStack(alignment: .leading, spacing: BeaverUI.Spacing._12) {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .bottom, spacing: BeaverUI.Spacing._8) {
                    sectionTitle("지금 막 올라온 평론")
                    updateTime
                }
                VStack(alignment: .leading, spacing: BeaverUI.Spacing._4) {
                    sectionTitle("지금 막 올라온 평론")
                    updateTime
                }
            }
            reviewLink(published, isFeatured: true)
        }
    }

    @ViewBuilder
    private var updateTime: some View {
        if let lastUpdated = list.lastUpdated {
            let time = lastUpdated.formatted(.verbatim(
                "\(day: .defaultDigits)일 \(hour: .twoDigits(clock: .twentyFourHour, hourCycle: .zeroBased)):\(minute: .twoDigits):\(second: .twoDigits)",
                locale: Locale(identifier: "ko_KR"), timeZone: .current, calendar: .current
            ))
            Text("\(time) 업데이트")
                .beaverTypography(.caption2)
                .foregroundStyle(BeaverUI.ColorToken.Text.contentSecondary)
                .fixedSize(horizontal: true, vertical: false)
        }
    }

    private func allReviews(featuredID: PublishedReview.ID?) -> some View {
        @Bindable var store = store
        let reviews = store.sortedReviews
        let gridReviews = reviews.filter { $0.id != featuredID }
        return VStack(alignment: .leading, spacing: BeaverUI.Spacing._24) {
            if list.didLoad {
                VStack(alignment: .leading, spacing: BeaverUI.Spacing._12) {
                    sectionTitle("전체 평론 \(list.displayedCount)개")
                    SegmentedToggle(options: ReviewTabFeature.Sort.allCases, title: \.title,
                                    selection: $store.sort, appearance: .system)
                        .accessibilityLabel("평론 정렬")
                }
            }

            if list.loadFailure == .refresh {
                retry(list.didLoad ? "평론을 새로 고치지 못했어요" : "평론을 불러오지 못했어요", action: .refresh)
            }
            if !gridReviews.isEmpty {
                let columns = Array(repeating: GridItem(.flexible(), spacing: BeaverUI.Spacing._10), count: 2)
                LazyVGrid(columns: columns, spacing: BeaverUI.Spacing._12) {
                    ForEach(gridReviews) { published in reviewLink(published) }
                }
            } else if reviews.isEmpty, list.nextCursor == nil, !list.loadFailed {
                if list.isLoading || !list.didLoad {
                    ProgressView("평론 불러오는 중")
                        .frame(maxWidth: .infinity, minHeight: 160)
                        .foregroundStyle(BeaverUI.ColorToken.Text.secondary)
                } else {
                    ContentUnavailableView {
                        Label("아직 남긴 평론이 없어요", systemImage: "pencil.tip")
                    } actions: {
                        Button("간판 찍으러 가기", action: onScan)
                            .buttonStyle(.capsulePrimary)
                    }
                }
            }
            paginationFooter
        }
        .motion(Motion.swap, value: reviews.isEmpty)
    }

    @ViewBuilder
    private var paginationFooter: some View {
        if list.loadFailure == .nextPage {
            retry("평론을 더 불러오지 못했어요", action: .loadMore)
        } else if let cursor = list.nextCursor, !list.loadFailed {
            Color.clear
                .frame(height: 44)
                .overlay {
                    if list.isLoading {
                        ProgressView("평론 더 불러오는 중")
                            .foregroundStyle(BeaverUI.ColorToken.Text.secondary)
                    }
                }
                .onScrollVisibilityChange(threshold: 0.1) { isVisible in
                    if isVisible, list.nextCursor == cursor, !list.loadFailed {
                        list.send(.loadMore)
                    }
                }
                // 차단 등으로 카드가 늘지 않아도 다음 커서의 표시 여부를 다시 확인한다.
                .id(cursor)
        }
    }

    private func sectionTitle(_ title: String) -> some View {
        Text(title)
            .beaverTypography(.title2)
            .foregroundStyle(BeaverUI.ColorToken.Text.contentPrimary)
            .accessibilityAddTraits(.isHeader)
    }

    private func retry(_ message: String, action: ReviewListFeature.Action) -> some View {
        VStack(spacing: BeaverUI.Spacing._12) {
            Text(message)
                .beaverTypography(.body2)
                .foregroundStyle(BeaverUI.ColorToken.Text.secondary)
            Button("다시 시도") { list.send(action) }
                .buttonStyle(.capsuleSecondary)
        }
        .frame(maxWidth: .infinity)
    }

    private func reviewLink(_ published: PublishedReview, isFeatured: Bool = false) -> some View {
        Button {
            store.send(.binding(.set(\.selectedReviewID, published.id)))
        } label: {
            ReviewFeedCardView(published: published, isFeatured: isFeatured)
        }
        .buttonStyle(PressScaleButtonStyle(pressedScale: 0.98))
    }
}
