import BeaverDesignSystem
import SwiftUI

/// 나의 기록 탭 자리. 기능은 뒤 작업에서 채운다.
struct MyRecordsView: View {
    var body: some View {
        ContentUnavailableView("나의 기록", systemImage: "list.clipboard")
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(BeaverUI.ColorToken.neutralDark)
    }
}
