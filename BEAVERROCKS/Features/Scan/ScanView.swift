import BeaverDesignSystem
import SwiftUI

/// 간판 스캔 탭 자리. 기능은 뒤 작업에서 채운다.
struct ScanView: View {
    var body: some View {
        ContentUnavailableView("간판 스캔", systemImage: "camera")
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(BeaverUI.ColorToken.neutralDark)
    }
}
