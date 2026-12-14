import BeaverDesignSystem
import ComposableArchitecture
import SwiftUI

struct ReviewModerationMenu: View {
    private let review: Review
    private let otherReview: PublishedReview?
    let store: StoreOf<ReviewListFeature>

    init(review: PublishedReview, store: StoreOf<ReviewListFeature>) {
        self.review = review.review
        self.otherReview = review.isMine ? nil : review
        self.store = store
    }

    init(ownReview: Review, store: StoreOf<ReviewListFeature>) {
        self.review = ownReview
        self.otherReview = nil
        self.store = store
    }

    var body: some View {
        if let otherReview {
            Menu {
                Menu("평론 신고", systemImage: "flag") {
                    ForEach(ReviewReportReason.allCases, id: \.self) { reason in
                        Button(reason.title) { store.send(.reportRequested(otherReview.id, reason)) }
                    }
                }
                if let authorID = otherReview.authorID {
                    Button("이 작성자 차단", systemImage: "person.slash", role: .destructive) {
                        store.send(.blockAuthor(id: authorID, name: review.displayAuthor))
                    }
                }
            } label: {
                icon("ellipsis")
            }
            .accessibilityLabel("평론 옵션")
            .disabled(store.isReporting)
        } else {
            Button(role: .destructive) {
                store.send(.deleteReviewTapped(review))
            } label: {
                icon("trash")
            }
            .buttonStyle(.plain)
            .accessibilityLabel("내 평론 삭제")
            .disabled(store.isDeletingReview)
        }
    }

    private func icon(_ name: String) -> some View {
        Image(systemName: name)
            .font(.body.weight(.semibold))
            .foregroundStyle(BeaverUI.ColorToken.Text.secondary)
            .frame(width: 44, height: 44)
            .contentShape(Rectangle())
    }
}

struct ReviewModerationAlert: ViewModifier {
    @Bindable var store: StoreOf<ReviewListFeature>

    func body(content: Content) -> some View {
        content.alert($store.scope(state: \.notice, action: \.notice))
    }
}

nonisolated struct BlockedReviewAuthor: Codable, Equatable, Identifiable, Sendable {
    let id: String
    let name: String
}

extension SharedKey where Self == FileStorageKey<IdentifiedArrayOf<BlockedReviewAuthor>>.Default {
    static var blockedReviewAuthors: Self {
        Self[.fileStorage(.documentsDirectory.appending(component: "blocked-review-authors.json")), default: []]
    }
}

extension SharedKey where Self == AppStorageKey<Set<String>>.Default {
    nonisolated static var reportedReviewIDs: Self {
        Self[.appStorage("reported-review-ids"), default: []]
    }
}

extension SharedKey where Self == AppStorageKey<Int>.Default {
    nonisolated static var reviewFeedRevision: Self {
        Self[.appStorage("review-feed-revision"), default: 0]
    }
}
