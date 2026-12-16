import SwiftUI

/// 부스 이미지와 글자 사이에 놓는 검정 그라데이션.
struct BoothArtScrim: View {
    var body: some View {
        LinearGradient(
            stops: [
                .init(color: .black.opacity(0.7), location: 0),
                .init(color: .black.opacity(0.3), location: 0.42308)
            ],
            startPoint: .leading,
            endPoint: .trailing
        )
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}
