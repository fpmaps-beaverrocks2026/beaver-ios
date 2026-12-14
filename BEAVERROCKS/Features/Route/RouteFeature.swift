import ComposableArchitecture
import Foundation
import IndoorMapComponents

/// 길안내 (Hi-Fi 「부스 길찾기 제공」 · 「길찾기_촬영」 · 「다음 탐색 리스트 제공」).
///
/// - 지도 시트나 부스 상세에서 찾아가기를 누르면 먼저 출발 위치를 정한다. 기본은 카메라로 지금 계신 부스 간판을 찍는 것이고,
///   로비처럼 부스가 없는 곳을 위해 「직접 고를래요」로 목록에서 고를 수도 있다. 출발이 정해지면 길을 안내한다.
/// - 출발과 도착이 같으면 그 부스에서 가까운 부스를 시계 · 반시계 방향 순서로 추천한다.
///   하나를 고르면 그 부스로 길을 안내한다.
/// - 「부스에 도착했어요!」를 누르면 방문으로 기록하고, 부모가 그 부스 상세(내 평론)를 연다.
@Reducer
struct RouteFeature {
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
        /// 도착 부스. 추천에서 고르기 전이면 nil.
        var destination: CatalogGame?
        /// 출발과 도착이 모두 정해졌을 때의 탐색 결과.
        var routing: BoothRoutingResult?
        /// 추천 방향.
        var direction = BoothRoute.Direction.clockwise
        /// 출발 위치를 찍는 카메라.
        @Presents var locate: ScanFeature.State?
        /// 「직접 고를래요」 목록이 떠 있는지.
        var isStartPickerPresented = false
        /// 방문 기록 (추천에서 이미 간 부스를 뒤로 미루고, 도착을 기록한다).
        @Shared(.visitLog) var visitLog

        /// 도착할 부스로 시작한다. 출발 위치를 찍는 카메라부터 연다.
        init(destination: CatalogGame) {
            self.destination = destination
            self.locate = ScanFeature.State(purpose: .routeStart)
        }

        /// 출발 부스로 시작한다. 가까운 부스를 추천한다.
        init(start: CatalogGame) {
            self.start = start
        }

        var phase: Phase {
            if start == nil { return .locating }
            return destination == nil ? .nearby : .guiding
        }

        var routeCoordinates: [IndoorMapCoordinate]? {
            guard case let .graph(coordinates, _, _) = routing else { return nil }
            return coordinates
        }

        /// 지나가는 부스 (가는 순서).
        var passingGames: [CatalogGame] {
            if case let .graph(_, games, _) = routing { return games }
            guard case .fallback = routing, let start, let destination else { return [] }
            let path = BoothRoute.path(from: start.no, to: destination.no, boothNumbers: Self.boothNumbers)
            return path.passing.compactMap { Catalog.bundled.games.booth($0) }
        }

        /// 번호순 경로를 그릴 때는 홀 사이를 한 번만 건너도록 경유 부스를 모은다.
        var mapWaypointUnitIDs: [UUID] {
            let passing = passingGames
            if case .graph = routing { return passing.compactMap(\.mapUnitID) }
            guard let startHall = start?.eventBooth?.hall,
                  let destinationHall = destination?.eventBooth?.hall else {
                return passing.compactMap(\.mapUnitID)
            }
            let halls = startHall == destinationHall ? [startHall] : [startHall, destinationHall]
            return halls.flatMap { hall in
                passing.filter { $0.eventBooth?.hall == hall }.compactMap(\.mapUnitID)
            }
        }

        /// 출발에서 고른 방향으로 만나는 부스 추천. 아직 안 간 부스를 먼저, 간 부스는 뒤에 둔다.
        var recommendations: [CatalogGame] {
            guard let start else { return [] }
            let ordered = BoothRoute.nextBooths(from: start.no, direction: direction,
                                                boothNumbers: Self.boothNumbers, limit: Self.boothNumbers.count)
            let games = ordered.compactMap { Catalog.bundled.games.booth($0) }
            let fresh = games.filter { !visitLog.isVisited($0) }
            let visited = games.filter { visitLog.isVisited($0) }
            return Array((fresh + visited).prefix(10))
        }

        static let boothNumbers = Catalog.bundled.games.map(\.no)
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
                setStart(game, in: &state)
                return .none

            // 간판으로 찾은 부스(「여기서 출발」)를 출발로 쓴다. 방문 기록은 스캔이 남긴다.
            case let .locate(.presented(.delegate(.startLocated(game)))):
                setStart(game, in: &state)
                return .none

            case .locate(.presented(.delegate(.homeRequested))):
                return .send(.delegate(.close))

            // 출발을 정하지 않고 카메라를 닫으면 길안내도 닫는다.
            case .locate(.dismiss):
                return state.start == nil ? .send(.delegate(.close)) : .none

            case .locate:
                return .none

            case .relocateButtonTapped:
                state.locate = ScanFeature.State(purpose: .routeStart)
                return .none

            case let .recommendationTapped(game):
                state.destination = game
                updateRouting(in: &state)
                return .none

            case .arrivedButtonTapped:
                guard let destination = state.destination else { return .none }
                let now = now
                state.$visitLog.withLock { _ = $0.markVisited(destination, at: now) }
                return .send(.delegate(.arrived(destination)))

            case .closeButtonTapped:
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
    private func setStart(_ game: CatalogGame, in state: inout State) {
        state.locate = nil
        state.start = game
        if state.destination == game { state.destination = nil }
        updateRouting(in: &state)
    }

    private func updateRouting(in state: inout State) {
        guard let start = state.start, let destination = state.destination else {
            state.routing = nil
            return
        }
        state.routing = boothRouting.route(start, destination)
    }
}
