import BeaverDesignSystem
import ComposableArchitecture
import SwiftUI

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
        .interactiveDismissDisabled(store.isSubmitting && !store.isTakingLonger)
    }

    private var editor: some View {
        VStack(spacing: 0) {
            BoothScreenHeader(title: "평론 남기기", canGoBack: !store.isSubmitting || store.isTakingLonger) {
                store.send(.closeButtonTapped)
            }

            ScrollView {
                VStack(alignment: .leading, spacing: 29) {
                    boothSummary
                    VStack(alignment: .leading, spacing: 14) {
                        form
                        communityRulesConsent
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

    private var communityRulesConsent: some View {
        HStack(alignment: .top, spacing: BeaverUI.Spacing._12) {
            Toggle(isOn: $store.communityRulesConsent) {
                Text("커뮤니티 이용 규칙에 동의해요 (필수)")
                    .beaverTypography(.caption2)
                    .multilineTextAlignment(.leading)
            }
            .toggleStyle(MonitorConsentToggleStyle())

            if let url = ReviewCommunityRules.url {
                Link(destination: url) {
                    Text("이용 규칙 보기")
                        .underline()
                        .beaverTypography(.caption2)
                        .fixedSize(horizontal: true, vertical: false)
                        .frame(minHeight: Theme.touchMinimum, alignment: .top)
                        .contentShape(.rect)
                }
                .foregroundStyle(BeaverUI.ColorToken.primaryLight)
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
                    Text("평론 남기기")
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
