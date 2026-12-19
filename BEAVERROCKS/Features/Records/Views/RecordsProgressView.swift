import BeaverDesignSystem
import SwiftUI

struct RecordsProgressView: View {
    let count: Int
    let total: Int
    let last: VisitedGame?

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: BeaverUI.Spacing._12) {
                    HStack(alignment: .firstTextBaseline, spacing: BeaverUI.Spacing._8) {
                        Text(count.formatted())
                            .beaverTypography(.largeTitle.weight(.bold))
                            .monospacedDigit()
                            .foregroundStyle(BeaverUI.ColorToken.primaryLight)
                            .contentTransition(.numericText())
                        Text("/ \(total) 부스 방문")
                            .beaverTypography(.body2.weight(.semibold))
                    }
                    .accessibilityElement(children: .combine)

                    StampProgressBarView(count: count, total: total)

                    Group {
                        if let last {
                            Text("마지막 방문 \(last.date.formatted(date: .omitted, time: .shortened)) · 부스 \(last.game.displayBooth) \(last.game.titleKo)")
                        } else {
                            Text("카메라로 간판을 찍으면 첫 방문이 기록돼요.")
                        }
                    }
                    .beaverTypography(.caption1)
                }
                .foregroundStyle(BeaverUI.ColorToken.Text.secondary)
                .padding(BeaverUI.Spacing._16)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .background(BeaverUI.ColorToken.Surface.background)
            .navigationTitle("방문 진행 현황")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("닫기") { dismiss() }
                }
            }
        }
    }
}
