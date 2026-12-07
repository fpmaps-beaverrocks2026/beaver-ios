import ComposableArchitecture
import Foundation
import Testing
@testable import BEAVERROCKS

/// `ReviewEditorFeature`: 등급 경계값, 등록 조건(10자), 글자 수 제한(200자), 저장과 덮어쓰기.
@MainActor
@Suite("평론 작성")
struct ReviewEditorFeatureTests {
    let game = Catalog.bundled.games[0]
    let now = Date(timeIntervalSinceReferenceDate: 5_000)

    @Test(arguments: [
        (49, ReviewGrade.panned), (50, .average), (74, .average),
        (75, .acclaimed), (89, .acclaimed), (90, .masterpiece), (0, .panned), (100, .masterpiece),
    ])
    func 점수_경계에서_등급이_바뀐다(score: Int, grade: ReviewGrade) {
        #expect(ReviewGrade(score: score) == grade)
    }

    @Test func 처음_값은_86점과_재미_조작감이다() {
        let state = ReviewEditorFeature.State(game: game)
        #expect(state.score == 86)
        #expect(state.grade == .acclaimed)
        #expect(state.orderedTags == [.fun, .controls])
        #expect(!state.isEditing)
    }

    @Test func 앞뒤_공백을_뺀_글이_10자_이상일_때만_등록할_수_있다() {
        var state = ReviewEditorFeature.State(game: game)
        state.text = "  아홉글자짜리평론 \n"
        #expect(!state.canSubmit)
        state.text = "열글자짜리평론입니다"
        #expect(state.canSubmit)
    }

    @Test func 등록할_수_없으면_버튼을_눌러도_아무_일도_없다() async {
        let store = TestStore(initialState: ReviewEditorFeature.State(game: game)) {
            ReviewEditorFeature()
        }
        await store.send(.submitButtonTapped)
    }

    @Test func 한_줄_평이_200자를_넘으면_잘라낸다() async {
        let store = TestStore(initialState: ReviewEditorFeature.State(game: game)) {
            ReviewEditorFeature()
        }
        let long = String(repeating: "가", count: 205)
        await store.send(.binding(.set(\.text, long))) {
            $0.text = String(repeating: "가", count: 200)
        }
    }

    @Test func 태그를_눌러_켜고_끈다() async {
        let store = TestStore(initialState: ReviewEditorFeature.State(game: game)) {
            ReviewEditorFeature()
        }
        await store.send(.tagToggled(.fun)) { $0.tags = [.controls] }
        await store.send(.tagToggled(.story)) { $0.tags = [.controls, .story] }
        #expect(store.state.orderedTags == [.controls, .story])
    }

    @Test func 등록하면_다듬은_글로_저장하고_알린_뒤_닫는다() async {
        let dismissed = LockIsolated(false)
        var state = ReviewEditorFeature.State(game: game)
        state.score = 91.6
        state.text = " 손맛이 좋은 게임이에요 \n"
        state.tags = [.controls, .fun]
        let store = TestStore(initialState: state) {
            ReviewEditorFeature()
        } withDependencies: {
            $0.date.now = now
            $0.dismiss = DismissEffect { dismissed.setValue(true) }
            $0.reviewClient.publish = { _ in }
        }
        let expected = Review(gameNo: game.no, score: 92, text: "손맛이 좋은 게임이에요", tags: [.fun, .controls], date: now)
        await store.send(.submitButtonTapped) {
            $0.isSubmitting = true
        }
        await store.receive(\.publishSucceeded, expected) {
            $0.isSubmitting = false
            $0.$reviews.withLock { $0 = [expected] }
        }
        await store.receive(\.delegate.submitted, expected)
        #expect(dismissed.value)
    }

    @Test func 남긴_평론이_있으면_그_값으로_시작하고_등록하면_덮어쓴다() async {
        let old = Review(gameNo: game.no, score: 40, text: "다시 해보니 별로였어요", tags: [.sound], date: .distantPast)
        @Shared(.reviews) var reviews
        $reviews.withLock { $0 = [old] }

        var state = ReviewEditorFeature.State(game: game)
        #expect(state.isEditing)
        #expect(state.score == 40)
        #expect(state.grade == .panned)
        #expect(state.text == old.text)
        #expect(state.tags == [.sound])

        state.score = 80
        let store = TestStore(initialState: state) {
            ReviewEditorFeature()
        } withDependencies: {
            $0.date.now = now
            $0.dismiss = DismissEffect {}
            $0.reviewClient.publish = { _ in }
        }
        let updated = Review(gameNo: game.no, score: 80, text: old.text, tags: [.sound], date: now)
        await store.send(.submitButtonTapped) {
            $0.isSubmitting = true
        }
        await store.receive(\.publishSucceeded, updated) {
            $0.isSubmitting = false
            $0.$reviews.withLock { $0 = [updated] }
        }
        await store.receive(\.delegate.submitted, updated)
        #expect(reviews.count == 1)
    }

    @Test func 서버_등록이_실패하면_입력을_보존하고_다시_등록할_수_있다() async {
        var state = ReviewEditorFeature.State(game: game)
        state.text = "손맛이 좋은 게임이에요"
        let store = TestStore(initialState: state) {
            ReviewEditorFeature()
        } withDependencies: {
            $0.date.now = now
            $0.reviewClient.publish = { _ in throw URLError(.notConnectedToInternet) }
        }

        await store.send(.submitButtonTapped) { $0.isSubmitting = true }
        await store.receive(\.publishFailed) {
            $0.isSubmitting = false
            $0.submissionFailed = true
        }
        #expect(store.state.text == state.text)
        #expect(store.state.canSubmit)
        #expect(store.state.reviews[id: game.no] == nil)
    }
}
