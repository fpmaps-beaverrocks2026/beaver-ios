import ComposableArchitecture
import Foundation

/// 평론 남기기 (디자인 A안: 미리보기 카드 + 0~100 슬라이더 + 한 줄 평 + 태그).
@Reducer
struct ReviewEditorFeature {
    /// 한 줄 평이 이 글자 수 이상이어야 등록할 수 있다.
    static let minimumTextLength = 10
    /// 한 줄 평 최대 글자 수.
    static let maximumTextLength = 200

    @ObservableState
    struct State: Equatable {
        /// 평론할 게임.
        let game: CatalogGame
        /// 점수 (0~100). 슬라이더와 묶는다.
        var score = 86.0
        /// 한 줄 평.
        var text = ""
        /// 고른 좋았던 점.
        var tags: Set<ReviewTag> = [.fun, .controls]
        var isSubmitting = false
        var submissionFailed = false
        /// 내가 남긴 평론. 같은 부스에 다시 쓰면 덮어쓴다.
        @Shared(.reviews) var reviews

        /// 이 부스에 남긴 평론이 있으면 그 값으로 시작한다.
        init(game: CatalogGame) {
            self.game = game
            if let existing = reviews[id: game.no] {
                score = Double(existing.score)
                text = existing.text
                tags = Set(existing.tags)
            }
        }

        /// 이미 평론을 남긴 부스인지 (버튼 문구가 「평론 고치기」로 바뀐다).
        var isEditing: Bool { reviews[id: game.no] != nil }

        /// 지금 점수의 등급.
        var grade: ReviewGrade { ReviewGrade(score: Int(score.rounded())) }

        /// 고른 태그를 화면 순서대로.
        var orderedTags: [ReviewTag] { ReviewTag.allCases.filter(tags.contains) }

        /// 앞뒤 공백을 뺀 글이 10자 이상일 때만 등록할 수 있다.
        var canSubmit: Bool {
            !isSubmitting && text.trimmingCharacters(in: .whitespacesAndNewlines).count >= ReviewEditorFeature.minimumTextLength
        }
    }

    enum Action: BindableAction {
        case binding(BindingAction<State>)
        case closeButtonTapped
        case tagToggled(ReviewTag)
        case submitButtonTapped
        case publishSucceeded(Review)
        case publishFailed
        case delegate(Delegate)

        /// 부모가 처리할 일.
        @CasePathable
        enum Delegate: Equatable {
            /// 평론을 등록했다 (부모가 토스트를 띄운다).
            case submitted(Review)
        }
    }

    @Dependency(\.dismiss) var dismiss
    @Dependency(\.date.now) var now
    @Dependency(\.reviewClient) var reviewClient

    var body: some Reducer<State, Action> {
        BindingReducer()
            .onChange(of: \.text) { _, text in
                Reduce { state, _ in
                    // 200자를 넘게 입력하면 잘라낸다.
                    if text.count > ReviewEditorFeature.maximumTextLength {
                        state.text = String(text.prefix(ReviewEditorFeature.maximumTextLength))
                    }
                    return .none
                }
            }
        Reduce { state, action in
            switch action {
            case .binding:
                return .none

            case .closeButtonTapped:
                guard !state.isSubmitting else { return .none }
                return .run { _ in await dismiss() }

            case let .tagToggled(tag):
                if state.tags.contains(tag) {
                    state.tags.remove(tag)
                } else {
                    state.tags.insert(tag)
                }
                return .none

            case .submitButtonTapped:
                guard state.canSubmit else { return .none }
                let review = Review(
                    gameNo: state.game.no,
                    score: Int(state.score.rounded()),
                    text: state.text.trimmingCharacters(in: .whitespacesAndNewlines),
                    tags: state.orderedTags,
                    date: now
                )
                state.isSubmitting = true
                state.submissionFailed = false
                return .run { send in
                    do {
                        try await reviewClient.publish(review)
                        await send(.publishSucceeded(review))
                    } catch {
                        await send(.publishFailed)
                    }
                }

            case let .publishSucceeded(review):
                state.isSubmitting = false
                state.$reviews.withLock { $0[id: review.id] = review }
                return .run { send in
                    await send(.delegate(.submitted(review)))
                    await dismiss()
                }

            case .publishFailed:
                state.isSubmitting = false
                state.submissionFailed = true
                return .none

            case .delegate:
                return .none
            }
        }
    }
}
