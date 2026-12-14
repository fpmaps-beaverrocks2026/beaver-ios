import BeaverDesignSystem
import ComposableArchitecture
import SwiftUI

struct VisitorReviewDetailView: View {
    let reviewID: PublishedReview.ID
    @Bindable var store: StoreOf<ReviewTabFeature>

    private var list: StoreOf<ReviewListFeature> {
        store.scope(state: \.reviewList, action: \.reviewList)
    }

    private var published: PublishedReview? {
        list.visibleReviews.first { $0.id == reviewID }
    }

    var body: some View {
        let game = published.flatMap { Catalog.bundled.games.booth($0.review.gameNo) }
        Group {
            if let published {
                detail(published.review, game: game)
            } else {
                ContentUnavailableView("표시할 수 없는 평론이에요", systemImage: "doc.text")
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background { backdrop }
        .navigationTitle(game?.titleKo ?? "평론")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
        .tint(BeaverUI.ColorToken.Text.primary)
        .toolbar {
            if let published {
                ToolbarItem(placement: .topBarTrailing) {
                    ReviewModerationMenu(review: published, store: list)
                }
                .sharedBackgroundVisibility(.hidden)
            }
        }
        .modifier(ReviewModerationAlert(store: list))
        .navigationDestination(item: $store.scope(state: \.boothDetail, action: \.boothDetail)) { detailStore in
            GameDetailView(store: detailStore)
        }
    }

    private func detail(_ review: Review, game: CatalogGame?) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                if let game {
                    BoothBannerCard(game: game, style: .hero) {
                        Image(systemName: "chevron.right")
                            .font(.system(size: 16, weight: .medium))
                            .foregroundStyle(BeaverUI.ColorToken.Text.secondary)
                            .frame(width: 24, height: 24)
                            .accessibilityHidden(true)
                    }
                    .onTap(hint: "부스 상세 열기") { store.send(.boothTapped(game)) }
                }
                VStack(alignment: .leading, spacing: 36) {
                    rating(review.stars)
                    comment(review, boothTitle: game?.titleKo ?? "\(review.gameNo)번 부스")
                }
                .padding(.horizontal, 29)
                .padding(.top, 45)
            }
            .padding(.horizontal, BeaverUI.Spacing._16)
            .padding(.top, BeaverUI.Spacing._20)
            .padding(.bottom, BeaverUI.Spacing._24)
        }
        .scrollBounceBehavior(.basedOnSize)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if let game {
                writeButton(game)
                    .padding(.horizontal, BeaverUI.Spacing._16)
                    .padding(.bottom, BeaverUI.Spacing._16)
            }
        }
    }

    private func rating(_ stars: Int) -> some View {
        HStack(spacing: 0) {
            ForEach(0..<StarRatingView.maximum, id: \.self) { index in
                Image(systemName: "star.fill")
                    .resizable()
                    .scaledToFit()
                    .foregroundStyle(index < stars
                        ? AnyShapeStyle(BeaverUI.ColorToken.Button.primaryGradient)
                        : AnyShapeStyle(BeaverUI.ColorToken.Rating.empty))
                    .frame(maxWidth: 59)
            }
        }
        .frame(height: 65)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("별 5개 중 \(stars)개")
    }

    private func comment(_ review: Review, boothTitle: String) -> some View {
        VStack(alignment: .leading, spacing: BeaverUI.Spacing._8) {
            Text(verbatim: ReviewContentFilter.maskProfanity(in: review.text))
                .beaverTypography(.title2)
                .foregroundStyle(BeaverUI.ColorToken.Text.primary)
                .fixedSize(horizontal: false, vertical: true)
            VStack(alignment: .leading, spacing: BeaverUI.Spacing._4) {
                Text(boothTitle)
                    .beaverTypography(.body2.weight(.bold))
                    .foregroundStyle(BeaverUI.ColorToken.Text.primary)
                let author = ReviewContentFilter.maskProfanity(in: review.displayAuthor)
                let timestamp = review.date.formatted(.dateTime.month().day().hour().minute())
                Text("\(author) · \(timestamp)")
                    .beaverTypography(.caption1)
                    .foregroundStyle(BeaverUI.ColorToken.Text.secondary)
            }
            .accessibilityElement(children: .combine)
        }
    }

    private func writeButton(_ game: CatalogGame) -> some View {
        let isEditing = store.state.ownReview(for: game) != nil
        return Button {
            store.send(.writeReviewTapped(game))
        } label: {
            HStack(spacing: BeaverUI.Spacing._8) {
                Image(systemName: "pencil.tip")
                    .font(.system(size: 22))
                    .accessibilityHidden(true)
                Text(isEditing ? "내 평론 수정하기" : "나도 평론 남기기")
                    .beaverTypography(.body2)
            }
            .foregroundStyle(BeaverUI.ColorToken.Button.primaryText)
            .padding(.horizontal, BeaverUI.Spacing._12)
            .frame(maxWidth: .infinity, minHeight: 48)
            .background(BeaverUI.ColorToken.Button.primaryGradient, in: .capsule)
            .contentShape(.capsule)
        }
        .buttonStyle(PressScaleButtonStyle(pressedScale: 0.98))
        .disabled(list.isDeletingReview)
    }

    private var backdrop: some View {
        GeometryReader { geometry in
            let diameter: CGFloat = 471
            Circle()
                .fill(LinearGradient(
                    colors: [BeaverUI.ColorToken.primaryDark.opacity(0.24), .clear],
                    startPoint: .topLeading,
                    endPoint: .center
                ))
                .frame(width: diameter, height: diameter)
                .position(x: geometry.size.width * 0.4 + diameter / 2,
                          y: geometry.size.height * 0.5 + diameter / 2)
        }
        .background(BeaverUI.ColorToken.Surface.background)
        .clipped()
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}
