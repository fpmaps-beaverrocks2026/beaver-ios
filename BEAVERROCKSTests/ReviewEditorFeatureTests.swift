import ComposableArchitecture
import Foundation
import Testing
@testable import BEAVERROCKS

@MainActor
@Suite("평론 작성")
struct ReviewEditorFeatureTests {
    let game = Catalog.bundled.games[0]
    let now = Date(timeIntervalSinceReferenceDate: 5_000)
    let receipt = ReviewSaveReceipt(projectID: "test", reviewID: "author_1")

    @Test(arguments: [(0, 0), (20, 1), (49, 2), (50, 3), (89, 4), (90, 5), (100, 5)])
    func 이전_점수를_별점으로_표시한다(score: Int, stars: Int) {
        let review = Review(gameNo: game.no, score: score, text: "이전 평론입니다", tags: [], date: now)
        #expect(review.stars == stars)
        #expect(review.displayAuthor == "익명")
    }

    @Test func 처음에는_별_영_개와_공개_동의_해제_상태로_시작한다() {
        let state = ReviewEditorFeature.State(game: game)
        #expect(state.stars == 0)
        #expect(!state.monitorConsent)
        #expect(!state.canSubmit)
    }

    @Test func 공백만_있으면_등록할_수_없고_한_글자라도_있으면_등록할_수_있다() {
        var state = ReviewEditorFeature.State(game: game)
        state.$hasAcceptedCommunityRules.withLock { $0 = true }
        state.stars = 5
        state.text = "  \n\t"
        #expect(!state.canSubmit)
        state.text = "  굿 \n"
        #expect(state.canSubmit)
    }

    @Test func 별을_하나_이상_골라야_등록할_수_있다() async {
        var state = ReviewEditorFeature.State(game: game)
        state.$hasAcceptedCommunityRules.withLock { $0 = true }
        state.text = "손맛이 좋은 게임이에요"
        let store = TestStore(initialState: state) { ReviewEditorFeature() } withDependencies: {
            $0.reviewClient.publish = { _ in
                Issue.record("별을 고르기 전에 저장을 요청했어요.")
                throw ReviewSaveError.unknown
            }
        }

        #expect(!store.state.canSubmit)
        await store.send(.submitButtonTapped)
        await store.send(.binding(.set(\.stars, 1))) { $0.stars = 1 }
        #expect(store.state.canSubmit)
    }

    @Test func 작성_화면이_나타나면_미동의_사용자에게만_이용_규칙을_보여준다() async {
        let store = TestStore(initialState: ReviewEditorFeature.State(game: game)) {
            ReviewEditorFeature()
        }

        #expect(!store.state.showsCommunityRules)
        await store.send(.viewDidAppear) { $0.showsCommunityRules = true }
    }

    @Test func 이미_동의했으면_이용_규칙을_다시_보여주지_않는다() async {
        let state = ReviewEditorFeature.State(game: game)
        state.$hasAcceptedCommunityRules.withLock { $0 = true }
        let store = TestStore(initialState: state) { ReviewEditorFeature() }

        await store.send(.viewDidAppear)
        #expect(!store.state.showsCommunityRules)
    }

    @Test func 동의하면_즉시_저장하고_시트를_닫아_등록할_수_있다() async {
        var state = ReviewEditorFeature.State(game: game)
        state.stars = 5
        state.text = "손맛이 좋은 게임이에요"
        let store = TestStore(initialState: state) { ReviewEditorFeature() } withDependencies: {
            $0.dismiss = DismissEffect { Issue.record("동의한 뒤에도 작성 화면이 열려 있어야 해요.") }
        }

        await store.send(.viewDidAppear) { $0.showsCommunityRules = true }
        await store.send(.acceptCommunityRulesTapped) {
            $0.$hasAcceptedCommunityRules.withLock { $0 = true }
            $0.showsCommunityRules = false
        }
        await store.send(.communityRulesSheetDismissed)
        #expect(ReviewEditorFeature.State(game: game).hasAcceptedCommunityRules)
        #expect(store.state.canSubmit)
    }

    @Test func 다음에_하기를_누르면_동의를_저장하지_않고_작성_화면을_닫는다() async {
        var dismissed = false
        let store = TestStore(initialState: ReviewEditorFeature.State(game: game)) {
            ReviewEditorFeature()
        } withDependencies: {
            $0.dismiss = DismissEffect { dismissed = true }
        }

        await store.send(.viewDidAppear) { $0.showsCommunityRules = true }
        await store.send(.deferCommunityRulesTapped) { $0.showsCommunityRules = false }
        #expect(!dismissed)
        await store.send(.communityRulesSheetDismissed)
        await store.receive(\.closeButtonTapped)
        #expect(dismissed)
        #expect(!ReviewEditorFeature.State(game: game).hasAcceptedCommunityRules)
    }

    @Test func 이용_규칙에_동의하지_않으면_등록할_수_없다() async {
        var state = ReviewEditorFeature.State(game: game)
        state.stars = 5
        state.text = "손맛이 좋은 게임이에요"
        let store = TestStore(initialState: state) { ReviewEditorFeature() }

        #expect(!store.state.canSubmit)
        await store.send(.submitButtonTapped)
    }

    @Test func 글자_수를_제한한다() async {
        let store = TestStore(initialState: ReviewEditorFeature.State(game: game)) {
            ReviewEditorFeature()
        }
        await store.send(.binding(.set(\.text, String(repeating: "가", count: 105)))) {
            $0.text = String(repeating: "가", count: 100)
        }
        await store.send(.binding(.set(\.authorName, String(repeating: "가", count: 32)))) {
            $0.authorName = String(repeating: "가", count: 30)
        }
    }

    @Test func 저장에_성공하면_치환된_평론을_완료_화면에_반영한다() async {
        let published = LockIsolated<Review?>(nil)
        let receipt = receipt
        var state = ReviewEditorFeature.State(game: game)
        state.stars = 4
        state.text = " 시발 손맛이 좋은 게임이에요 \n"
        state.authorName = "  ㅆㅂ 비버  "
        state.$hasAcceptedCommunityRules.withLock { $0 = true }
        state.monitorConsent = true
        let expected = Review(gameNo: game.no, score: 80, text: "*** 손맛이 좋은 게임이에요", tags: [], date: now,
                              authorName: "*** 비버", monitorConsent: true)
        let saved = SavedReview(review: expected, receipt: receipt)
        let recorder = AnalyticsRecorder()
        let store = TestStore(initialState: state) {
            ReviewEditorFeature()
        } withDependencies: {
            $0.analytics = recorder.client
            $0.date.now = now
            $0.continuousClock = TestClock()
            $0.reviewClient.publish = { review in
                published.setValue(review)
                return saved
            }
        }

        await store.send(.submitButtonTapped) { $0.isSubmitting = true }
        await store.receive(\.publishSucceeded, saved) {
            $0.isSubmitting = false
            $0.savedReview = saved
        }
        #expect(published.value?.text == "시발 손맛이 좋은 게임이에요")
        #expect(published.value?.authorName == "ㅆㅂ 비버")
        #expect(recorder.events == [.reviewSubmit(boothCode: game.displayBooth, mode: .new, metrics: .init(expected))])
        await store.send(.browseReviewsButtonTapped)
        await store.receive(\.delegate.browseReviews)
        await store.send(.continueButtonTapped)
        await store.receive(\.delegate.continueExploring)
    }

    @Test func 기존_평론을_읽고_수정한다() async {
        let old = Review(gameNo: game.no, score: 40, text: "다시 해보니 별로였어요", tags: [.sound], date: .distantPast)
        @Shared(.reviews) var reviews
        $reviews.withLock { $0 = [old] }

        var state = ReviewEditorFeature.State(game: game)
        #expect(state.stars == 2)
        #expect(state.text == old.text)
        #expect(state.authorName.isEmpty)
        #expect(!state.monitorConsent)

        state.stars = 4
        state.$hasAcceptedCommunityRules.withLock { $0 = true }
        let receipt = receipt
        let store = TestStore(initialState: state) {
            ReviewEditorFeature()
        } withDependencies: {
            $0.date.now = now
            $0.continuousClock = TestClock()
            $0.reviewClient.publish = { review in SavedReview(review: review, receipt: receipt) }
        }
        let updated = Review(gameNo: game.no, score: 80, text: old.text, tags: [.sound], date: now, monitorConsent: false)
        await store.send(.submitButtonTapped) { $0.isSubmitting = true }
        let saved = SavedReview(review: updated, receipt: receipt)
        await store.receive(\.publishSucceeded, saved) {
            $0.isSubmitting = false
            $0.savedReview = saved
        }
    }

    @Test func 저장된_영점_평론을_열면_영점이_표시된다() {
        let review = Review(gameNo: game.no, score: 0, text: "이전 평론입니다", tags: [], date: now)
        let state = ReviewEditorFeature.State(game: game, existingReview: review)
        state.$hasAcceptedCommunityRules.withLock { $0 = true }

        #expect(state.isEditing)
        #expect(state.stars == 0)
        #expect(!state.canSubmit)
    }

    @Test func 기존_문서_경로로_저장된_영수증을_읽는다() throws {
        let data = Data(#"{"projectID":"test","documentPath":"boothReviews/author_1"}"#.utf8)
        let decoded = try JSONDecoder().decode(ReviewSaveReceipt.self, from: data)
        #expect(decoded == receipt)
        #expect(decoded.documentPath == "boothReviews/author_1")
    }

    @Test func 별표_치환으로_길어진_평론도_다시_수정할_수_있다() {
        @Shared(.reviews) var reviews
        let text = "***" + String(repeating: "가", count: 99)
        let author = "***" + String(repeating: "나", count: 29)
        let review = Review(gameNo: game.no, score: 80, text: text, tags: [], date: now, authorName: author)
        $reviews.withLock { $0 = [review] }

        let state = ReviewEditorFeature.State(game: game)
        state.$hasAcceptedCommunityRules.withLock { $0 = true }
        #expect(state.textLimit == 102)
        #expect(state.authorNameLimit == 32)
        #expect(state.canSubmit)
    }

    @Test func 서버_응답이_늦으면_저장_미확인으로_표시한다() async {
        let clock = TestClock()
        var state = ReviewEditorFeature.State(game: game)
        state.stars = 5
        state.text = "굿"
        state.$hasAcceptedCommunityRules.withLock { $0 = true }
        let store = TestStore(initialState: state) {
            ReviewEditorFeature()
        } withDependencies: {
            $0.date.now = now
            $0.continuousClock = clock
            $0.reviewClient.publish = { _ in
                try await clock.sleep(for: .seconds(9))
                throw ReviewSaveError.permissionDenied
            }
        }

        await store.send(.submitButtonTapped) { $0.isSubmitting = true }
        await clock.advance(by: .seconds(8))
        await store.receive(\.submissionTakingLonger) { $0.isTakingLonger = true }
        #expect(store.state.savedReview == nil)
        await clock.advance(by: .seconds(1))
        await store.receive(\.publishFailed, .permissionDenied) {
            $0.isSubmitting = false
            $0.isTakingLonger = false
            $0.submissionError = .permissionDenied
        }
    }

    @Test func 서버_등록이_실패하면_입력을_보존하고_다시_등록할_수_있다() async {
        var state = ReviewEditorFeature.State(game: game)
        state.stars = 5
        state.text = "손맛이 좋은 게임이에요"
        state.$hasAcceptedCommunityRules.withLock { $0 = true }
        let recorder = AnalyticsRecorder()
        let store = TestStore(initialState: state) {
            ReviewEditorFeature()
        } withDependencies: {
            $0.analytics = recorder.client
            $0.date.now = now
            $0.continuousClock = TestClock()
            $0.reviewClient.publish = { _ in throw URLError(.notConnectedToInternet) }
        }

        await store.send(.submitButtonTapped) { $0.isSubmitting = true }
        await store.receive(\.publishFailed, .unavailable) {
            $0.isSubmitting = false
            $0.submissionError = .unavailable
        }
        #expect(store.state.text == state.text)
        #expect(store.state.canSubmit)
        #expect(store.state.hasAcceptedCommunityRules)
        #expect(store.state.savedReview == nil)
        #expect(recorder.events == [.reviewSubmitFail(boothCode: game.displayBooth, reason: .unavailable)])
        #expect(store.state.reviews[id: game.no] == nil)
    }
}
