import ComposableArchitecture
import Foundation

@Reducer
struct ReviewEditorFeature {
    static let maximumTextLength = 100
    static let maximumAuthorLength = 30

    @ObservableState
    struct State: Equatable {
        let game: CatalogGame
        private(set) var existingReview: Review? = nil
        var stars = 5
        var text = ""
        var authorName = ""
        var showsCommunityRules = false
        var monitorConsent = false
        var isSubmitting = false
        var isTakingLonger = false
        var submissionError: ReviewSaveError?
        var savedReview: SavedReview?
        @Shared(.reviews) var reviews
        @Shared(.appStorage("review-community-rules-accepted")) var hasAcceptedCommunityRules = false

        init(game: CatalogGame, existingReview: Review? = nil) {
            self.game = game
            let existing = existingReview ?? reviews[id: game.no]
            self.existingReview = existing
            if let existing {
                stars = max(1, existing.stars)
                text = existing.text
                authorName = existing.authorName ?? ""
                monitorConsent = existing.monitorConsent == true
            }
        }

        var isEditing: Bool { existingReview != nil }
        var trimmedText: String { text.trimmingCharacters(in: .whitespacesAndNewlines) }

        // 별표 치환으로 길어진 저장본도 다시 열어 수정할 수 있다.
        var textLimit: Int { max(ReviewEditorFeature.maximumTextLength, existingReview?.text.count ?? 0) }
        var authorNameLimit: Int { max(ReviewEditorFeature.maximumAuthorLength, existingReview?.authorName?.count ?? 0) }

        var canSubmit: Bool {
            !isSubmitting && savedReview == nil
                && hasAcceptedCommunityRules
                && (1...5).contains(stars)
                && text.count <= textLimit
                && authorName.count <= authorNameLimit
                && !trimmedText.isEmpty
                && trimmedText.utf8.count <= 4096
                && authorName.utf8.count <= 1024
        }
    }

    enum Action: BindableAction {
        case binding(BindingAction<State>)
        case viewDidAppear
        case acceptCommunityRulesTapped
        case deferCommunityRulesTapped
        case communityRulesSheetDismissed
        case closeButtonTapped
        case submitButtonTapped
        case publishSucceeded(SavedReview)
        case publishFailed(ReviewSaveError)
        case submissionTakingLonger
        case continueButtonTapped
        case browseReviewsButtonTapped
        case delegate(Delegate)

        @CasePathable
        enum Delegate: Equatable {
            case continueExploring
            case browseReviews
        }
    }

    @Dependency(\.dismiss) var dismiss
    @Dependency(\.date.now) var now
    @Dependency(\.reviewClient) var reviewClient
    @Dependency(\.continuousClock) var clock
    @Dependency(\.analytics) private var analytics

    nonisolated private enum CancelID { case submissionNotice }

    var body: some Reducer<State, Action> {
        BindingReducer()
            .onChange(of: \.text) { _, text in
                Reduce { state, _ in
                    if text.count > state.textLimit {
                        state.text = String(text.prefix(state.textLimit))
                    }
                    return .none
                }
            }
            .onChange(of: \.authorName) { _, authorName in
                Reduce { state, _ in
                    if authorName.count > state.authorNameLimit {
                        state.authorName = String(authorName.prefix(state.authorNameLimit))
                    }
                    return .none
                }
            }

        Reduce { state, action in
            switch action {
            case .binding, .delegate:
                return .none

            case .viewDidAppear:
                state.showsCommunityRules = !state.hasAcceptedCommunityRules
                return .none

            case .acceptCommunityRulesTapped:
                guard state.showsCommunityRules else { return .none }
                analytics.log(.reviewRulesAgree(boothCode: state.game.displayBooth))
                state.$hasAcceptedCommunityRules.withLock { $0 = true }
                state.showsCommunityRules = false
                return .none

            case .deferCommunityRulesTapped:
                guard state.showsCommunityRules else { return .none }
                analytics.log(.reviewRulesLater(boothCode: state.game.displayBooth))
                state.showsCommunityRules = false
                return .none

            case .communityRulesSheetDismissed:
                guard !state.hasAcceptedCommunityRules else { return .none }
                return .send(.closeButtonTapped)

            case .closeButtonTapped:
                guard !state.isSubmitting || state.isTakingLonger else { return .none }
                return .run { _ in await dismiss() }

            case .submitButtonTapped:
                guard state.canSubmit else { return .none }
                let authorName = state.authorName.trimmingCharacters(in: .whitespacesAndNewlines)
                let review = Review(
                    gameNo: state.game.no,
                    score: state.stars * 20,
                    text: state.trimmedText,
                    tags: state.existingReview?.tags ?? [],
                    date: now,
                    authorName: authorName.isEmpty ? nil : authorName,
                    monitorConsent: state.monitorConsent
                )
                let boothCode = state.game.displayBooth
                let mode = AnalyticsEvent.EditorMode(isEditing: state.isEditing)
                state.isSubmitting = true
                state.submissionError = nil
                return .merge(
                    .run { send in
                        do {
                            let saved = try await reviewClient.publish(review)
                            await analytics.log(.reviewSubmit(boothCode: boothCode, mode: mode, metrics: .init(saved.review)))
                            await send(.publishSucceeded(saved))
                        } catch is CancellationError {
                            return
                        } catch {
                            let failure = error as? ReviewSaveError ?? (error is URLError ? .unavailable : .unknown)
                            await analytics.log(.reviewSubmitFail(boothCode: boothCode, reason: failure))
                            await send(.publishFailed(failure))
                        }
                    },
                    .run { [clock] send in
                        try await clock.sleep(for: .seconds(8))
                        await send(.submissionTakingLonger)
                    }
                    .cancellable(id: CancelID.submissionNotice, cancelInFlight: true)
                )

            case .submissionTakingLonger:
                if state.isSubmitting { state.isTakingLonger = true }
                return .none

            case let .publishSucceeded(saved):
                state.isSubmitting = false
                state.isTakingLonger = false
                state.savedReview = saved
                return .cancel(id: CancelID.submissionNotice)

            case let .publishFailed(error):
                state.isSubmitting = false
                state.isTakingLonger = false
                state.submissionError = error
                return .cancel(id: CancelID.submissionNotice)

            case .continueButtonTapped:
                guard state.savedReview != nil else { return .none }
                return .send(.delegate(.continueExploring))

            case .browseReviewsButtonTapped:
                guard state.savedReview != nil else { return .none }
                return .send(.delegate(.browseReviews))
            }
        }
    }
}

nonisolated enum ReviewCommunityRules {
    static let url = URL(string: "https://fpmaps-beaverrocks2026.github.io/beaver-ios/terms/")
}
