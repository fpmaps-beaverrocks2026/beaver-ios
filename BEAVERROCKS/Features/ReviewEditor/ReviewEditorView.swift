import BeaverDesignSystem
import ComposableArchitecture
import SwiftUI
import UIKit

struct ReviewEditorView: View {
    @Bindable var store: StoreOf<ReviewEditorFeature>
    @FocusState private var commentFocused: Bool

    var body: some View {
        Group {
            if let saved = store.savedReview {
                ReviewCompletionView(
                    game: store.game,
                    review: saved.review,
                    receipt: saved.receipt,
                    onBack: { store.send(.closeButtonTapped) },
                    onContinue: { store.send(.continueButtonTapped) },
                    onBrowse: { store.send(.browseReviewsButtonTapped) }
                )
                .transition(.swapFade)
            } else {
                editor
                    .transition(.swapFade)
            }
        }
        .foregroundStyle(BoothScreenColors.primaryText)
        .background(BeaverUI.ColorToken.Surface.background.ignoresSafeArea())
        .motion(Motion.swap, value: store.savedReview != nil)
        .analyticsScreen(.reviewEditor)
        .interactiveDismissDisabled(store.isSubmitting && !store.isTakingLonger)
        .background {
            ReviewEditorAppearance { store.send(.viewDidAppear) }
                .accessibilityHidden(true)
        }
        .sheet(isPresented: $store.showsCommunityRules, onDismiss: {
            store.send(.communityRulesSheetDismissed)
        }) {
            ReviewCommunityRulesSheet(
                onAccept: { store.send(.acceptCommunityRulesTapped) },
                onDefer: { store.send(.deferCommunityRulesTapped) }
            )
        }
    }

    private var editor: some View {
        VStack(spacing: 0) {
            BoothScreenHeader(title: store.isEditing ? "평론 수정하기" : "평론 남기기",
                             canGoBack: !store.isSubmitting || store.isTakingLonger) {
                store.send(.closeButtonTapped)
            }

            ScrollView {
                VStack(alignment: .leading, spacing: 29) {
                    boothSummary
                    VStack(alignment: .leading, spacing: 14) {
                        form
                        Toggle(isOn: $store.monitorConsent) {
                            Text("행사 부스 모니터에 닉네임과 평론이 공개되는 데 동의해요.")
                                .beaverTypography(.caption2)
                                .multilineTextAlignment(.leading)
                        }
                        .toggleStyle(MonitorConsentToggleStyle())
                    }
                    .disabled(store.isSubmitting)
                }
                .padding(.horizontal, BeaverUI.Spacing._16)
                .padding(.top, 22)
                .padding(.bottom, BeaverUI.Spacing._20)
            }
            .scrollBounceBehavior(.basedOnSize)
            .scrollDismissesKeyboard(.interactively)
            .safeAreaInset(edge: .bottom, spacing: 0) {
                footer
            }
        }
    }

    private var boothSummary: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(store.game.titleKo)
                .beaverTypography(.title2)
            Text(store.game.boothDetailSubtitle)
                .beaverTypography(.caption1)
                .foregroundStyle(BoothScreenColors.secondaryText)
            Text(store.game.coreKo.isEmpty ? store.game.descKo : store.game.coreKo)
                .beaverTypography(.caption2)
                .foregroundStyle(BoothScreenColors.secondaryText)
                .lineLimit(1)
        }
        .accessibilityElement(children: .combine)
    }

    private var form: some View {
        VStack(alignment: .leading, spacing: 30) {
            VStack(alignment: .leading, spacing: BeaverUI.Spacing._12) {
                Text("이 부스 방문 경험은 어땠나요?")
                    .beaverTypography(.body1)
                ratingPicker
            }
            VStack(alignment: .leading, spacing: BeaverUI.Spacing._12) {
                Text("한줄 평을 작성해주세요.")
                    .beaverTypography(.body1)
                commentField
                TextField("평론가 이름 (선택)", text: $store.authorName,
                          prompt: fieldPrompt("평론가 이름 (선택)"))
                    .beaverTypography(.body2)
                    .textInputAutocapitalization(.never)
                    .submitLabel(.done)
                    .padding(.horizontal, BeaverUI.Spacing._16)
                    .frame(minHeight: 48)
                    .background(fieldBackground)
            }
        }
        .padding(BeaverUI.Spacing._24)
        .background(BeaverUI.ColorToken.Surface.card, in: .rect(cornerRadius: BeaverUI.Radius.bookSearch))
    }

    private var ratingPicker: some View {
        HStack(spacing: BeaverUI.Spacing._4) {
            HStack(spacing: 0) {
                ForEach(1...StarRatingView.maximum, id: \.self) { star in
                    Button {
                        store.stars = star
                    } label: {
                        RatingStarGlyph(isFilled: star <= store.stars)
                            .frame(maxWidth: 244 / 5)
                            .offset(y: -2)
                            .frame(height: 52)
                            .contentShape(.rect)
                    }
                    .buttonStyle(PressScaleButtonStyle())
                    .accessibilityLabel("별점 \(star)점")
                    .accessibilityAddTraits(star == store.stars ? .isSelected : [])
                }
            }
            Text("\(store.stars)/\(StarRatingView.maximum)")
                .beaverTypography(.caption2.weight(.bold))
                .monospacedDigit()
                .contentTransition(.numericText(value: Double(store.stars)))
                .fixedSize()
                .accessibilityHidden(true)
        }
        // 별을 고르면 색과 숫자가 튀지 않고 바뀌고, 고를 때마다 가볍게 딸깍인다.
        .motion(Motion.settle, value: store.stars)
        .sensoryFeedback(.selection, trigger: store.stars)
    }

    private var commentField: some View {
        VStack(alignment: .trailing, spacing: BeaverUI.Spacing._4) {
            TextField("내용을 입력하세요.", text: $store.text,
                      prompt: fieldPrompt("내용을 입력하세요."), axis: .vertical)
                .beaverTypography(.body2)
                .lineLimit(3, reservesSpace: true)
                .focused($commentFocused)
                .accessibilityLabel("한줄 평")
                .frame(maxWidth: .infinity, alignment: .leading)
                .overlay {
                    if store.text.isEmpty && !commentFocused && !store.isSubmitting {
                        // 키보드가 열리기 전에 텍스트 선택 제스처가 시작되지 않게 한다.
                        Color.clear
                            .contentShape(.rect)
                            .onTapGesture { commentFocused = true }
                            .accessibilityHidden(true)
                    }
                }
            Spacer(minLength: 0)
            Text("\(store.text.count)/\(store.textLimit)")
                .beaverTypography(.caption2)
                .monospacedDigit()
                .foregroundStyle(BoothScreenColors.secondaryText)
        }
        .padding(.horizontal, BeaverUI.Spacing._16)
        .padding(.vertical, BeaverUI.Spacing._12)
        .frame(minHeight: 115)
        .fixedSize(horizontal: false, vertical: true)
        .background(fieldBackground)
    }

    private func fieldPrompt(_ title: String) -> Text {
        Text(title).foregroundStyle(BeaverUI.ColorToken.Field.caption)
    }

    private var fieldBackground: some View {
        let shape = RoundedRectangle(cornerRadius: 12)
        return shape.fill(BeaverUI.ColorToken.Surface.background)
            .overlay { shape.strokeBorder(BeaverUI.ColorToken.Surface.outline, lineWidth: 0.5) }
    }

    private var footer: some View {
        VStack(spacing: 8) {
            if store.isTakingLonger {
                Text("Firebase 응답을 기다리고 있어요. 아직 저장 여부를 확인하지 못했어요.")
                    .font(.caption)
                    .foregroundStyle(.white)
            } else if let error = store.submissionError {
                Text(error.message)
                    .font(.caption)
                    .foregroundStyle(.white)
            } else if store.text.count > store.textLimit {
                Text("한 줄 평을 \(store.textLimit)자 이내로 줄여 주세요.")
                    .font(.caption)
                    .foregroundStyle(BeaverUI.ColorToken.Text.secondary)
            }
            Button {
                commentFocused = false
                store.send(.submitButtonTapped)
            } label: {
                if store.isSubmitting {
                    HStack(spacing: 8) {
                        ProgressView().tint(.white)
                        Text("Firebase에 저장 중…")
                    }
                } else {
                    Text(store.isEditing ? "수정 내용 저장하기" : "평론 남기기")
                }
            }
            .buttonStyle(CapsuleActionButtonStyle(kind: store.canSubmit ? .primary : .secondary))
            .disabled(!store.canSubmit)
        }
        .padding(.horizontal, BeaverUI.Spacing._16)
        .padding(.vertical, BeaverUI.Spacing._12)
        .background(BeaverUI.ColorToken.Surface.background)
    }
}

private struct ReviewCommunityRulesSheet: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    let onAccept: () -> Void
    let onDefer: () -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: BeaverUI.Spacing._12) {
                VStack(alignment: .leading, spacing: BeaverUI.Spacing._4) {
                    Text("커뮤니티 이용 규칙")
                        .beaverTypography(.title2)
                        .accessibilityAddTraits(.isHeader)
                    Text("평론을 남기기 전에 한 번만 확인해 주세요.")
                        .beaverTypography(.body2)
                        .foregroundStyle(BoothScreenColors.secondaryText)
                }

                VStack(alignment: .leading, spacing: BeaverUI.Spacing._8) {
                    Text("욕설·비하·혐오, 성적·폭력적 내용, 협박·괴롭힘은 금지해요.")
                    Text("전화번호나 이메일이 감지되면 평론을 등록할 수 없어요.")
                    Text("광고·스팸·사칭, 게임이나 부스와 무관한 내용은 금지해요.")
                    Text("신고를 확인해 위반 평론은 삭제하거나 숨겨요. 반복 위반 시 등록이 제한될 수 있어요.")
                }
                .beaverTypography(.caption1)

                if let url = ReviewCommunityRules.url {
                    Link(destination: url) {
                        Text("전체 이용 규칙 보기")
                            .underline()
                            .beaverTypography(.caption1)
                            .frame(minHeight: Theme.touchMinimum)
                            .contentShape(.rect)
                    }
                    .foregroundStyle(BeaverUI.ColorToken.primaryLight)
                    .analyticsLink(.communityRules)
                }

                VStack(spacing: BeaverUI.Spacing._8) {
                    Button("동의하고 작성하기", action: onAccept)
                        .buttonStyle(.capsulePrimary)
                    Button("다음에 할게요", action: onDefer)
                        .buttonStyle(.capsuleSecondary)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(BeaverUI.Spacing._24)
        }
        .scrollBounceBehavior(.basedOnSize)
        .foregroundStyle(BoothScreenColors.primaryText)
        .presentationBackground(BeaverUI.ColorToken.Surface.background)
        .presentationDetents(dynamicTypeSize.isAccessibilitySize ? [.large] : [.fraction(0.65), .large])
        .interactiveDismissDisabled()
    }
}

// 전체 화면 커버의 열림 전환이 끝난 뒤에 시트를 표시해요.
private struct ReviewEditorAppearance: UIViewControllerRepresentable {
    let onAppear: () -> Void

    func makeUIViewController(context: Context) -> Controller {
        let controller = Controller()
        controller.onAppear = onAppear
        return controller
    }

    func updateUIViewController(_ uiViewController: Controller, context: Context) {}

    final class Controller: UIViewController {
        var onAppear: (() -> Void)?

        override func viewDidAppear(_ animated: Bool) {
            super.viewDidAppear(animated)
            let action = onAppear
            onAppear = nil
            action?()
        }
    }
}

private extension ReviewSaveError {
    var message: String {
        switch self {
        case .configuration: "Firebase 설정 파일(GoogleService-Info.plist)을 불러오지 못했어요."
        case .permissionDenied: "이 평론을 저장할 권한을 확인하지 못했어요. 평론 운영팀에 문의해 주세요."
        case .contentRejected: "평론이나 닉네임에 전화번호 또는 이메일 주소가 포함돼 있어요. 연락처를 지운 뒤 다시 시도해 주세요."
        case .unavailable: "Firebase 서버에 연결하지 못했어요. 연결 상태와 프로젝트 설정을 확인해 주세요."
        case .alreadySaving: "이전에 요청한 평론의 저장 결과를 기다리고 있어요."
        case .unknown: "Firebase에 평론을 저장하지 못했어요. 잠시 후 다시 시도해 주세요."
        }
    }
}

private struct MonitorConsentToggleStyle: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        Button {
            configuration.isOn.toggle()
        } label: {
            HStack(spacing: BeaverUI.Spacing._4) {
                Image(systemName: configuration.isOn ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 14))
                    .foregroundStyle(configuration.isOn ? BeaverUI.ColorToken.primaryLight : BoothScreenColors.primaryText)
                    // 체크 표시는 기본 심볼 바꾸기 효과로 바뀐다.
                    .contentTransition(.symbolEffect(.replace))
                    .accessibilityHidden(true)
                configuration.label
                Spacer(minLength: 0)
            }
            .frame(minHeight: Theme.touchMinimum, alignment: .topLeading)
            .contentShape(.rect)
            .motion(Motion.settle, value: configuration.isOn)
        }
        // 글자가 든 줄이라 크기는 그대로 두고 어두워지기만 한다.
        .buttonStyle(PressScaleButtonStyle(pressedScale: 1))
        .accessibilityAddTraits(configuration.isOn ? .isSelected : [])
    }
}
