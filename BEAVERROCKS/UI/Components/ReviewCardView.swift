import BeaverDesignSystem
import SwiftUI

/// 평론 한 장: 작성자 → 별점 → 따옴표로 감싼 한 줄 평. 부스 상세의 평론 탭에서 쓴다.
struct ReviewCardView: View {
    /// 작성자 이름 (닉네임이 없으면 「익명 비버」).
    let author: String
    /// 채울 별 개수 (0~5).
    let stars: Int
    /// 한 줄 평.
    let text: String
    var showsModerationMenu = false

    var body: some View {
        // Hi-Fi: 작성자 12 → 별 → 한 줄 평 14.
        VStack(alignment: .leading, spacing: BeaverUI.Spacing._8) {
            VStack(alignment: .leading, spacing: BeaverUI.Spacing._4) {
                Text(verbatim: ReviewContentFilter.maskProfanity(in: author))
                    .beaverTypography(.caption2)
                    .foregroundStyle(BoothScreenColors.secondaryText)
                    .padding(.trailing, showsModerationMenu ? 36 : 0)
                StarRatingView(stars: stars)
            }
            Text(verbatim: "“\(ReviewContentFilter.maskProfanity(in: text))”")
                .beaverTypography(.caption1)
                .foregroundStyle(BoothScreenColors.primaryText)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding([.leading, .vertical], BeaverUI.Spacing._16)
        .padding(.trailing, BeaverUI.Spacing._20)
        .background(BeaverUI.ColorToken.Surface.card, in: .rect(cornerRadius: BeaverUI.Radius.bookSearch))
        .accessibilityElement(children: .combine)
    }
}

extension ReviewCardView {
    /// 저장된 평론으로 카드를 만든다.
    init(review: Review, author: String, showsModerationMenu: Bool = false) {
        self.init(author: author, stars: review.stars, text: review.text, showsModerationMenu: showsModerationMenu)
    }
}

/// 카드와 같은 모양의 빈 상태 안내 (문구 + 빈 별).
struct ReviewPlaceholderCardView: View {
    /// 안내 문구.
    let message: String
    /// 빈 별을 함께 보여줄지.
    var showsStars = true

    var body: some View {
        VStack(spacing: BeaverUI.Spacing._4) {
            Text(message)
                .beaverTypography(.caption1)
                .foregroundStyle(BoothScreenColors.primaryText)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            if showsStars {
                ViewThatFits(in: .horizontal) {
                    StarRatingView(stars: 0, size: 52, spacing: -4, showsLabel: false)
                    StarRatingView(stars: 0, size: 36, spacing: -3, showsLabel: false)
                }
                .frame(height: 52)
                .accessibilityHidden(true)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, showsStars ? BeaverUI.Spacing._12 : BeaverUI.Spacing._16)
        .padding(.horizontal, BeaverUI.Spacing._16)
        .background(BeaverUI.ColorToken.Surface.card, in: .rect(cornerRadius: BeaverUI.Radius.bookSearch))
    }
}

#Preview {
    VStack(spacing: 12) {
        ReviewCardView(author: "익명 비버", stars: 5, text: "손맛이 좋은 퍼즐 게임")
        ReviewPlaceholderCardView(message: "아직 내가 남긴 평론이 없어요.\n아래 버튼으로 평론을 작성하고 공유해보세요!")
    }
    .padding()
    .background(BeaverUI.ColorToken.Surface.background)
}
