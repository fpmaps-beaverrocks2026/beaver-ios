import BeaverDesignSystem
import ComposableArchitecture
import IndoorMapComponents
import SwiftUI

struct RouteView: View {
    @Bindable var store: StoreOf<RouteFeature>
    @State private var zoomRequest = IndoorMapZoomRequest.none
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Group {
            if let scanStore = store.scope(state: \.locate, action: \.locate.presented) {
                ScanView(store: scanStore, routeDestination: store.destination,
                         onPickStartManually: { store.send(.pickStartManuallyButtonTapped) })
                    .sheet(isPresented: $store.isStartPickerPresented) {
                        GameSearchView(games: Catalog.bundled.games,
                                       isVisited: { store.visitLog.isVisited($0) },
                                       onSelect: { store.send(.startPicked($0)) })
                    }
            } else {
                directions
                    .analyticsScreen(store.phase == .locating ? nil : .route)
            }
        }
        .background(BeaverUI.ColorToken.Surface.background)
        .motion(Motion.swap, value: store.locate == nil)
        .sensoryFeedback(.success, trigger: store.start?.no) { old, new in old == nil && new != nil }
    }

    private var directions: some View {
        GeometryReader { geometry in
            let insets = geometry.safeAreaInsets
            SetecIndoorMapView(
                viewportInsets: .init(top: insets.top + 188, left: 0,
                                      bottom: insets.bottom + (store.phase == .nearby ? 176 : 96), right: 0),
                zoomRequest: zoomRequest,
                booths: EventBooth.mapBooths,
                exhibitionHall: startHall ?? destinationHall,
                orientationHall: .first,
                route: mapRoute
            )
            .overlay(alignment: .top) {
                header
                    .padding(.horizontal, BeaverUI.Spacing._16)
                    .padding(.top, insets.top)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(alignment: .top) {
                        LinearGradient(colors: [BeaverUI.ColorToken.Surface.card, .clear],
                                       startPoint: .top, endPoint: .bottom)
                            .frame(height: insets.top + 144)
                            .allowsHitTesting(false)
                    }
            }
            .overlay(alignment: .bottom) {
                footer
                    .padding(.bottom, insets.bottom + 14)
                    .background(alignment: .bottom) {
                        LinearGradient(colors: [.clear, BeaverUI.ColorToken.Surface.card],
                                       startPoint: .top, endPoint: .bottom)
                            .frame(height: store.phase == .nearby ? 112 : 193)
                            .allowsHitTesting(false)
                    }
            }
            .ignoresSafeArea(.container, edges: .vertical)
        }
        .motion(Motion.swap, value: store.phase)
    }

    private var startHall: SetecExhibitionHall? { store.start?.eventBooth?.hall }
    private var destinationHall: SetecExhibitionHall? { store.destination?.eventBooth?.hall }

    private var mapRoute: IndoorMapRoute? {
        guard let start = store.start else { return nil }
        let showsCurrentLocation = store.phase != .guiding
        return IndoorMapRoute(
            startUnitID: start.mapUnitID,
            destinationUnitID: store.destination?.mapUnitID,
            polyline: store.routeCoordinates,
            startLabel: showsCurrentLocation ? "현재" : "출발",
            lineColor: UIColor(BeaverUI.ColorToken.primaryLight),
            startColor: UIColor(BeaverUI.ColorToken.Pin.startBackgroundFill),
            destinationColor: UIColor(BeaverUI.ColorToken.Pin.endBackgroundFill),
            startStrokeColor: UIColor(BeaverUI.ColorToken.Pin.startStroke),
            destinationStrokeColor: UIColor(BeaverUI.ColorToken.Pin.endStroke),
            pinTextColor: UIColor(BeaverUI.ColorToken.Pin.text),
            showsCurrentLocation: showsCurrentLocation
        )
    }

    @ViewBuilder
    private var header: some View {
        switch store.phase {
        case .guiding:
            VStack(alignment: .leading, spacing: BeaverUI.Spacing._24) {
                navigationBar
                VStack(alignment: .leading, spacing: BeaverUI.Spacing._4) {
                    Text(guidingInstruction)
                        .beaverTypography(.title2)
                        .foregroundStyle(BeaverUI.ColorToken.neutralPrimary)
                    Text(guidingHint)
                        .beaverTypography(.body1)
                        .foregroundStyle(BeaverUI.ColorToken.neutralTertiary)
                }
                .accessibilityElement(children: .combine)
                MapHallChip(title: startHall.map { "현재 \($0.rawValue)전시관" } ?? "출발 위치")
                    .contextMenu {
                        Button("출발 위치 다시 찍기", systemImage: "camera") { store.send(.relocateButtonTapped) }
                    }
                    .accessibilityAction(named: Text("출발 위치 다시 찍기")) { store.send(.relocateButtonTapped) }
            }
        case .nearby:
            VStack(alignment: .leading, spacing: BeaverUI.Spacing._24) {
                VStack(alignment: .leading, spacing: BeaverUI.Spacing._8) {
                    Text(startHall.map { "지금 계신 \($0.rawValue)전시관에서\n가까운 부스를 모아봤어요." }
                         ?? "지금 계신 곳에서\n가까운 부스를 모아봤어요.")
                        .beaverTypography(.title2)
                        .foregroundStyle(BeaverUI.ColorToken.neutralPrimary)
                    Text("가고 싶은 부스를 선택하면 길을 안내해드릴게요.")
                        .beaverTypography(.body1)
                        .foregroundStyle(BeaverUI.ColorToken.neutralTertiary)
                }
                .accessibilityElement(children: .combine)
                MapHallChip(title: startHall.map { "현재 위치 • \($0.rawValue)전시관" } ?? "현재 위치")
            }
            .padding(.top, BeaverUI.Spacing._24)
        case .locating:
            EmptyView()
        }
    }

    private var navigationBar: some View {
        ZStack(alignment: .leading) {
            if let destination = store.destination {
                HStack(spacing: BeaverUI.Spacing._4) {
                    Text(destination.titleKo)
                        .lineLimit(1)
                    Text("찾아가는중")
                        .fixedSize(horizontal: true, vertical: false)
                }
                .font(.system(size: 17, weight: .semibold))
                .tracking(-0.34)
                .foregroundStyle(BeaverUI.ColorToken.neutralPrimary)
                .padding(.horizontal, 56)
                .frame(maxWidth: .infinity)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(destination.titleKo) 찾아가는중")
            }
            BeaverUI.GlassIconButton("뒤로 가기", systemImage: "chevron.backward", symbolSize: 17) {
                store.send(.closeButtonTapped)
            }
        }
        .padding(.top, 2)
    }

    private var guidingInstruction: String {
        if let startHall, let destinationHall {
            if startHall != destinationHall {
                return "\(startHall.rawValue)전시관 → \(destinationHall.rawValue)전시관으로 이동이 필요해요"
            }
            return "\(startHall.rawValue)전시관 안에서 이동해요"
        }
        return "\(store.destination?.displayBooth ?? "") 부스로 이동해요"
    }

    private var guidingHint: String {
        if store.start?.mapUnitID != nil && store.destination?.mapUnitID != nil {
            return "빨간점을 따라 가보세요"
        }
        return "지도에서 부스 위치를 확인할 수 없어요"
    }

    @ViewBuilder
    private var footer: some View {
        switch store.phase {
        case .guiding:
            VStack(alignment: .leading, spacing: 0) {
                MapZoomButtons(request: $zoomRequest)
                    .padding(.bottom, 34)
                Button {
                    store.send(.arrivedButtonTapped)
                } label: {
                    HStack(spacing: BeaverUI.Spacing._8) {
                        Image(systemName: "figure.walk")
                            .resizable()
                            .scaledToFit()
                            .frame(width: 14, height: 22)
                            .accessibilityHidden(true)
                        Text("부스에 도착했어요!")
                    }
                }
                .buttonStyle(RoutePrimaryButtonStyle())
                BeaverUI.UnderlinedButton("홈으로 돌아가기") { store.send(.closeButtonTapped) }
                    .foregroundStyle(BeaverUI.ColorToken.Text.onOverlay, BeaverUI.ColorPrimitive.Grayscale._300)
                    .padding(.top, BeaverUI.Spacing._4)
                    .frame(maxWidth: .infinity)
            }
            .padding(.horizontal, BeaverUI.Spacing._16)
        case .nearby:
            VStack(spacing: BeaverUI.Spacing._16) {
                recommendationCards
                Button("홈으로 돌아가기") { store.send(.closeButtonTapped) }
                    .buttonStyle(RoutePrimaryButtonStyle())
                    .padding(.horizontal, BeaverUI.Spacing._16)
            }
        case .locating:
            EmptyView()
        }
    }

    private var recommendationCards: some View {
        ScrollView(.horizontal) {
            LazyHStack(spacing: BeaverUI.Spacing._8) {
                ForEach(store.recommendations) { game in
                    BoothBannerCard(game: game, status: store.visitLog.isVisited(game) ? "방문함" : nil) {
                        BoothCardActionLabel(kind: .startHere)
                            .allowsHitTesting(false)
                            .accessibilityHidden(true)
                    }
                    .onTap(hint: "이 부스로 길을 안내합니다") {
                        store.send(.recommendationTapped(game),
                                   animation: Motion.resolved(Motion.swap, reduceMotion: reduceMotion))
                    }
                    .frame(width: 278)
                }
            }
            .scrollTargetLayout()
            .padding(.horizontal, BeaverUI.Spacing._16)
        }
        .scrollIndicators(.hidden)
        .scrollTargetBehavior(.viewAligned)
        .frame(height: 120)
        .transition(.swapFade)
    }
}

private struct RoutePrimaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .beaverTypography(.body2)
            .foregroundStyle(BeaverUI.ColorToken.Text.onOverlay)
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            .padding(.horizontal, BeaverUI.Spacing._12)
            .frame(maxWidth: .infinity, minHeight: CapsuleActionButtonStyle.height)
            .background(BeaverUI.ColorToken.Button.routePrimaryGradient, in: .capsule)
            .contentShape(.capsule)
            .modifier(PressableModifier(isPressed: configuration.isPressed, pressedScale: 0.97))
    }
}
