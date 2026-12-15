import BeaverDesignSystem
import ComposableArchitecture
import SwiftUI

/// 간판 스캔 화면. 카메라 탭과 길찾기는 같은 뷰파인더에서 각각의 확인 동작을 제공한다.
struct ScanView: View {
    @Bindable var store: StoreOf<ScanFeature>
    var routeDestination: CatalogGame?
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
            if !isRouteCamera { store.send(.onDisappear) }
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

                VStack(spacing: 0) {
                    header
                    Spacer(minLength: 0)
                    if store.isSearching || recognizedGame != nil {
                        viewfinder(in: geometry.size)
                        Spacer(minLength: 0)
                    }
                    footer(bottomPadding: footerBottomPadding(for: geometry.size.height))
                }
            }
        }
        .background(BeaverUI.ColorToken.Surface.background)
        .motion(Motion.settle, value: store.soloGame)
    }

    private var isRouteCamera: Bool { store.purpose == .routeStart }

    private func viewfinder(in size: CGSize) -> some View {
        CornerBracketFrame(length: isRouteCamera ? 56 : 60,
                           verticalLength: isRouteCamera ? 60.57 : nil)
            .stroke(BeaverUI.ColorToken.Text.onOverlay,
                    style: StrokeStyle(lineWidth: isRouteCamera ? 3.79 : 4, lineCap: .round, lineJoin: .round))
            .aspectRatio(isRouteCamera ? 348.286 / 318 : 368.0 / 336.0, contentMode: .fit)
            .padding(.horizontal, isRouteCamera ? 27 : 17)
            .frame(maxHeight: size.height * (isRouteCamera ? 0.41 : 0.46))
            .offset(y: isRouteCamera ? -5 : BeaverUI.Spacing._10)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }

    private func footerBottomPadding(for safeHeight: CGFloat) -> CGFloat {
        guard isRouteCamera else { return BeaverUI.Spacing._20 }
        // Figma의 카드 아래 여백은 60pt이며 작은 화면에서는 촬영 영역을 먼저 확보한다.
        return min(60, max(20, safeHeight - 695))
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

    private func footer(bottomPadding: CGFloat) -> some View {
        VStack(spacing: 0) {
            if let destination = routeDestination {
                routeFooter(destination: destination)
            } else if let game = recognizedGame ?? store.soloGame, store.isSearching || recognizedGame != nil {
                BoothBannerCard(game: game) {
                    BoothCardButton(kind: isRouteCamera ? .startHere : .confirmBooth) {
                        store.send(.confirmBoothButtonTapped)
                    }
                    .disabled(recognizedGame != nil)
                }
                .transition(.arrive(from: .bottom, reduceMotion: reduceMotion))
            } else if !store.isSearching {
                scanSheet
            }

            BeaverUI.UnderlinedButton("홈으로 돌아가기") { store.send(.homeButtonTapped) }
                .foregroundStyle(BeaverUI.ColorToken.Text.onOverlay, BeaverUI.ColorPrimitive.Grayscale._300)
        }
        .padding(.horizontal, BeaverUI.Spacing._16)
        .padding(.top, BeaverUI.Spacing._16)
        .padding(.bottom, bottomPadding)
        .frame(maxWidth: .infinity)
        .background(alignment: .bottom) {
            LinearGradient(colors: [.clear, BeaverUI.ColorToken.Surface.card],
                           startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea(edges: .bottom)
                .allowsHitTesting(false)
        }
    }

    @ViewBuilder
    private func routeFooter(destination: CatalogGame) -> some View {
        let start = recognizedGame ?? store.soloGame
        let sameBooth = start?.no == destination.no
        VStack(spacing: BeaverUI.Spacing._8) {
            if let start, !sameBooth {
                HStack(spacing: BeaverUI.Spacing._8) {
                    Text(start.titleKo)
                        .beaverTypography(.body2)
                        .lineLimit(2)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .accessibilityLabel("인식된 출발지, \(start.titleKo)")
                    BoothCardButton(kind: .startHere) { store.send(.confirmBoothButtonTapped) }
                        .disabled(recognizedGame != nil)
                }
                .padding(BeaverUI.Spacing._8)
                .foregroundStyle(BeaverUI.ColorToken.Text.onOverlay)
                .glassEffect(.regular, in: .rect(cornerRadius: BeaverUI.Radius.mapActionButton))
                .transition(.arrive(from: .bottom, reduceMotion: reduceMotion))
            } else if !store.isSearching, recognizedGame == nil {
                scanSheet
            }
            BoothBannerCard(game: destination) {
                if sameBooth {
                    BoothCardButton(kind: .startHere) { store.send(.confirmBoothButtonTapped) }
                        .disabled(recognizedGame != nil)
                } else if let onPickStartManually {
                    BoothCardButton(kind: .pickStart, action: onPickStartManually)
                }
            }
            .accessibilityElement(children: .contain)
            .accessibilityLabel("도착지, \(destination.titleKo)")
        }
    }

    private var scanSheet: some View {
        ScanSheetView(
            phase: store.phase,
            onSelectCandidate: { store.send(.candidateSelected($0)) },
            onRestart: restart,
            onSearch: { store.send(.searchButtonTapped) },
            onOpenSettings: { store.send(.openSettingsButtonTapped) }
        )
        .transition(.swapFade)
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
        return "부스 이름이 보이도록 간판을 화면에 맞춰주세요"
    }

    private var menu: some View {
        Menu {
            if let onPickStartManually {
                Button("직접 고를래요", systemImage: "magnifyingglass", action: onPickStartManually)
            } else {
                Button("목록에서 찾기", systemImage: "magnifyingglass") { store.send(.searchButtonTapped) }
            }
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
