import BeaverDesignSystem
import ComposableArchitecture
import SwiftUI

/// 스캔 화면의 둥근 뷰파인더 (라운드 28).
/// 카메라 미리보기 위에 추적 중인 간판 위치를 표시한다. 맞춰야 할 가이드 프레임은 두지 않는다.
///
/// 카메라는 9:16 프레임의 가운데 정사각형만 읽는다 (`CameraScanEngine`의 regionOfInterest).
/// 미리보기가 뷰파인더를 꽉 채우므로 그 정사각형은 뷰파인더 가운데에 놓인다.
struct ScannerStageView: View {
    let store: StoreOf<ScanFeature>
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// 뷰파인더 모서리. 화면을 꽉 채울 때는 0.
    var cornerRadius: CGFloat = Theme.viewfinderRadius
    /// 화면을 꽉 채울 때 상태 표시가 상태 바 · 내비게이션 바에 가리지 않게 띄울 여백.
    var overlayInsets = EdgeInsets()

    /// 버튼으로 확정해 인식이 끝났는지 (체크와 「간판 인식 완료」 알약을 띄운다).
    private var isRecognized: Bool {
        if case .recognized = store.phase { true } else { false }
    }

    /// 카메라 미리보기를 그릴 수 있는지.
    private var showsPreview: Bool {
        store.phase != .cameraDenied && store.phase != .cameraUnavailable
    }

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .topLeading) {
                Color.black
                content
                highlightLayer(in: proxy.size)
                overlays(in: proxy.size)
            }
        }
        .clipShape(.rect(cornerRadius: cornerRadius))
        .motion(Motion.settle, value: isRecognized)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text(caption))
    }

    // MARK: - 내용

    /// 뷰파인더 안의 그림: 카메라 미리보기, 또는 카메라를 쓸 수 없을 때 아이콘.
    @ViewBuilder
    private var content: some View {
        if showsPreview {
            CameraPreview()
        } else {
            Image(systemName: "camera.fill")
                .font(.system(size: 44))
                .foregroundStyle(.white.opacity(0.3))
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    /// 추적 중인 간판 제목 위치. 버튼으로 확정한 간판에만 체크를 붙인다.
    private func highlightLayer(in size: CGSize) -> some View {
        ForEach(store.signs) { sign in
            let rect = ImageGeometry.viewRect(for: sign.box, imageSize: CameraService.portraitFrameSize,
                                              in: size, fill: true)
                .insetBy(dx: -6, dy: -4)
            RoundedRectangle(cornerRadius: 8)
                .strokeBorder(BeaverUI.ColorToken.primaryLight, lineWidth: 2)
                .background(BeaverUI.ColorToken.primaryLight.opacity(0.14), in: .rect(cornerRadius: 8))
                .frame(width: rect.width, height: rect.height)
                .overlay(alignment: .topTrailing) {
                    if isRecognized {
                        VisitedCheckView(size: 22)
                            .offset(x: 11, y: -11)
                            // 확정되면 체크가 작게 시작해 커진다. 동작 줄이기에서는 나타나기만 한다.
                            .transition(reduceMotion ? .opacity : .scale(scale: 0.6).combined(with: .opacity))
                    }
                }
                .position(x: rect.midX, y: rect.midY)
                .transition(reduceMotion ? .opacity : .scale(scale: 1.1).combined(with: .opacity))
        }
        .allowsHitTesting(false)
    }

    // MARK: - 뷰파인더 위 표시

    /// 뷰파인더 아래쪽에 겹치는 읽은 글자(디버그). 상태는 스캔 화면 제목 아래 문구와 결과 시트가 알려준다.
    private func overlays(in size: CGSize) -> some View {
        ZStack {
            VStack(spacing: 8) {
                if store.showsOCR, !store.ocrLines.isEmpty {
                    OCRDebugView(lines: store.ocrLines)
                }
            }
            .padding(.horizontal, 12)
            .padding(.bottom, 16 + overlayInsets.bottom)
            .frame(maxHeight: .infinity, alignment: .bottom)
        }
        .frame(width: size.width, height: size.height)
    }

    /// 왼쪽 위 상태 알약 문구.
    private var statusText: String {
        switch store.phase {
        case .starting: "카메라 준비 중"
        case .scanning:
            if let game = store.soloGame {
                "\(game.titleKo) 인식됨"
            } else if store.trackedGames.count > 1 {
                "간판 \(store.trackedGames.count)개 인식 중"
            } else {
                "간판 찾는 중"
            }
        case .recognized: "간판 인식 완료"
        case .candidates: "비슷한 게임을 찾았어요"
        case .cameraDenied: "카메라 권한이 꺼져 있어요"
        case .cameraUnavailable: "카메라를 쓸 수 없어요"
        }
    }

    /// VoiceOver가 뷰파인더 전체를 읽을 때 쓰는 문구.
    private var caption: String {
        switch store.phase {
        case .recognized(let game): "\(game.titleKo) 부스를 찾았어요"
        default: statusText
        }
    }
}
