import BeaverDesignSystem
import SwiftUI

/// 평론 탭 자리. 기능은 뒤 작업에서 채운다.
struct ReviewTabView: View {
    var body: some View {
        ContentUnavailableView("평론", systemImage: "pencil.tip")
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(BeaverUI.ColorToken.neutralDark)
    }
}
