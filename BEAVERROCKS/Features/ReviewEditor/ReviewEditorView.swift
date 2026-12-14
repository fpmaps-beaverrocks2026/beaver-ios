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
        .foregroundStyle(BeaverUI.ColorToken.Text.primary)
        .background(BeaverUI.ColorToken.Surface.background.ignoresSafeArea())
        .motion(Motion.swap, value: store.savedReview != nil)
        .interactiveDismissDisabled(store.isSubmitting && !store.isTakingLonger)
    }

    private var editor: some View {
        VStack(spacing: 0) {
            Text("평론 남기기")
                .font(.headline)
                .accessibilityAddTraits(.isHeader)
                .frame(maxWidth: .infinity, minHeight: 48)
                .overlay(alignment: .leading) {
                    ReviewEditorBackButton { store.send(.closeButtonTapped) }
                        .disabled(store.isSubmitting && !store.isTakingLonger)
                }
                .padding(.horizontal, 16)

            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    boothSummary
                        .padding(.bottom, 12)
                    form
                    Toggle(isOn: $store.monitorConsent) {
                        Text("행사 당일 비버롹스 앱 부스의 대형 모니터에 내 닉네임과 평론을 실시간으로 공개하는 데 동의해요.")
                            .font(.caption)
                            .multilineTextAlignment(.leading)
                    }
                    .toggleStyle(MonitorConsentToggleStyle())
                }
                .disabled(store.isSubmitting)
                .padding(.horizontal, 16)
                .padding(.vertical, 20)
            }
            .scrollDismissesKeyboard(.interactively)
            .safeAreaInset(edge: .bottom, spacing: 0) {
                footer
            }
        }
    }

    private var boothSummary: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(store.game.titleKo)
                .font(.headline)
            Text(store.game.bannerSubtitle)
                .font(.subheadline)
                .foregroundStyle(BeaverUI.ColorToken.Text.secondary)
            Text(store.game.coreKo)
                .font(.caption)
                .foregroundStyle(BeaverUI.ColorToken.Text.secondary)
                .lineLimit(1)
        }
        .accessibilityElement(children: .combine)
    }

    private var form: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("이 부스 방문 경험은 어땠나요?")
                .font(.body.weight(.medium))
            ratingPicker
                .padding(.bottom, 14)
            Text("한줄 평을 작성해주세요.")
                .font(.body.weight(.medium))
            commentField
            TextField("평론가 이름 (선택)", text: $store.authorName)
                .font(.subheadline)
                .textInputAutocapitalization(.never)
                .submitLabel(.done)
                .padding(.horizontal, 16)
                .frame(minHeight: 46)
                .background(fieldBackground)
        }
        .padding(22)
        .background(BeaverUI.ColorToken.Surface.card, in: .rect(cornerRadius: BeaverUI.Radius.bookSearch))
    }

    private var ratingPicker: some View {
        HStack(spacing: 3) {
            ForEach(1...StarRatingView.maximum, id: \.self) { star in
                Button {
                    store.stars = star
                } label: {
                    Image(systemName: "star.fill")
                        .font(.system(size: 34))
                        .foregroundStyle(star <= store.stars ? BeaverUI.ColorToken.Rating.filled : BeaverUI.ColorToken.Rating.empty)
                        .frame(maxWidth: 44, minHeight: 44)
                        .contentShape(.rect)
                }
                .buttonStyle(PressScaleButtonStyle())
                .accessibilityLabel("별점 \(star)점")
                .accessibilityAddTraits(star == store.stars ? .isSelected : [])
            }
            Text("\(store.stars)/\(StarRatingView.maximum)")
                .font(.caption.weight(.semibold))
                .monospacedDigit()
                .contentTransition(.numericText(value: Double(store.stars)))
                .padding(.leading, 5)
                .accessibilityHidden(true)
        }
        // 별을 고르면 색과 숫자가 튀지 않고 바뀌고, 고를 때마다 가볍게 딸깍인다.
        .motion(Motion.settle, value: store.stars)
        .sensoryFeedback(.selection, trigger: store.stars)
    }

    private var commentField: some View {
        VStack(alignment: .trailing, spacing: 4) {
            TextField("내용을 입력하세요.", text: $store.text, axis: .vertical)
                .font(.subheadline)
                .lineLimit(3, reservesSpace: true)
                .focused($commentFocused)
                .accessibilityLabel("한줄 평")
                .frame(maxWidth: .infinity, alignment: .leading)
                .overlay {
                    if store.text.isEmpty && !commentFocused && !store.isSubmitting {
                        // Start focusing without running the text selection gesture during keyboard startup.
                        Color.clear
                            .contentShape(.rect)
                            .onTapGesture { commentFocused = true }
                            .accessibilityHidden(true)
                    }
                }
            Text("\(store.text.count)/\(store.textLimit)")
                .font(.caption2)
                .monospacedDigit()
                .foregroundStyle(BeaverUI.ColorToken.Text.secondary)
        }
        .padding(15)
        .background(fieldBackground)
    }

    private var fieldBackground: some View {
        RoundedRectangle(cornerRadius: 12)
            .fill(BeaverUI.ColorToken.Surface.background)
            .overlay { RoundedRectangle(cornerRadius: 12).strokeBorder(BeaverUI.ColorToken.Surface.outline) }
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
        .padding(.horizontal, 16)
        .padding(.vertical, 9)
        .background(BeaverUI.ColorToken.Surface.background)
    }
}

struct ReviewEditorBackButton: View {
    var circled = true
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: "chevron.left")
                .font(.system(size: 19, weight: .semibold))
                .frame(width: 44, height: 44)
                .background(circled ? BeaverUI.ColorToken.Surface.card : .clear, in: .circle)
                .contentShape(.circle)
        }
        .buttonStyle(PressScaleButtonStyle())
        .accessibilityLabel("뒤로")
    }
}

private extension ReviewSaveError {
    var message: String {
        switch self {
        case .configuration: "Firebase 설정 파일(GoogleService-Info.plist)을 불러오지 못했어요."
        case .authentication: "Firebase 로그인에 실패했어요. 익명 로그인 설정을 확인해 주세요."
        case .permissionDenied: "현재 이 평론을 게시할 수 없어요. 평론 운영팀에 문의해 주세요."
        case .contentRejected: "평론이나 닉네임에 전화번호 또는 이메일 주소가 포함돼 있어요. 연락처를 지운 뒤 다시 시도해 주세요."
        case .noLongerAvailable: "이 평론을 더 이상 게시할 수 없어요."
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
            HStack(spacing: 6) {
                Image(systemName: configuration.isOn ? "checkmark.circle.fill" : "circle")
                    .foregroundStyle(configuration.isOn ? BeaverUI.ColorToken.primaryLight : .white)
                    // 체크 표시는 기본 심볼 바꾸기 효과로 바뀐다.
                    .contentTransition(.symbolEffect(.replace))
                    .accessibilityHidden(true)
                configuration.label
                Spacer(minLength: 0)
            }
            .frame(minHeight: 44, alignment: .leading)
            .contentShape(.rect)
            .motion(Motion.settle, value: configuration.isOn)
        }
        // 글자가 든 줄이라 크기는 그대로 두고 어두워지기만 한다.
        .buttonStyle(PressScaleButtonStyle(pressedScale: 1))
        .accessibilityAddTraits(configuration.isOn ? .isSelected : [])
    }
}
