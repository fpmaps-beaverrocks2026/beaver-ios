import BeaverDesignSystem
import ComposableArchitecture
import IndoorMapComponents
import SwiftUI

/// 길안내 화면. 지도를 바탕에 깔고 위쪽에 안내 문구, 아래쪽에 동작 버튼을 둔다.
/// 출발 위치를 정하는 동안에는 간판 스캔 화면을 꽉 채워 덮는다.
struct RouteView: View {
    @Bindable var store: StoreOf<RouteFeature>
    @State private var zoomRequest = IndoorMapZoomRequest.none
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        GeometryReader { geometry in
            let insets = geometry.safeAreaInsets
            SetecIndoorMapView(
                viewportInsets: .init(top: insets.top + Self.headerHeight, left: 0,
                                      bottom: insets.bottom + Self.footerHeight, right: 0),
                highlightedUnitID: highlightedGame?.unitId.flatMap(UUID.init(uuidString:)),
                focusTrigger: highlightedGame?.no ?? 0,
                zoomRequest: zoomRequest
            )
            .overlay(alignment: .leading) {
                zoomControl
                    .padding(.leading, BeaverUI.Spacing._16)
            }
            .overlay(alignment: .top) {
                header
                    .padding(.top, insets.top)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(alignment: .top) {
                        // 지도 위 글자가 잘 읽히도록 위쪽을 어둡게 덮는다.
                        LinearGradient(colors: [BeaverUI.ColorToken.Surface.background,
                                                BeaverUI.ColorToken.Surface.background.opacity(0)],
                                       startPoint: .top, endPoint: .bottom)
                            .frame(height: insets.top + Self.headerHeight + 40)
                            .allowsHitTesting(false)
                    }
            }
            .overlay(alignment: .bottom) {
                // 지도 왼쪽 아래 Apple 지도 표기(법적 정보)를 가리지 않게 그 위에 둔다.
                footer
                    .padding(.bottom, max(insets.bottom, BeaverUI.Spacing._16) + BeaverUI.Spacing._24)
            }
            .ignoresSafeArea(.container, edges: .vertical)
        }
        .background(BeaverUI.ColorToken.Surface.background)
        // 근처 추천 → 길안내로 넘어갈 때는 위 · 아래 내용만 바꾼다 (움직이지 않고 밝기만).
        .motion(Motion.swap, value: store.phase)
        .fullScreenCover(item: $store.scope(state: \.locate, action: \.locate)) { scanStore in
            ScanView(store: scanStore)
                .overlay(alignment: .topTrailing) {
                    // 회의 결정: 카메라가 기본, 로비처럼 부스가 없는 곳을 위해 직접 고르는 버튼을 따로 둔다.
                    Button("직접 고를래요") { store.send(.pickStartManuallyButtonTapped) }
                        .beaverTypography(.caption1.weight(.medium), scaling: .fixed)
                        .foregroundStyle(BeaverUI.ColorToken.Text.primary)
                        .padding(.horizontal, BeaverUI.Spacing._12)
                        .frame(minHeight: Theme.touchMinimum)
                        .glassEffect(.regular.interactive(), in: .capsule)
                        .padding(.trailing, BeaverUI.Spacing._16)
                        .accessibilityHint("부스 목록에서 출발 위치를 고릅니다")
                }
                .sheet(isPresented: $store.isStartPickerPresented) {
                    GameSearchView(games: Catalog.bundled.games,
                                   isVisited: { store.visitLog.isVisited($0) },
                                   onSelect: { store.send(.startPicked($0)) })
                }
        }
        .sensoryFeedback(.success, trigger: store.start?.no) { old, new in old == nil && new != nil }
    }

    /// 지도에서 강조할 부스: 안내 중이면 도착, 추천 중이면 출발.
    private var highlightedGame: CatalogGame? {
        store.destination ?? store.start
    }

    private static let headerHeight: CGFloat = 150
    private static let footerHeight: CGFloat = 200

    // MARK: - 위쪽

    @ViewBuilder
    private var header: some View {
        VStack(alignment: .leading, spacing: BeaverUI.Spacing._16) {
            navigationBar
            switch store.phase {
            case .guiding: guidingTitle
            case .nearby: nearbyTitle
            case .locating: EmptyView()
            }
        }
        .padding(.horizontal, BeaverUI.Spacing._16)
    }

    /// Hi-Fi: 왼쪽 원형 뒤로 가기, 가운데 「○○ 찾아가는중」.
    private var navigationBar: some View {
        ZStack {
            if store.phase == .guiding, let destination = store.destination {
                Text("\(destination.titleKo) 찾아가는중")
                    .beaverTypography(.body2)
                    .foregroundStyle(BeaverUI.ColorToken.Text.primary)
                    .lineLimit(1)
                    .padding(.horizontal, 56)
            }
            HStack {
                Button {
                    store.send(.closeButtonTapped)
                } label: {
                    Image(systemName: "chevron.backward")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(BeaverUI.ColorToken.Text.primary)
                        .frame(width: Theme.touchMinimum, height: Theme.touchMinimum)
                }
                // 눌림 반응은 반응형 유리가 맡는다 (크기 줄이기를 겹치면 두 번 움직인다).
                .buttonStyle(GlassContentButtonStyle())
                .glassEffect(.regular.interactive(), in: .circle)
                .accessibilityLabel("길안내 닫기")
                Spacer()
            }
        }
        .frame(height: Theme.touchMinimum)
    }

    /// Hi-Fi: 「1전시관 → 2전시관으로 이동이 필요해요 / 빨간점을 따라 가보세요」.
    /// 전시관 · 부스 자리 정보가 아직 없어 부스 번호와 도는 방향으로 안내한다.
    @ViewBuilder
    private var guidingTitle: some View {
        if let start = store.start, let destination = store.destination, let path = store.path {
            VStack(alignment: .leading, spacing: BeaverUI.Spacing._4) {
                Text("부스 \(start.booth) → 부스 \(destination.booth)로 가요")
                    .beaverTypography(.title2)
                    .foregroundStyle(BeaverUI.ColorToken.Text.primary)
                Text(path.passing.isEmpty
                     ? "바로 옆 부스예요"
                     : "\(path.direction.title)으로 부스 \(path.passing.count)개를 지나가요")
                    .beaverTypography(.caption1)
                    .foregroundStyle(BeaverUI.ColorToken.Text.secondary)
                if !store.passingGames.isEmpty {
                    passingRow
                        .padding(.top, BeaverUI.Spacing._8)
                }
            }
            .accessibilityElement(children: .combine)
        }
    }

    /// 지나가는 부스 번호를 가는 순서로 늘어놓는다 (빨간 점선 대신).
    private var passingRow: some View {
        ScrollView(.horizontal) {
            HStack(spacing: BeaverUI.Spacing._4) {
                ForEach(store.passingGames) { game in
                    Text(game.booth)
                        .beaverTypography(.caption2, scaling: .fixed)
                        .foregroundStyle(BeaverUI.ColorToken.Text.primary)
                        .padding(.horizontal, BeaverUI.Spacing._8)
                        .frame(height: 24)
                        .background(BeaverUI.ColorToken.Chip.filterBackground, in: .capsule)
                    Image(systemName: "chevron.forward")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundStyle(BeaverUI.ColorToken.primaryLight)
                }
                if let destination = store.destination {
                    Text(destination.booth)
                        .beaverTypography(.caption2.weight(.semibold), scaling: .fixed)
                        .foregroundStyle(BeaverUI.ColorToken.Text.primary)
                        .padding(.horizontal, BeaverUI.Spacing._8)
                        .frame(height: 24)
                        .background(BeaverUI.ColorToken.primaryLight, in: .capsule)
                }
            }
        }
        .scrollIndicators(.hidden)
        .scrollClipDisabled()
    }

    /// Hi-Fi: 「지금 계신 2전시관에서 가까운 부스를 모아봤어요.」
    @ViewBuilder
    private var nearbyTitle: some View {
        if let start = store.start {
            VStack(alignment: .leading, spacing: BeaverUI.Spacing._8) {
                Text("지금 계신 부스 \(start.booth) 근처의\n부스를 모아봤어요.")
                    .beaverTypography(.title2)
                    .foregroundStyle(BeaverUI.ColorToken.Text.primary)
                Text("가고 싶은 부스를 선택하면 길을 안내해드릴게요.")
                    .beaverTypography(.caption1)
                    .foregroundStyle(BeaverUI.ColorToken.Text.secondary)
                SegmentedToggle(options: BoothRoute.Direction.allCases, title: \.title,
                                selection: $store.direction)
                    .frame(width: 220)
                    .padding(.top, BeaverUI.Spacing._4)
            }
        }
    }

    // MARK: - 아래쪽

    @ViewBuilder
    private var footer: some View {
        switch store.phase {
        case .guiding:
            VStack(spacing: BeaverUI.Spacing._16) {
                Button {
                    store.send(.arrivedButtonTapped)
                } label: {
                    Label("부스에 도착했어요!", systemImage: "figure.walk")
                }
                .buttonStyle(.capsulePrimary)
                HStack(spacing: BeaverUI.Spacing._24) {
                    Button("출발 위치 다시 찍기") { store.send(.relocateButtonTapped) }
                    Button("홈으로 돌아가기") { store.send(.closeButtonTapped) }
                }
                .beaverTypography(.caption1)
                .underline()
                .foregroundStyle(BeaverUI.ColorToken.Text.secondary)
                // 글자 링크는 크기를 바꾸지 않고 눌린 동안만 어두워진다.
                .buttonStyle(PressScaleButtonStyle(pressedScale: 1))
            }
            .padding(.horizontal, BeaverUI.Spacing._16)
        case .nearby:
            VStack(spacing: BeaverUI.Spacing._16) {
                recommendationCards
                Button("홈으로 돌아가기") { store.send(.closeButtonTapped) }
                    .buttonStyle(.capsulePrimary)
                    .padding(.horizontal, BeaverUI.Spacing._16)
            }
        case .locating:
            EmptyView()
        }
    }

    /// 출발에서 고른 방향으로 만나는 부스 카드. 누르면 그 부스로 길을 안내한다.
    private var recommendationCards: some View {
        ScrollView(.horizontal) {
            LazyHStack(spacing: BeaverUI.Spacing._8) {
                ForEach(store.recommendations) { game in
                    Button {
                        store.send(.recommendationTapped(game),
                                   animation: Motion.resolved(Motion.swap, reduceMotion: reduceMotion))
                    } label: {
                        BoothBannerCard(game: game, status: store.visitLog.isVisited(game) ? "방문함" : nil)
                            .frame(width: 278)
                    }
                    // 넓은 카드는 조금만 줄인다.
                    .buttonStyle(PressScaleButtonStyle(pressedScale: 0.98))
                    .accessibilityHint("이 부스로 길을 안내합니다")
                }
            }
            .scrollTargetLayout()
            .padding(.horizontal, BeaverUI.Spacing._16)
        }
        .scrollIndicators(.hidden)
        .scrollTargetBehavior(.viewAligned)
        .frame(height: 120)
        .id(store.direction)
        .transition(.swapFade)
    }

    /// 지도 확대 · 축소 (지도 홈과 같은 모양).
    private var zoomControl: some View {
        VStack(spacing: 0) {
            zoomButton(systemImage: "plus", label: "확대", scale: 2)
            Rectangle()
                .fill(BeaverUI.ColorToken.Text.primary.opacity(0.25))
                .frame(width: 28, height: 1)
            zoomButton(systemImage: "minus", label: "축소", scale: 0.5)
        }
        .glassEffect(.regular.interactive(), in: .rect(cornerRadius: 12))
        .sensoryFeedback(.impact(weight: .light), trigger: zoomRequest)
    }

    private func zoomButton(systemImage: String, label: String, scale: Double) -> some View {
        Button {
            zoomRequest = IndoorMapZoomRequest(id: zoomRequest.id + 1, scale: scale)
        } label: {
            Image(systemName: systemImage)
                .font(.system(size: 14, weight: .regular))
                .foregroundStyle(BeaverUI.ColorToken.neutralPrimary)
                .frame(width: 49, height: 34)
                .contentShape(.rect)
        }
        .buttonStyle(GlassContentButtonStyle())
        .accessibilityLabel(label)
    }
}
