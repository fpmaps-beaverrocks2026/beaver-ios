import BeaverDesignSystem
import SwiftUI

/// 게임 부스 100개를 몇 칸으로 묶어 보여주는 스탬프 진행 막대.
struct StampProgressBarView: View {
    /// 방문한 부스 수.
    let count: Int
    /// 전체 부스 수.
    let total: Int
    /// 막대를 나누는 칸 수 (100개 부스 → 21칸, 한 칸에 4~5개).
    private let segments = 21

    /// 한 칸이라도 방문했으면 그 칸을 채운다 (1개만 방문해도 진행이 보이게).
    private var filledSegments: Int {
        guard total > 0, count > 0 else { return 0 }
        return min(segments, Int((Double(count) / Double(total) * Double(segments)).rounded(.up)))
    }

    var body: some View {
        HStack(spacing: 3) {
            ForEach(0..<segments, id: \.self) { index in
                RoundedRectangle(cornerRadius: 2)
                    .fill(index < filledSegments ? BeaverUI.ColorToken.primaryLight : .white.opacity(0.14))
            }
        }
        .frame(height: 8)
        // 차오르는 막대라 스프링 대신 빠르게 시작해 천천히 멈추는 곡선.
        .motion(Motion.fill, value: filledSegments)
        .accessibilityElement()
        .accessibilityLabel("스탬프 \(count)개, 전체 \(total)개")
    }
}
