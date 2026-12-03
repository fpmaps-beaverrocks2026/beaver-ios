import BeaverDesignSystem
import ComposableArchitecture
import SwiftUI

/// 간판 스캔 화면. 찾는 중에는 제목 + 뷰파인더 + 주요 버튼을, 결과가 나오면
/// 뷰파인더 아래쪽에 겹쳐 올라오는 유리 결과 시트를 보여준다.
struct ScanView: View {
    @Bindable var store: StoreOf<ScanFeature>
    /// 앱이 백그라운드로 가면 카메라를 멈추는 데 쓴다.
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        NavigationStack {
            content
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) { menu.tint(BeaverUI.ColorToken.neutralPrimary) }
                }
        }
        .sheet(item: $store.scope(state: \.detail, action: \.detail)) { detailStore in
            GameDetailView(store: detailStore)
        }
        .sheet(item: $store.scope(state: \.reviewEditor, action: \.reviewEditor)) { editorStore in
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

    /// 제목 · 뷰파인더 · 주요 버튼, 결과가 나오면 아래쪽에 겹치는 결과 시트.
    private var content: some View {
        ZStack(alignment: .bottom) {
            VStack(alignment: .leading, spacing: 0) {
                if store.isSearching {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("부스 간판을 찍어주세요")
                            .beaverTypography(.title2.weight(.bold))
                            .foregroundStyle(.white)
                            .accessibilityAddTraits(.isHeader)
                        Text("간판 하나를 화면에 담으면 평론을 남길 수 있어요")
                            .beaverTypography(.body2.weight(.regular))
                            .foregroundStyle(BeaverUI.ColorPrimitive.Grayscale._400)
                    }
                    .padding(.top, 24)
                    .transition(.opacity.combined(with: .move(edge: .top)))
                }

                ScannerStageView(store: store)
                    .frame(minHeight: 220, maxHeight: 400)
                    .layoutPriority(1)
                    .padding(.top, 24)

                if store.isSearching {
                    VStack(spacing: 12) {
                        // 간판 하나가 단독으로 잡혔을 때만 켜진다. 누르면 그 부스로 확정한다.
                        Button("간판으로 부스 찾기") {
                            store.send(.findBoothButtonTapped, animation: .snappy)
                        }
                        .primaryButton()
                        .disabled(store.soloGame == nil)
                        .animation(.snappy, value: store.soloGame)
                        Text(hint)
                            .beaverTypography(.caption1)
                            .foregroundStyle(BeaverUI.ColorPrimitive.Grayscale._400)
                            .multilineTextAlignment(.center)
                            .contentTransition(.opacity)
                            .animation(.default, value: hint)
                    }
                    .padding(.top, 24)
                    .transition(.opacity)
                }

                Spacer(minLength: 0)
            }
            .padding(.horizontal, BeaverUI.Spacing._24)

            if !store.isSearching {
                ScanSheetView(
                    phase: store.phase,
                    onReview: { _ in store.send(.reviewButtonTapped) },
                    onShowRecognized: { _ in store.send(.showRecognizedButtonTapped) },
                    onSelectCandidate: { store.send(.candidateSelected($0)) },
                    onRestart: { store.send(.restartButtonTapped, animation: .snappy) },
                    onSearch: { store.send(.searchButtonTapped) },
                    onOpenSettings: { store.send(.openSettingsButtonTapped) }
                )
                .padding(.horizontal, 8)
                // 탭 바에 붙지 않게 띄운다.
                .padding(.bottom, 12)
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(.snappy, value: store.isSearching)
        .animation(.snappy, value: store.signs)
        .background(BeaverUI.ColorToken.neutralDark)
        .toast(store.toastMessage)
    }

    /// 버튼으로 확정해 인식이 끝난 게임 (성공 햅틱 트리거).
    private var recognizedGame: CatalogGame? {
        if case .recognized(let game) = store.phase { game } else { nil }
    }

    /// 주요 버튼 아래 안내 문구. 지금 상황에서 사용자가 할 일을 한 줄로 알려준다.
    private var hint: String {
        if store.phase == .starting { return "카메라를 켜고 있어요" }
        if let game = store.soloGame { return "‘\(game.titleKo)’ 간판이 잡혔어요 · 버튼을 눌러 부스를 확인하세요" }
        if store.trackedGames.count > 1 { return "간판이 \(store.trackedGames.count)개 보여요 · 하나만 화면에 담아주세요" }
        if store.showsSteadyHint { return "잠깐 멈춰주세요. 흔들리면 글자를 읽기 어려워요" }
        return "간판 하나가 잡히면 버튼이 켜져요"
    }

    /// 내비게이션 바 오른쪽 더 보기 메뉴: 목록 검색 · 다시 스캔 · 확대 · 읽은 글자 보기.
    private var menu: some View {
        Menu {
            Button("목록에서 찾기", systemImage: "magnifyingglass") { store.send(.searchButtonTapped) }
            Button("다시 스캔", systemImage: "arrow.clockwise") {
                store.send(.restartButtonTapped, animation: .snappy)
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
