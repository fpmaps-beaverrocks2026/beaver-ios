import ComposableArchitecture
import Foundation

@Reducer
struct ReviewListFeature {
    private static let feedRefreshInterval: TimeInterval = 60

    struct FeedRequest: Equatable {
        let startedAt: Date
        let revision: Int
    }

    nonisolated enum LoadFailure: Equatable, Sendable { case refresh, nextPage }

    @ObservableState
    struct State: Equatable {
        var game: CatalogGame?
        var reviews: IdentifiedArrayOf<PublishedReview> = []
        var nextCursor: ReviewCursor?
        var isLoading = false
        var didLoad = false
        var loadFailure: LoadFailure?
        var lastUpdated: Date?
        var lastFeedRequest: FeedRequest?
        var totalCount: Int?
        var isReporting = false
        var isDeletingReview = false
        @Shared(.reviews) var localReviews
        @Shared(.blockedReviewAuthors) var blockedAuthors
        @Shared(.reviewFeedRevision) var revision
        @Presents var notice: AlertState<Action.Notice>?

        func ownReview(for gameNo: Int) -> Review? {
            localReviews[id: gameNo] ?? reviews.first { $0.isMine && $0.review.gameNo == gameNo }?.review
        }

        func canDelete(_ review: Review) -> Bool {
            let local = localReviews[id: review.gameNo]
            guard let receipt = review.saveReceipt else { return local == review }
            if local?.saveReceipt == receipt { return true }
            guard let published = reviews[id: receipt.reviewID] else { return false }
            return published.isMine && published.review.gameNo == review.gameNo && published.review.saveReceipt == receipt
        }

        var visibleReviews: [PublishedReview] {
            reviews.filter { review in
                guard let authorID = review.authorID else { return true }
                return blockedAuthors[id: authorID] == nil
            }
        }

        // 서버 집계에는 차단한 작성자도 포함된다. 집계가 없으면 보이는 평론만 센다.
        var displayedCount: Int { totalCount ?? visibleReviews.count }
        /// 개수 표시. 집계를 못 받았는데 더 읽을 페이지가 남았으면 읽은 수 뒤에 +를 붙인다.
        var displayedCountText: String {
            if let totalCount { return "\(totalCount)" }
            return nextCursor == nil ? "\(visibleReviews.count)" : "\(visibleReviews.count)+"
        }
        var loadFailed: Bool { loadFailure != nil }
    }

    enum Action {
        case refresh
        case refreshFeedIfNeeded
        case loadMore
        case pageLoaded(ReviewPage, append: Bool)
        case feedLoaded(ReviewPage, totalCount: Int?, at: Date)
        case loadFailed(LoadFailure)
        case reportRequested(String, ReviewReportReason)
        case reportFinished(ReviewReportDraft, mailOpened: Bool)
        case blockAuthor(id: String, name: String)
        case deleteReviewTapped(Review)
        case deletionFinished(Review, ReviewSaveError?)
        case notice(PresentationAction<Notice>)

        @CasePathable
        enum Notice: Equatable {
            case undoBlock(String)
            case copyReport(ReviewReportDraft)
            case confirmDelete(Review)
        }
    }

    @Dependency(\.reviewClient) var reviewClient
    @Dependency(\.date) var date
    @Dependency(\.analytics) private var analytics

    nonisolated private enum CancelID: Hashable { case request(Int?) }

    var body: some Reducer<State, Action> {
        Reduce { state, action in
            switch action {
            case .refresh:
                return load(&state, after: nil)

            case .refreshFeedIfNeeded:
                guard state.game == nil else { return .none }
                if let request = state.lastFeedRequest, request.revision == state.revision {
                    let lastRead = max(request.startedAt, state.lastUpdated ?? request.startedAt)
                    guard !state.isLoading,
                          date.now.timeIntervalSince(lastRead) >= Self.feedRefreshInterval else { return .none }
                }
                return load(&state, after: nil)

            case .loadMore:
                guard !state.isLoading, let cursor = state.nextCursor else { return .none }
                return load(&state, after: cursor)

            case let .pageLoaded(page, append):
                apply(page, append: append, to: &state)
                return .none

            case let .feedLoaded(page, totalCount, updatedAt):
                apply(page, append: false, to: &state)
                state.lastUpdated = updatedAt
                state.totalCount = totalCount
                return .none

            case let .loadFailed(failure):
                state.isLoading = false
                state.loadFailure = failure
                return .none

            case let .reportRequested(reviewID, reason):
                guard !state.isReporting, let published = state.reviews[id: reviewID] else { return .none }
                state.isReporting = true
                let draft = ReviewReportDraft(reviewID: reviewID, gameNo: published.review.gameNo, reason: reason)
                return .run { send in
                    let mailOpened: Bool
                    do {
                        try await reviewClient.report(draft)
                        mailOpened = true
                    } catch {
                        mailOpened = false
                    }
                    await analytics.log(.reviewReport(reason, mailOpened: mailOpened))
                    await send(.reportFinished(draft, mailOpened: mailOpened))
                }

            case let .reportFinished(draft, mailOpened):
                state.isReporting = false
                state.notice = AlertState {
                    TextState(mailOpened ? "메일 앱에서 신고를 보내 주세요" : "메일 앱을 열지 못했어요")
                } actions: {
                    ButtonState(action: .copyReport(draft)) { TextState("신고 내용 복사") }
                    ButtonState(role: .cancel) { TextState("확인") }
                } message: {
                    TextState(mailOpened
                        ? "신고 내용이 채워진 메일을 보내면 운영팀이 확인합니다."
                        : "신고 내용을 복사해 사용하는 메일 서비스로 보내 주세요.")
                }
                return .none

            case let .blockAuthor(id, name):
                if state.blockedAuthors[id: id] == nil { analytics.log(.authorBlock) }
                _ = state.$blockedAuthors.withLock { $0.updateOrAppend(BlockedReviewAuthor(id: id, name: name)) }
                state.notice = AlertState {
                    TextState("작성자를 차단했어요")
                } actions: {
                    ButtonState(role: .cancel) { TextState("확인") }
                    ButtonState(action: .undoBlock(id)) { TextState("차단 취소") }
                } message: {
                    TextState("이 작성자의 평론은 두 평론 목록에서 숨겨집니다.")
                }
                return .none

            case let .notice(.presented(.undoBlock(id))):
                let removed = state.$blockedAuthors.withLock { $0.remove(id: id) }
                if removed != nil { analytics.log(.authorUnblock) }
                return .none

            case let .notice(.presented(.copyReport(draft))):
                return .run { _ in await reviewClient.copyReport(draft) }

            case let .deleteReviewTapped(review):
                guard !state.isDeletingReview, state.canDelete(review) else { return .none }
                state.notice = AlertState {
                    TextState("이 평론을 삭제할까요?")
                } actions: {
                    ButtonState(role: .destructive, action: .confirmDelete(review)) { TextState("삭제") }
                    ButtonState(role: .cancel) { TextState("취소") }
                } message: {
                    TextState(review.saveReceipt == nil
                              ? "이 기기에 저장된 평론이 삭제됩니다."
                              : "삭제한 평론은 앱과 행사 모니터에서도 내려가며 복구할 수 없어요.")
                }
                return .none

            case let .notice(.presented(.confirmDelete(review))):
                guard !state.isDeletingReview, state.canDelete(review) else { return .none }
                state.isDeletingReview = true
                let boothCode = Catalog.bundled.games.booth(review.gameNo)?.displayBooth ?? String(review.gameNo)
                return .run { send in
                    // A confirmed deletion can finish after leaving the screen.
                    let deletion = Task { try await reviewClient.deleteReview(review) }
                    do {
                        try await deletion.value
                        await analytics.log(.reviewDelete(boothCode: boothCode))
                        await send(.deletionFinished(review, nil))
                    } catch {
                        await send(.deletionFinished(review, error as? ReviewSaveError ?? .unavailable))
                    }
                }

            case let .deletionFinished(review, error):
                state.isDeletingReview = false
                if let error {
                    let message = switch error {
                    case .configuration: "평론 삭제 서버에 연결할 수 없어요. 운영팀에 문의해 주세요."
                    case .permissionDenied: "이 평론을 삭제할 권한을 확인하지 못했어요."
                    default: "잠시 후 다시 시도해 주세요."
                    }
                    state.notice = AlertState {
                        TextState("평론을 삭제하지 못했어요")
                    } actions: {
                        ButtonState(role: .cancel) { TextState("확인") }
                    } message: {
                        TextState(message)
                    }
                } else if let receipt = review.saveReceipt {
                    state.reviews.removeAll { $0.review.saveReceipt == receipt }
                }
                return .none

            case .notice:
                return .none
            }
        }
        .ifLet(\.$notice, action: \.notice)
    }

    private func apply(_ page: ReviewPage, append: Bool, to state: inout State) {
        state.isLoading = false
        state.didLoad = true
        state.nextCursor = page.nextCursor
        if !append { state.reviews.removeAll() }
        for review in page.reviews {
            state.reviews.updateOrAppend(review)
        }
    }

    private func load(_ state: inout State, after cursor: ReviewCursor?) -> Effect<Action> {
        state.isLoading = true
        state.loadFailure = nil
        let gameNo = state.game?.no
        let isFeedRefresh = gameNo == nil && cursor == nil
        if isFeedRefresh {
            state.lastFeedRequest = FeedRequest(startedAt: date.now, revision: state.revision)
        }
        return .run { send in
            do {
                // Spark 읽기 한도를 고려해 화면에 필요한 만큼 한 페이지씩 읽는다.
                let page = try await reviewClient.fetchPage(gameNo, cursor)
                if isFeedRefresh {
                    try Task.checkCancellation()
                    let totalCount = try? await reviewClient.fetchCount()
                    await send(.feedLoaded(page, totalCount: totalCount, at: date.now))
                } else {
                    await send(.pageLoaded(page, append: cursor != nil))
                }
            } catch {
                if !Task.isCancelled { await send(.loadFailed(cursor == nil ? .refresh : .nextPage)) }
            }
        }
        .cancellable(id: CancelID.request(gameNo), cancelInFlight: true)
    }
}
