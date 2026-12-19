import BeaverDesignSystem
import ComposableArchitecture
import SwiftUI

/// 간판 스캔 화면. 카메라 탭과 길찾기는 같은 뷰파인더에서 각각의 확인 동작을 제공한다.
struct ScanView: View {
    @Bindable var store: StoreOf<ScanFeature>
    var onPickStartManually: (() -> Void)?
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        NavigationStack {
            content
                .analyticsScreen(.scan)
                .toolbar(.hidden, for: .navigationBar)
                .toolbar(.hidden, for: .tabBar)
                .navigationDestination(item: $store.scope(state: \.detail, action: \.detail)) { detailStore in
                    GameDetailView(store: detailStore)
                }
        }
        .sheet(isPresented: $store.isSearchPresented) {
            GameSearchView(
                games: Catalog.bundled.games,
                isVisited: { store.visitLog.isVisited($0) },
                onSelect: { store.send(.searchResultSelected($0)) }
            )
        }
        .sensoryFeedback(.selection, trigger: store.soloGame?.no) { _, new in new != nil }
        .sensoryFeedback(.success, trigger: recognizedGame?.no) { _, new in new != nil }
        .onAppear { store.send(.onAppear) }
        .onDisappear {
            // 길안내 카메라는 출발지가 정해지면 자식 상태와 세션이 함께 정리된다.
            if !store.purpose.isRouteStart { store.send(.onDisappear) }
        }
        .onChange(of: scenePhase) { _, phase in
            switch phase {
            case .active: store.send(.sceneBecameActive)
            case .background: store.send(.sceneEnteredBackground)
            default: break
            }
        }
    }

    private var content: some View {
        GeometryReader { geometry in
            ZStack {
                ScannerStageView(store: store)
                    .ignoresSafeArea()

                if store.isSearching || recognizedGame != nil {
                    scanFrame(in: geometry.size)
                }

                VStack(spacing: 0) {
                    header
                    Spacer(minLength: 0)
                    footer
                }
            }
        }
        .background(BeaverUI.ColorToken.Surface.background)
        .motion(Motion.settle, value: store.soloGame)
    }

    /// 뷰파인더 틀. 안내 문구나 부스 카드가 바뀌어도 움직이지 않도록 화면 크기만으로 자리를 정한다.
    private func scanFrame(in size: CGSize) -> some View {
        let frameHeight = min((size.width - 34) * 336.0 / 368.0, size.height * 0.46)
        // Hi-Fi에서 틀 가운데는 안전 영역 높이의 43.5% 지점. 작은 화면에서는 제목 아래로 내린다.
        let centerY = max(size.height * 0.435, 150 + frameHeight / 2)
        return CornerBracketFrame()
            .stroke(BeaverUI.ColorToken.Text.onOverlay,
                    style: StrokeStyle(lineWidth: 4, lineCap: .round, lineJoin: .round))
            .frame(width: frameHeight * 368.0 / 336.0, height: frameHeight)
            .position(x: size.width / 2, y: centerY)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }

    private var header: some View {
        VStack(spacing: BeaverUI.Spacing._24) {
            HStack(spacing: BeaverUI.Spacing._8) {
                Button("홈으로 돌아가기", systemImage: "chevron.backward") {
                    store.send(.homeButtonTapped)
                }
                .labelStyle(.iconOnly)
                .font(.system(size: 16, weight: .semibold))
                .frame(width: 24, height: 24)
                .frame(width: Theme.touchMinimum, height: Theme.touchMinimum, alignment: .topLeading)
                .contentShape(.rect)
                .buttonStyle(PressScaleButtonStyle())

                Spacer()

                // 간판 하나가 잡혀 부스 카드가 뜨면 Hi-Fi처럼 뒤로 가기만 남긴다.
                if let onPickStartManually, store.soloGame == nil {
                    Button(action: onPickStartManually) {
                        MapHallChip(title: "직접 고를래요", interactive: true)
                    }
                    .buttonStyle(GlassContentButtonStyle())
                    .accessibilityHint("부스 목록에서 출발 위치를 고릅니다")
                }

                if store.soloGame == nil, recognizedGame == nil {
                    if store.isRunning { flashButton }
                    menu
                }
            }
            .tint(BeaverUI.ColorToken.Text.onOverlay)

            VStack(spacing: BeaverUI.Spacing._8) {
                Text("지금 계신 부스를 촬영해주세요")
                    .beaverTypography(.title1)
                    .accessibilityAddTraits(.isHeader)
                Text(hint)
                    .beaverTypography(.body2)
                    .contentTransition(.opacity)
                    .motion(Motion.swap, value: hint)
            }
            .multilineTextAlignment(.center)
            .shadow(color: .black.opacity(0.75), radius: 10, x: 2, y: 2)
        }
        .foregroundStyle(BeaverUI.ColorToken.Text.onOverlay)
        .padding(.horizontal, BeaverUI.Spacing._16)
    }

    private var footer: some View {
        VStack(spacing: 0) {
            if let game = recognizedGame ?? store.soloGame, store.isSearching || recognizedGame != nil {
                BoothBannerCard(game: game) {
                    BoothCardButton(kind: store.purpose == .checkIn ? .confirmBooth : .startHere) {
                        store.send(.confirmBoothButtonTapped)
                    }
                    .disabled(recognizedGame != nil)
                }
                .transition(.arrive(from: .bottom, reduceMotion: reduceMotion))
            } else if !store.isSearching {
                ScanSheetView(
                    phase: store.phase,
                    onSelectCandidate: { store.send(.candidateSelected($0)) },
                    onRestart: restart,
                    onSearch: { store.send(.searchButtonTapped) },
                    onOpenSettings: { store.send(.openSettingsButtonTapped) }
                )
                .transition(.swapFade)
            }

            BeaverUI.UnderlinedButton("홈으로 돌아가기") { store.send(.homeButtonTapped) }
                .foregroundStyle(BeaverUI.ColorToken.Text.onOverlay, BeaverUI.ColorPrimitive.Grayscale._300)
        }
        .padding(.horizontal, BeaverUI.Spacing._16)
        .padding(.top, BeaverUI.Spacing._16)
        .padding(.bottom, BeaverUI.Spacing._20)
        .frame(maxWidth: .infinity)
        .background(alignment: .bottom) {
            LinearGradient(colors: [.clear, BeaverUI.ColorToken.Surface.card],
                           startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea(edges: .bottom)
                .allowsHitTesting(false)
        }
    }

    private var flashButton: some View {
        Button {
            store.send(.torchButtonTapped)
        } label: {
            Label(store.isTorchOn ? "플래시 끄기" : "플래시 켜기",
                  systemImage: store.isTorchOn ? "bolt.fill" : "bolt.slash.fill")
                .labelStyle(.iconOnly)
                .frame(minWidth: Theme.touchMinimum, minHeight: Theme.touchMinimum)
        }
        .tint(store.isTorchOn ? BeaverUI.ColorToken.primaryLight : BeaverUI.ColorToken.Text.primary)
    }

    private var recognizedGame: CatalogGame? {
        if case .recognized(let game) = store.phase { game } else { nil }
    }

    private var hint: String {
        if store.soloGame == nil, recognizedGame == nil {
            if store.trackedGames.count > 1 {
                return "간판이 \(store.trackedGames.count)개 보여요 · 하나만 화면에 담아주세요"
            }
            if store.showsSteadyHint { return "잠깐 멈춰주세요. 흔들리면 글자를 읽기 어려워요" }
        }
        if store.purpose.isRouteStart, store.soloGame != nil, recognizedGame == nil {
            return "구독자님, 저기로 갈까요? 부스까지 길 안내를 도와드릴게요"
        }
        // Hi-Fi 「길찾기_촬영」 CASE 1~3.
        switch store.purpose {
        case .checkIn, .routeStart(.boothDetail): return "부스 이름이 보이도록 간판을 화면에 맞춰주세요"
        case .routeStart(.mapSheet): return "구독자님, 저기로 갈까요? 부스까지 길 안내를 도와드릴게요"
        }
    }

    private var menu: some View {
        Menu {
            Button("목록에서 찾기", systemImage: "magnifyingglass") { store.send(.searchButtonTapped) }
            if store.isSearching || store.isRunning {
                Button("다시 스캔", systemImage: "arrow.clockwise", action: restart)
                Picker("확대", selection: $store.zoom.sending(\.zoomSelected)) {
                    ForEach([1.0, 2.0, 3.0], id: \.self) { factor in
                        Text("\(Int(factor))×").tag(factor)
                    }
                }
                Toggle("읽은 글자 보기", systemImage: "text.viewfinder", isOn: $store.showsOCR)
            }
        } label: {
            Label("더 보기", systemImage: "ellipsis")
                .labelStyle(.iconOnly)
                .frame(minWidth: Theme.touchMinimum, minHeight: Theme.touchMinimum)
        }
    }

    private func restart() {
        store.send(.restartButtonTapped, animation: Motion.resolved(Motion.settle, reduceMotion: reduceMotion))
    }
}

#Preview {
    ScanView(store: Store(initialState: ScanFeature.State()) { ScanFeature() })
        .preferredColorScheme(.dark)
}
