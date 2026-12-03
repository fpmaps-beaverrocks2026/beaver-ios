import BeaverDesignSystem
import SwiftUI

/// 지도 홈 탭 자리. 기능은 뒤 작업에서 채운다.
struct MapHomeView: View {
    var body: some View {
        ContentUnavailableView("지도 홈", systemImage: "map")
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(BeaverUI.ColorToken.neutralDark)
    }
}
