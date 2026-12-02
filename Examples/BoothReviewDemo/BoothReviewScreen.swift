import BeaverDesignSystem
import SwiftUI

private struct BoothReview: Encodable {
    let id = UUID()
    let boothID: String
    let boothName: String
    let score: Int
    let text: String
    let createdAt: Date

    func save() throws {
        let directory = try FileManager.default.url(
            for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true
        ).appending(path: "BoothReviews", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)

        let file = directory.appending(path: id.uuidString).appendingPathExtension("json")
        try JSONEncoder().encode(self).write(to: file, options: .atomic)
    }
}

struct BoothReviewScreen: View {
    @Environment(\.dismiss) private var dismiss
    @State private var score = 80.0
    @State private var reviewText = ""
    @State private var publishedReview: BoothReview?
    @State private var showsSaveError = false

    let boothID: String
    let boothName: String

    private var trimmedText: String { reviewText.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        VStack(spacing: BeaverUI.Spacing._16) {
            if let publishedReview {
                BeaverUI.DismissibleHeader(title: publishedReview.boothName) { dismiss() }
                BoothReviewReveal(review: publishedReview)
            } else {
                BeaverUI.DismissibleHeader(title: "평론 남기기", subtitle: boothName) { dismiss() }
                form
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(BeaverUI.ColorToken.neutralDark.ignoresSafeArea())
        .alert("평론을 저장하지 못했어요", isPresented: $showsSaveError) {
            Button("확인", role: .cancel) {}
        } message: {
            Text("잠시 후 다시 등록해 주세요.")
        }
    }

    private var form: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: BeaverUI.Spacing._16) {
                Text("점수 \(Int(score))/100")
                    .beaverTypography(.title2)
                Slider(value: $score, in: 0...100, step: 1) {
                    Text("점수")
                }
                .tint(BeaverUI.ColorToken.primaryLight)
                .accessibilityValue("\(Int(score))점")

                TextField("이 부스에 대한 평론을 적어주세요", text: $reviewText, axis: .vertical)
                    .beaverTypography(.body2)
                    .lineLimit(4...8)
                    .padding(BeaverUI.Spacing._16)
                    .background(BeaverUI.ColorToken.Field.background, in: .rect(cornerRadius: BeaverUI.Radius.selectionField))
                    .accessibilityIdentifier("review-text")

                Button(action: submitReview) {
                    Text("등록")
                        .beaverTypography(.button)
                        .frame(maxWidth: .infinity, minHeight: 44)
                }
                .buttonStyle(.borderedProminent)
                .tint(BeaverUI.ColorToken.primaryLight)
                .foregroundStyle(BeaverUI.ColorToken.neutralDark)
                .disabled(trimmedText.isEmpty)
                .accessibilityIdentifier("submit-review")
            }
            .padding(BeaverUI.Spacing._20)
        }
        .scrollDismissesKeyboard(.interactively)
    }

    private func submitReview() {
        let review = BoothReview(boothID: boothID, boothName: boothName, score: Int(score),
                                 text: trimmedText, createdAt: .now)
        do {
            try review.save()
            publishedReview = review
        } catch {
            showsSaveError = true
        }
    }
}

private struct BoothReviewReveal: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .largeTitle) private var scoreSize = 84.0
    @State private var revealed = false

    let review: BoothReview

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: BeaverUI.Spacing._16) {
                HStack(alignment: .firstTextBaseline, spacing: BeaverUI.Spacing._4) {
                    Text(review.score, format: .number)
                        .font(.system(size: scoreSize, weight: .black).monospacedDigit())
                        .foregroundStyle(Color(red: 0.88, green: 0.43, blue: 0.35))
                    Text("/ 100")
                        .beaverTypography(.body2)
                        .foregroundStyle(.secondary)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("평점 \(review.score)점")
                .accessibilityIdentifier("published-score")
                .scaleEffect(revealed || reduceMotion ? 1 : 0.88, anchor: .leading)
                .animation(reduceMotion ? nil : .easeOut(duration: 0.32), value: revealed)

                Text(review.text)
                    .beaverTypography(.title2)
                    .textSelection(.enabled)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("published-review")
                    .opacity(revealed || reduceMotion ? 1 : 0)
                    .animation(reduceMotion ? nil : .easeIn(duration: 0.25).delay(0.18), value: revealed)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(BeaverUI.Spacing._24)
        }
        .onAppear { revealed = true }
    }
}
