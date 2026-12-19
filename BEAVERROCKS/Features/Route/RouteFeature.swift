import ComposableArchitecture
import Foundation
import IndoorMapComponents

/// 길안내 (Hi-Fi 「부스 길찾기 제공」 · 「길찾기_촬영」 · 「다음 탐색 리스트 제공」).
///
/// - 지도 시트나 부스 상세에서 찾아가기를 누르면 먼저 출발 위치를 정한다. 기본은 카메라로 지금 계신 부스 간판을 찍는 것이고,
///   로비처럼 부스가 없는 곳을 위해 「직접 고를래요」로 목록에서 고를 수도 있다. 출발이 정해지면 길을 안내한다.
/// - 출발과 도착이 같으면 같은 전시관에서 흐름 경로 비용이 낮은 부스를 추천한다.
///   하나를 고르면 그 부스로 길을 안내한다.
/// - 「부스에 도착했어요!」를 누르면 방문으로 기록하고, 부모가 그 부스 상세(내 평론)를 연다.
@Reducer
struct RouteFeature {
    /// 길찾기를 시작한 곳. 출발 위치를 찍는 카메라의 안내 문구가 달라진다.
    nonisolated enum Entry: Equatable, Sendable {
        /// 부스 상세의 길찾기.
        case boothDetail
        /// 지도 바텀시트의 「이 부스 찾아가기」.
        case mapSheet
    }

    /// 화면 단계.
    nonisolated enum Phase: Equatable, Sendable {
        /// 출발 위치를 정하는 중 (카메라 또는 목록).
        case locating
        /// 출발에서 가까운 부스 추천.
        case nearby
        /// 출발에서 도착까지 안내 중.
        case guiding
    }

    @ObservableState
    struct State: Equatable {
        /// 출발 부스. 아직 정하지 않았으면 nil.
        var start: CatalogGame?
        var startType = AnalyticsEvent.RouteStart.other
        /// 도착 부스. 추천에서 고르기 전이면 nil.
        var destination: CatalogGame?
        /// 길찾기를 시작한 곳. 출발 위치를 다시 찍을 때도 같은 안내를 쓴다.
        /// 출발 부스로 시작했으면 기본 안내(부스 상세와 같은 문구)를 쓴다.
        var entry = Entry.boothDetail
        /// 출발과 도착이 모두 정해졌을 때의 탐색 결과.
        var routing: BoothRoutingResult?
        /// 흐름 비용 순으로 정렬한 근처 부스. 방문한 부스는 뒤에 둔다.
        var recommendations: [CatalogGame] = []
        /// 출발 위치를 찍는 카메라.
        @Presents var locate: ScanFeature.State?
        /// 「직접 고를래요」 목록이 떠 있는지.
        var isStartPickerPresented = false
        /// 방문 기록 (추천에서 이미 간 부스를 뒤로 미루고, 도착을 기록한다).
        @Shared(.visitLog) var visitLog

        /// 도착할 부스로 시작한다. 출발 위치를 찍는 카메라부터 연다.
        init(destination: CatalogGame, entry: Entry) {
            self.destination = destination
            self.entry = entry
            self.locate = ScanFeature.State(purpose: .routeStart(entry))
        }

        /// 출발 부스로 시작한다. 가까운 부스를 추천한다.
        init(start: CatalogGame) {
            @Dependency(\.boothRoutingClient) var boothRouting
            self.start = start
            setRecommendations(boothRouting.nearbyBooths(start))
        }

        var phase: Phase {
            if start == nil { return .locating }
            return destination == nil ? .nearby : .guiding
        }

        func endEvent(_ outcome: AnalyticsEvent.RouteEnd) -> AnalyticsEvent? {
            guard phase == .guiding, let destination else { return nil }
            return .routeEnd(boothCode: destination.displayBooth, startType: startType, outcome: outcome)
        }

        var routeCoordinates: [IndoorMapCoordinate]? {
            guard case let .graph(coordinates, _) = routing else { return nil }
            return coordinates
        }

        fileprivate mutating func setRecommendations(_ games: [CatalogGame]) {
            let fresh = games.filter { !visitLog.isVisited($0) }
            let visited = games.filter { visitLog.isVisited($0) }
            recommendations = Array((fresh + visited).prefix(10))
        }
    }

    enum Action: BindableAction {
        case binding(BindingAction<State>)
        /// 카메라 위 「직접 고를래요」.
        case pickStartManuallyButtonTapped
        /// 목록에서 출발 부스를 골랐을 때.
        case startPicked(CatalogGame)
        /// 안내 중 「출발 위치 다시 찍기」.
        case relocateButtonTapped
        /// 추천 카드를 골랐을 때.
        case recommendationTapped(CatalogGame)
        /// 「부스에 도착했어요!」.
        case arrivedButtonTapped
        /// 「홈으로 돌아가기」, 뒤로 가기.
        case closeButtonTapped
        case locate(PresentationAction<ScanFeature.Action>)
        case delegate(Delegate)

        @CasePathable
        enum Delegate: Equatable {
            /// 길안내를 닫는다.
            case close
            /// 도착했다. 이 부스 상세를 연다.
            case arrived(CatalogGame)
        }
    }

    @Dependency(\.date.now) var now
    @Dependency(\.boothRoutingClient) var boothRouting
    @Dependency(\.analytics) private var analytics

    var body: some Reducer<State, Action> {
        BindingReducer()
        Reduce { state, action in
            switch action {
            case .binding:
                return .none

            case .pickStartManuallyButtonTapped:
                state.isStartPickerPresented = true
                return .none

            case let .startPicked(game):
                state.isStartPickerPresented = false
                setStart(game, type: .list, in: &state)
                return .none

            // 간판으로 찾은 부스(「여기서 출발」)를 출발로 쓴다. 방문 기록은 스캔이 남긴다.
            case let .locate(.presented(.delegate(.startLocated(game)))):
                setStart(game, type: .scan, in: &state)
                return .none

            case let .locate(.presented(.delegate(.startPickedFromList(game)))):
                setStart(game, type: .list, in: &state)
                return .none

            case .locate(.presented(.delegate(.homeRequested))):
                logScanClose(state)
                if let event = state.endEvent(.closed) { analytics.log(event) }
                return .send(.delegate(.close))

            // 출발을 정하지 않고 카메라를 닫으면 길안내도 닫는다.
            case .locate(.dismiss):
                logScanClose(state)
                return state.start == nil ? .send(.delegate(.close)) : .none

            case .locate:
                return .none

            case .relocateButtonTapped:
                state.locate = ScanFeature.State(purpose: .routeStart(state.entry))
                return .none

            case let .recommendationTapped(game):
                let previous = state
                state.destination = game
                updateRouting(in: &state)
                logRouteChange(from: previous, to: state)
                return .none

            case .arrivedButtonTapped:
                guard let destination = state.destination else { return .none }
                let now = now
                if !destination.isPartnerBooth {
                    state.$visitLog.withLock { _ = $0.markVisited(destination, at: now) }
                }
                if let event = state.endEvent(.arrived) { analytics.log(event) }
                return .send(.delegate(.arrived(destination)))

            case .closeButtonTapped:
                if let event = state.endEvent(.closed) { analytics.log(event) }
                return .send(.delegate(.close))

            case .delegate:
                return .none
            }
        }
        .ifLet(\.$locate, action: \.locate) {
            ScanFeature()
        }
    }

    /// 출발 부스를 정하고 카메라를 닫는다. 도착과 같은 부스면 이미 도착한 것으로 보고 추천으로 넘어간다.
    private func setStart(_ game: CatalogGame, type: AnalyticsEvent.RouteStart, in state: inout State) {
        let previous = state
        state.locate = nil
        state.start = game
        state.startType = type
        if state.destination == game { state.destination = nil }
        state.setRecommendations(state.destination == nil ? boothRouting.nearbyBooths(game) : [])
        updateRouting(in: &state)
        logRouteChange(from: previous, to: state)
    }

    private func logScanClose(_ state: State) {
        if let locate = state.locate, locate.isOnScreen, !locate.didFindBooth {
            analytics.log(.scanClose)
        }
    }

    private func logRouteChange(from previous: State, to current: State) {
        guard previous.start?.no != current.start?.no || previous.destination?.no != current.destination?.no
                || previous.startType != current.startType else { return }
        if let event = previous.endEvent(.relocated) { analytics.log(event) }
        if current.phase == .guiding, let destination = current.destination {
            analytics.log(.routeStart(boothCode: destination.displayBooth, startType: current.startType))
        }
    }

    private func updateRouting(in state: inout State) {
        guard let start = state.start, let destination = state.destination else {
            state.routing = nil
            return
        }
        state.routing = boothRouting.route(start, destination)
    }
}
