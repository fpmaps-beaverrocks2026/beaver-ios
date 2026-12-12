import ComposableArchitecture
import Foundation
import Testing
@testable import BEAVERROCKS

@MainActor
@Suite("평론 작성")
struct ReviewEditorFeatureTests {
    let game = Catalog.bundled.games[0]
    let now = Date(timeIntervalSinceReferenceDate: 5_000)
    let receipt = ReviewSaveReceipt(projectID: "test", documentPath: "boothReviews/author_1")

    @Test(arguments: [(0, 0), (20, 1), (49, 2), (50, 3), (89, 4), (90, 5), (100, 5)])
    func 이전_점수를_별점으로_표시한다(score: Int, stars: Int) {
        let review = Review(gameNo: game.no, score: score, text: "이전 평론입니다", tags: [], date: now)
        #expect(review.stars == stars)
        #expect(review.displayAuthor == "익명")
    }

    @Test func 처음에는_별_다섯_개와_공개_동의_해제_상태로_시작한다() {
        let state = ReviewEditorFeature.State(game: game)
        #expect(state.stars == 5)
        #expect(!state.monitorConsent)
        #expect(!state.canSubmit)
    }

    @Test func 공백만_있으면_등록할_수_없고_한_글자라도_있으면_등록할_수_있다() {
        var state = ReviewEditorFeature.State(game: game)
        state.text = "  \n\t"
        #expect(!state.canSubmit)
        state.text = "  굿 \n"
        #expect(state.canSubmit)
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

    @Test func 저장에_성공하면_치환된_평론을_완료_화면과_내_평론에_반영한다() async {
        let published = LockIsolated<Review?>(nil)
        let receipt = receipt
        var state = ReviewEditorFeature.State(game: game)
        state.stars = 4
        state.text = " 시발 손맛이 좋은 게임이에요 \n"
        state.authorName = "  ㅆㅂ 비버  "
        state.monitorConsent = true
        let expected = Review(gameNo: game.no, score: 80, text: "*** 손맛이 좋은 게임이에요", tags: [], date: now,
                              authorName: "*** 비버", monitorConsent: true)
        let saved = SavedReview(review: expected, receipt: receipt)
        let store = TestStore(initialState: state) {
            ReviewEditorFeature()
        } withDependencies: {
            $0.date.now = now
            $0.continuousClock = TestClock()
            $0.reviewClient.publish = { review in
                published.setValue(review)
                return saved
            }
        }

        await store.send(.submitButtonTapped) { $0.isSubmitting = true }
        var localReview = expected
        localReview.saveReceipt = receipt
        await store.receive(\.publishSucceeded, saved) {
            $0.isSubmitting = false
            $0.$reviews.withLock { $0 = [localReview] }
            $0.savedReview = saved
            $0.$reviewFeedRevision.withLock { $0 += 1 }
        }
        #expect(published.value?.text == "시발 손맛이 좋은 게임이에요")
        #expect(published.value?.authorName == "ㅆㅂ 비버")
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
        var localReview = updated
        localReview.saveReceipt = receipt
        await store.receive(\.publishSucceeded, saved) {
            $0.isSubmitting = false
            $0.$reviews.withLock { $0 = [localReview] }
            $0.savedReview = saved
            $0.$reviewFeedRevision.withLock { $0 += 1 }
        }
        #expect(reviews.count == 1)
    }

    @Test func 별표_치환으로_길어진_평론도_다시_수정할_수_있다() {
        @Shared(.reviews) var reviews
        let text = "***" + String(repeating: "가", count: 99)
        let author = "***" + String(repeating: "나", count: 29)
        let review = Review(gameNo: game.no, score: 80, text: text, tags: [], date: now, authorName: author)
        $reviews.withLock { $0 = [review] }

        let state = ReviewEditorFeature.State(game: game)
        #expect(state.textLimit == 102)
        #expect(state.authorNameLimit == 32)
        #expect(state.canSubmit)
    }

    @Test func 서버_응답이_늦으면_저장_미확인으로_표시한다() async {
        let clock = TestClock()
        var state = ReviewEditorFeature.State(game: game)
        state.text = "굿"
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
        state.text = "손맛이 좋은 게임이에요"
        let store = TestStore(initialState: state) {
            ReviewEditorFeature()
        } withDependencies: {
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
        #expect(store.state.savedReview == nil)
        #expect(store.state.reviews[id: game.no] == nil)
    }
}
