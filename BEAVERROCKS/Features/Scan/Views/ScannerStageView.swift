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
        .clipShape(.rect(cornerRadius: Theme.viewfinderRadius))
        .animation(.snappy, value: isRecognized)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text(caption))
    }

    // MARK: - 내용

    /// 뷰파인더 안의 그림: 카메라 미리보기, 또는 카메라를 쓸 수 없을 때 아이콘.
    @ViewBuilder
    private var content: some View {
        if showsPreview {
            CameraPreview(session: CameraService.shared.session)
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
                            .transition(.scale.combined(with: .opacity))
                    }
                }
                .position(x: rect.midX, y: rect.midY)
                .transition(.scale(scale: 1.1).combined(with: .opacity))
        }
        .allowsHitTesting(false)
    }

    // MARK: - 뷰파인더 위 표시

    /// 뷰파인더 가장자리에 겹치는 표시: 상태 알약 · 플래시 버튼 · 읽은 글자 · 안내 알약.
    private func overlays(in size: CGSize) -> some View {
        ZStack {
            HStack(alignment: .top) {
                // 확정하면 결과 시트가 아래를 덮으므로 완료 표시는 위에 둔다.
                if isRecognized {
                    GlassPillView(text: "간판 인식 완료", systemImage: "checkmark", tinted: true)
                        .transition(.scale(scale: 0.8).combined(with: .opacity))
                } else {
                    GlassPillView(text: statusText, showsDot: store.isSearching)
                }
                Spacer()
                if store.isRunning, showsPreview {
                    flashButton
                }
            }
            .padding(12)
            .frame(maxHeight: .infinity, alignment: .top)

            VStack(spacing: 8) {
                if store.showsOCR, !store.ocrLines.isEmpty {
                    OCRDebugView(lines: store.ocrLines)
                }
                if store.isSearching {
                    GlassPillView(text: "간판 하나만 화면에 담아주세요")
                        .transition(.opacity)
                }
            }
            .padding(.horizontal, 12)
            .padding(.bottom, 16)
            .frame(maxHeight: .infinity, alignment: .bottom)
        }
        .frame(width: size.width, height: size.height)
    }

    /// 켜지면 주요색(라임) `.glassProminent`, 꺼지면 `.glass`.
    @ViewBuilder
    private var flashButton: some View {
        let button = Button {
            store.send(.torchButtonTapped)
        } label: {
            Image(systemName: store.isTorchOn ? "bolt.fill" : "bolt.slash.fill")
                .font(.system(size: 16))
                .frame(width: 20, height: 20)
        }
        .buttonBorderShape(.circle)
        .accessibilityLabel(store.isTorchOn ? "플래시 끄기" : "플래시 켜기")

        if store.isTorchOn {
            button.buttonStyle(.glassProminent).foregroundStyle(BeaverUI.ColorToken.Button.primaryText)
        } else {
            button.buttonStyle(.glass).foregroundStyle(BeaverUI.ColorToken.neutralPrimary)
        }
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
