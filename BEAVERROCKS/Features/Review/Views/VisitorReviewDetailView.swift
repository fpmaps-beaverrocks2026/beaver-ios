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
            } else if list.reportedReviewIDs.contains(reviewID) {
                ContentUnavailableView("신고한 평론을 숨겼어요", systemImage: "eye.slash")
            } else {
                ContentUnavailableView("표시할 수 없는 평론이에요", systemImage: "doc.text")
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background { backdrop }
        .navigationTitle(game?.titleKo ?? "평론")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
        .toolbar(.visible, for: .tabBar)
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
                    boothHeader(game)
                }
                VStack(alignment: .leading, spacing: 36) {
                    rating(review.stars)
                    comment(review, boothTitle: game?.titleKo ?? "\(review.gameNo)번 부스")
                }
                .padding(.horizontal, 29)
                .padding(.top, 45)
            }
            .padding(.horizontal, BeaverUI.Spacing._16)
            .padding(.top, 14)
            .padding(.bottom, BeaverUI.Spacing._24)
        }
        .scrollBounceBehavior(.basedOnSize)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if let game {
                writeButton(game)
                    .padding(.horizontal, BeaverUI.Spacing._16)
                    .padding(.bottom, 18)
            }
        }
    }

    private func boothHeader(_ game: CatalogGame) -> some View {
        let subtitle = ([game.eventBooth?.hallName].compactMap { $0 } + [game.displayBooth] + game.genres.prefix(1))
            .joined(separator: " · ")
        return Button {
            store.send(.boothTapped(game))
        } label: {
            GameArtBackgroundView(art: game.art)
                .frame(height: 120)
                .overlay {
                    LinearGradient(stops: [
                        .init(color: .black.opacity(0.7), location: 0),
                        .init(color: .black.opacity(0.3), location: 0.42308),
                    ], startPoint: .leading, endPoint: .trailing)
                }
                .overlay(alignment: .bottom) {
                    HStack(alignment: .bottom, spacing: BeaverUI.Spacing._8) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(game.titleKo)
                                .beaverTypography(.title1)
                                .foregroundStyle(BeaverUI.ColorToken.Text.contentPrimary)
                                .lineLimit(1)
                                .minimumScaleFactor(0.7)
                            Text(subtitle)
                                .beaverTypography(.caption1)
                                .foregroundStyle(BeaverUI.ColorToken.Text.contentSecondary)
                                .lineLimit(1)
                        }
                        Spacer(minLength: 0)
                        Image(systemName: "chevron.right")
                            .font(.system(size: 16, weight: .medium))
                            .foregroundStyle(BeaverUI.ColorToken.Text.contentPrimary)
                            .frame(width: 24, height: 24)
                            .background {
                                Circle()
                                    .fill(RadialGradient(colors: [.black.opacity(0.65), .clear],
                                                         center: .center, startRadius: 8, endRadius: 28))
                                    .frame(width: 56, height: 56)
                            }
                            .accessibilityHidden(true)
                    }
                    .multilineTextAlignment(.leading)
                    .padding(BeaverUI.Spacing._16)
                }
                .clipShape(.rect(cornerRadius: BoothBannerMetrics.cornerRadius))
                .contentShape(.rect(cornerRadius: BoothBannerMetrics.cornerRadius))
        }
        .buttonStyle(PressScaleButtonStyle(pressedScale: 0.98))
        .accessibilityHint("부스 상세 열기")
    }

    private func rating(_ stars: Int) -> some View {
        HStack(spacing: 0) {
            ForEach(0..<StarRatingView.maximum, id: \.self) { index in
                Image(systemName: "star.fill")
                    .resizable()
                    .scaledToFit()
                    .foregroundStyle(index < stars
                        ? AnyShapeStyle(BeaverUI.ColorToken.Rating.reviewGradient)
                        : AnyShapeStyle(BeaverUI.ColorToken.Rating.empty))
                    .frame(maxWidth: .infinity)
            }
        }
        .frame(maxWidth: 297)
        .frame(height: 65)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("별 5개 중 \(stars)개")
    }

    private func comment(_ review: Review, boothTitle: String) -> some View {
        VStack(alignment: .leading, spacing: BeaverUI.Spacing._8) {
            Text(verbatim: ReviewContentFilter.maskProfanity(in: review.text))
                .beaverTypography(.title2)
                .foregroundStyle(BeaverUI.ColorToken.Text.contentPrimary)
                .fixedSize(horizontal: false, vertical: true)
            VStack(alignment: .leading, spacing: BeaverUI.Spacing._4) {
                Text(boothTitle)
                    .beaverTypography(.body2.weight(.bold))
                    .foregroundStyle(BeaverUI.ColorToken.Text.contentPrimary)
                let author = ReviewContentFilter.maskProfanity(in: review.displayAuthor)
                let timestamp = review.date.formatted(.dateTime.month().day().hour().minute())
                Text("\(author) · \(timestamp)")
                    .beaverTypography(.caption1)
                    .foregroundStyle(BeaverUI.ColorToken.Text.contentSecondary)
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
                    .rotationEffect(.degrees(-45))
                    .frame(width: 24, height: 24)
                    .accessibilityHidden(true)
                Text(isEditing ? "내 평론 수정하기" : "나도 평론 남기기")
                    .beaverTypography(.body2)
            }
            .foregroundStyle(BeaverUI.ColorToken.Text.contentPrimary)
            .padding(.horizontal, BeaverUI.Spacing._12)
            .frame(maxWidth: .infinity, minHeight: 48)
            .background(BeaverUI.ColorToken.Button.writeReviewGradient, in: .capsule)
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
