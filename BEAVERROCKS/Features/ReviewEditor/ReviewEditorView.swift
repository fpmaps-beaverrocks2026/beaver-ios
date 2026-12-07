import BeaverDesignSystem
import ComposableArchitecture
import SwiftUI

/// 평론 남기기. 위에서부터 게임 줄, 「내 점수」와 미리보기 카드, 0~100 슬라이더, 한 줄 평, 좋았던 점 태그,
/// 「평론 등록하기」 순으로 둔다. 미리보기 카드는 다른 관람객에게 보일 모습이다.
struct ReviewEditorView: View {
    @Bindable var store: StoreOf<ReviewEditorFeature>
    /// 한 줄 평 입력 중인지. 바깥을 누르면 키보드를 내린다.
    @FocusState private var isTextFocused: Bool

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    GameRowView(game: store.game) { EmptyView() }
                        .padding(.top, 8)

                    HStack(alignment: .firstTextBaseline) {
                        Text("내 점수")
                            .beaverTypography(.body1.weight(.bold))
                            .foregroundStyle(BeaverUI.ColorToken.neutralPrimary)
                        Spacer()
                        Text("다른 관람객에게 이렇게 보여요")
                            .beaverTypography(.caption1)
                            .foregroundStyle(BeaverUI.ColorPrimitive.Grayscale._400)
                    }
                    .padding(.top, 28)

                    ReviewPreviewCardView(
                        score: Int(store.score.rounded()),
                        grade: store.grade,
                        text: store.text,
                        tags: store.orderedTags
                    )
                    .padding(.top, 12)

                    Slider(value: $store.score, in: 0...100, step: 1) {
                        Text("점수")
                    } minimumValueLabel: {
                        Text("0")
                    } maximumValueLabel: {
                        Text("100")
                    }
                    .beaverTypography(.caption1)
                    .foregroundStyle(BeaverUI.ColorPrimitive.Grayscale._400)
                    .tint(BeaverUI.ColorToken.primaryLight)
                    .accessibilityValue("\(Int(store.score.rounded()))점, \(store.grade.title)")
                    .padding(.top, 20)

                    textEditor
                        .padding(.top, 28)

                    tagPicker
                        .padding(.top, 28)

                    Button(store.isEditing ? "평론 고치기" : "평론 등록하기") { store.send(.submitButtonTapped) }
                        .primaryButton()
                        .disabled(!store.canSubmit)
                        .opacity(store.canSubmit ? 1 : 0.4)
                        .padding(.top, 32)

                    if store.isSubmitting {
                        ProgressView("평론 등록 중")
                            .frame(maxWidth: .infinity)
                            .padding(.top, 12)
                    } else if store.submissionFailed {
                        Text("평론을 등록하지 못했어요. 잠시 후 다시 시도해 주세요.")
                            .beaverTypography(.caption1)
                            .foregroundStyle(BeaverUI.ColorToken.neutralPrimary)
                            .padding(.top, 12)
                    }
                }
                .disabled(store.isSubmitting)
                .padding(.horizontal, BeaverUI.Spacing._24)
                .padding(.bottom, 32)
            }
            .scrollDismissesKeyboard(.interactively)
            .background(BeaverUI.ColorToken.neutralDark)
            .navigationTitle("평론 남기기")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button(role: .close) { store.send(.closeButtonTapped) }
                        .disabled(store.isSubmitting)
                }
            }
            .tint(BeaverUI.ColorToken.neutralPrimary)
        }
        .interactiveDismissDisabled(store.isSubmitting)
        .presentationBackground(BeaverUI.ColorToken.neutralDark)
    }

    /// 한 줄 평 입력 (높이 80, 최대 200자).
    private var textEditor: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("한 줄 평")
                    .beaverTypography(.body1.weight(.bold))
                    .foregroundStyle(BeaverUI.ColorToken.neutralPrimary)
                Spacer()
                Text("\(store.text.count)/\(ReviewEditorFeature.maximumTextLength)")
                    .beaverTypography(.caption1)
                    .monospacedDigit()
                    .foregroundStyle(BeaverUI.ColorPrimitive.Grayscale._400)
            }
            TextField(
                "이 게임은 어땠나요? \(ReviewEditorFeature.minimumTextLength)자 이상 남겨 주세요",
                text: $store.text,
                axis: .vertical
            )
            .lineLimit(3...4)
            .focused($isTextFocused)
            .beaverTypography(.body2.weight(.regular))
            .foregroundStyle(BeaverUI.ColorToken.neutralPrimary)
            .padding(14)
            .frame(minHeight: 80, alignment: .topLeading)
            .background(BeaverUI.ColorPrimitive.Grayscale._700, in: .rect(cornerRadius: Theme.panelRadius))
        }
    }

    /// 좋았던 점 칩 (여러 개 선택).
    private var tagPicker: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("좋았던 점")
                .beaverTypography(.body1.weight(.bold))
                .foregroundStyle(BeaverUI.ColorToken.neutralPrimary)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 3), spacing: 8) {
                ForEach(ReviewTag.allCases) { tag in
                    let isOn = store.tags.contains(tag)
                    Button(tag.title) { store.send(.tagToggled(tag)) }
                        .beaverTypography(.caption1.weight(.semibold))
                        .frame(maxWidth: .infinity, minHeight: Theme.touchMinimum)
                        .foregroundStyle(isOn ? BeaverUI.ColorToken.Button.primaryText : BeaverUI.ColorToken.neutralPrimary)
                        .background(
                            isOn ? BeaverUI.ColorToken.primaryLight : BeaverUI.ColorPrimitive.Grayscale._700,
                            in: .capsule
                        )
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(isOn ? .isSelected : [])
                }
            }
        }
    }
}

#Preview {
    ReviewEditorView(store: Store(initialState: ReviewEditorFeature.State(game: Catalog.bundled.games[0])) {
        ReviewEditorFeature()
    })
    .preferredColorScheme(.dark)
}
