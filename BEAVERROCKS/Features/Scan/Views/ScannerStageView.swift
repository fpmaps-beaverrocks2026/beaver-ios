import BeaverDesignSystem
import ComposableArchitecture
import SwiftUI

/// 촬영 가이드 뒤에 깔리는 카메라 미리보기.
struct ScannerStageView: View {
    let store: StoreOf<ScanFeature>

    var body: some View {
        ZStack {
            BeaverUI.ColorToken.Surface.background
            if store.phase == .cameraDenied || store.phase == .cameraUnavailable {
                Image(systemName: "camera.fill")
                    .font(.system(size: 44))
                    .foregroundStyle(BeaverUI.ColorToken.Text.tertiary)
            } else {
                CameraPreview()
                Color.black.opacity(0.24)
            }
        }
        .overlay(alignment: .center) {
            if store.showsOCR, !store.ocrLines.isEmpty {
                OCRDebugView(lines: store.ocrLines)
                    .padding(.horizontal, BeaverUI.Spacing._16)
            }
        }
        .accessibilityHidden(!store.showsOCR)
    }
}
