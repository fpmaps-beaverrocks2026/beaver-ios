import BeaverDesignSystem
import SwiftUI

/// 평론 탭. 평론은 부스 간판을 찍어 부스를 찾은 뒤 남기므로, 간판 스캔으로 안내한다.
struct ReviewTabView: View {
    /// 「간판 찍으러 가기」를 누르면 간판 스캔 탭으로 바꾼다.
    let onScan: () -> Void

    var body: some View {
        NavigationStack {
            ContentUnavailableView {
                Label("부스 평론", systemImage: "pencil.tip")
            } description: {
                Text("부스 간판을 찍으면 그 부스에 평론을 남길 수 있어요.")
            } actions: {
                Button("간판 찍으러 가기") { onScan() }
                    .primaryButton()
                    .padding(.horizontal, BeaverUI.Spacing._24)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(BeaverUI.ColorToken.neutralDark)
        }
    }
}
