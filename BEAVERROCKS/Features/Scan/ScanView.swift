import BeaverDesignSystem
import ComposableArchitecture
import SwiftUI

/// 간판 스캔 화면. 화면을 꽉 채운 카메라 위에 제목 · 촬영 틀을 두고, 간판 하나가 잡히면 부스 카드를 띄운다.
/// 결과가 나오면 아래쪽에 겹쳐 올라오는 유리 결과 시트를 보여준다.
struct ScanView: View {
    @Bindable var store: StoreOf<ScanFeature>
    /// 앱이 백그라운드로 가면 카메라를 멈추는 데 쓴다.
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        NavigationStack {
            content
                .toolbar {
                    // Hi-Fi: 유리 배경 없는 흰 화살표. 홈(지도)으로 돌아간다.
                    ToolbarItem(placement: .topBarLeading) {
                        Button("홈으로 돌아가기", systemImage: "chevron.left") { store.send(.homeButtonTapped) }
                            .labelStyle(.iconOnly)
                            .tint(BeaverUI.ColorToken.Text.primary)
                    }
                    .sharedBackgroundVisibility(.hidden)
                    if store.isRunning, store.phase != .cameraDenied, store.phase != .cameraUnavailable {
                        ToolbarItem(placement: .topBarTrailing) { flashButton }
                    }
                    ToolbarItem(placement: .topBarTrailing) { menu.tint(BeaverUI.ColorToken.Text.primary) }
                }
        }
        .sheet(item: $store.scope(state: \.detail, action: \.detail)) { detailStore in
            GameDetailSheet(store: detailStore)
        }
        .fullScreenCover(item: $store.scope(state: \.reviewEditor, action: \.reviewEditor), onDismiss: {
            store.send(.reviewEditorCoverDismissed)
        }) { editorStore in
            ReviewEditorView(store: editorStore)
        }
        .sheet(isPresented: $store.isSearchPresented) {
            GameSearchView(
                games: Catalog.bundled.games,
                isVisited: { store.visitLog.isVisited($0) },
                onSelect: { store.send(.searchResultSelected($0)) }
            )
        }
        // 간판이 단독으로 잡혀 버튼이 켜질 때 가볍게, 버튼으로 확정할 때 성공 햅틱.
        .sensoryFeedback(.selection, trigger: store.soloGame?.no) { _, new in new != nil }
        .sensoryFeedback(.success, trigger: recognizedGame?.no) { _, new in new != nil }
        .onAppear { store.send(.onAppear) }
        .onDisappear { store.send(.onDisappear) }
        // 앱이 백그라운드로 가면 카메라와 OCR을 멈춘다 (배터리·발열).
        // 다시 켜질 때는 스캔 화면이 보이고 있을 때만 시작한다 (다른 탭에서 카메라가 켜지지 않게).
        .onChange(of: scenePhase) { _, phase in
            switch phase {
            case .active: store.send(.sceneBecameActive)
            case .background: store.send(.sceneEnteredBackground)
            default: break
            }
        }
    }

    /// 화면을 꽉 채운 카메라 위에 제목 · 촬영 틀 · 잡힌 부스 카드를 겹친다. 결과가 나오면 아래쪽에 결과 시트를 띄운다.
    private var content: some View {
        GeometryReader { proxy in
            ZStack(alignment: .bottom) {
                ScannerStageView(store: store, cornerRadius: 0, overlayInsets: proxy.safeAreaInsets)
                    .ignoresSafeArea()

                VStack(spacing: 0) {
                    VStack(spacing: BeaverUI.Spacing._8) {
                        Text("지금 계신 부스를 촬영해주세요")
                            .beaverTypography(.title1.weight(.bold))
                            .foregroundStyle(BeaverUI.ColorToken.Text.primary)
                            .accessibilityAddTraits(.isHeader)
                        Text(hint)
                            .beaverTypography(.body2.weight(.regular))
                            .foregroundStyle(BeaverUI.ColorToken.Text.primary.opacity(0.85))
                            .contentTransition(.opacity)
                            .motion(Motion.swap, value: hint)
                    }
                    .multilineTextAlignment(.center)
                    .shadow(color: .black.opacity(0.5), radius: 6)
                    .padding(.top, BeaverUI.Spacing._24)

                    CornerBracketFrame()
                        .stroke(BeaverUI.ColorToken.Text.primary, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                        // 결과 시트가 올라오면 틀을 숨긴다.
                        .opacity(store.isSearching ? 1 : 0)
                        .aspectRatio(1.1, contentMode: .fit)
                        .padding(.horizontal, BeaverUI.Spacing._16)
                        .padding(.vertical, BeaverUI.Spacing._24)
                        .frame(maxHeight: .infinity)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)

                    if store.isSearching {
                        VStack(spacing: BeaverUI.Spacing._8) {
                            if let game = store.soloGame {
                                // 카드를 누르면 그 부스로 확정하고, 「여기서 출발」은 지도에서 보여준다.
                                BoothBannerCard(game: game) {
                                    StartHereButton { store.send(.startHereButtonTapped) }
                                }
                                .onTap(hint: "부스를 확정합니다") {
                                    store.send(.findBoothButtonTapped,
                                               animation: Motion.resolved(Motion.settle, reduceMotion: reduceMotion))
                                }
                                // 간판이 잡히면 아래에서 살짝 떠오른다.
                                .transition(.arrive(from: .bottom, reduceMotion: reduceMotion))
                            }
                            BeaverUI.UnderlinedButton("홈으로 돌아가기") { store.send(.homeButtonTapped) }
                        }
                        .padding(.bottom, BeaverUI.Spacing._8)
                        .transition(.swapFade)
                    }
                }
                .padding(.horizontal, BeaverUI.Spacing._16)
                .motion(Motion.settle, value: store.soloGame)

                if !store.isSearching {
                    ScanSheetView(
                        phase: store.phase,
                        onReview: { _ in store.send(.reviewButtonTapped) },
                        onShowRecognized: { _ in store.send(.showRecognizedButtonTapped) },
                        onSelectCandidate: { store.send(.candidateSelected($0)) },
                        onRestart: { store.send(.restartButtonTapped, animation: Motion.resolved(Motion.settle, reduceMotion: reduceMotion)) },
                        onSearch: { store.send(.searchButtonTapped) },
                        onOpenSettings: { store.send(.openSettingsButtonTapped) }
                    )
                    .padding(.horizontal, 8)
                    // 탭 바에 붙지 않게 띄운다.
                    .padding(.bottom, 12)
                    // 올라온 길로 내려간다.
                    .transition(.rise(reduceMotion: reduceMotion))
                }
            }
        }
        .motion(Motion.settle, value: store.isSearching)
        // 간판 틀은 카메라를 따라 움직인다. 튀면 실제 간판보다 앞서 나가 보이니 감쇠 1.0으로 짧게 따라간다.
        .motion(Motion.settle, value: store.signs)
        .background(BeaverUI.ColorToken.Surface.background)
    }

    /// 플래시 버튼. 켜지면 주요색으로 채운다.
    private var flashButton: some View {
        Button {
            store.send(.torchButtonTapped)
        } label: {
            Label(store.isTorchOn ? "플래시 끄기" : "플래시 켜기",
                  systemImage: store.isTorchOn ? "bolt.fill" : "bolt.slash.fill")
        }
        .tint(store.isTorchOn ? BeaverUI.ColorToken.primaryLight : BeaverUI.ColorToken.Text.primary)
    }

    /// 버튼으로 확정해 인식이 끝난 게임 (성공 햅틱 트리거).
    private var recognizedGame: CatalogGame? {
        if case .recognized(let game) = store.phase { game } else { nil }
    }

    /// 제목 아래 안내 문구. 지금 상황에서 사용자가 할 일을 한 줄로 알려준다.
    private var hint: String {
        if store.phase == .starting { return "카메라를 켜고 있어요" }
        if store.trackedGames.count > 1 { return "간판이 \(store.trackedGames.count)개 보여요 · 하나만 화면에 담아주세요" }
        if store.showsSteadyHint { return "잠깐 멈춰주세요. 흔들리면 글자를 읽기 어려워요" }
        return "부스 간판이 잘 보이게 찍으면 출발 위치를 찾을 수 있어요"
    }

    /// 내비게이션 바 오른쪽 더 보기 메뉴: 목록 검색 · 다시 스캔 · 확대 · 읽은 글자 보기.
    private var menu: some View {
        Menu {
            Button("목록에서 찾기", systemImage: "magnifyingglass") { store.send(.searchButtonTapped) }
            Button("다시 스캔", systemImage: "arrow.clockwise") {
                store.send(.restartButtonTapped, animation: Motion.resolved(Motion.settle, reduceMotion: reduceMotion))
            }
            Picker("확대", selection: $store.zoom.sending(\.zoomSelected)) {
                ForEach([1.0, 2.0, 3.0], id: \.self) { factor in
                    Text("\(Int(factor))×").tag(factor)
                }
            }
            Toggle("읽은 글자 보기", systemImage: "text.viewfinder", isOn: $store.showsOCR)
        } label: {
            Label("더 보기", systemImage: "ellipsis")
        }
    }
}

#Preview {
    ScanView(store: Store(initialState: ScanFeature.State()) { ScanFeature() })
        .preferredColorScheme(.dark)
}
