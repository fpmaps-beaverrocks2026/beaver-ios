import ComposableArchitecture
import Foundation
import IndoorMapComponents

/// 지도 홈. SETEC 실내 지도 위에 검색창이 떠 있다.
///
/// 검색창을 누르면 검색 화면(`SearchFeature`)을 덮어 열고, 결과 카드를 누르면 부스 상세를 연다.
/// 고른 부스는 지도에서 강조한다. 다른 탭에서 「지도에서 이 부스 보기」를 고를 때도 같은 방법으로 보여준다.
/// 아래쪽 선택 카드에서 부스 상세를 열어도 방문으로 기록하지 않는다.
/// 아래쪽 시트에서 부스(장르로 거르기)와 편의시설을 둘러본다.
/// 부스 상세와 시트 카드의 찾아가기 버튼은 그 부스까지 길안내를 연다.
@Reducer
struct MapHomeFeature {
    /// 아래쪽 시트의 구분.
    nonisolated enum SheetTab: CaseIterable, Hashable, Sendable {
        case booths, facilities

        var title: String {
            switch self {
            case .booths: "부스"
            case .facilities: "편의시설"
            }
        }
    }

    /// 부스 목록 필터. 전체, 파트너 부스 또는 장르 하나.
    nonisolated enum BoothFilter: Hashable, Sendable {
        case all
        /// P · S · O 번호의 파트너 부스.
        case partner
        case genre(String)

        var title: String {
            switch self {
            case .all: "전체"
            case .partner: PartnerBooth.categoryTitle
            case let .genre(genre): genre
            }
        }

        /// 칩으로 보여줄 필터: 전체 + 파트너 부스 + 부스가 많은 장르 순 6개.
        static let options: [BoothFilter] = {
            let counts = Catalog.bundled.games.flatMap(\.genres).reduce(into: [String: Int]()) { $0[$1, default: 0] += 1 }
            let genres = counts.sorted { ($0.value, $1.key) > ($1.value, $0.key) }.prefix(6).map(\.key)
            return [.all, .partner] + genres.map(BoothFilter.genre)
        }()

        /// 이 필터에 맞는 부스. 전체에는 게임 부스 다음에 파트너 부스가 온다.
        func games(in games: [CatalogGame] = Catalog.reviewableGames) -> [CatalogGame] {
            switch self {
            case .all: games
            case .partner: games.filter(\.isPartnerBooth)
            case let .genre(genre): games.filter { $0.genres.contains(genre) }
            }
        }
    }

    /// 부스 목록 정렬 (칩 앞 정렬 버튼).
    nonisolated enum BoothSort: CaseIterable, Hashable, Sendable {
        case boothNumber, title

        var title: String {
            switch self {
            case .boothNumber: "부스 번호순"
            case .title: "이름순"
            }
        }
    }

    @ObservableState
    struct State: Equatable {
        /// 지도 위를 덮은 검색 화면.
        @Presents var search: SearchFeature.State?
        /// 지도에서 강조하고 아래쪽 선택 카드에 보여주는 부스.
        var selectedMapBooth: EventBooth?
        var selectedArea: SetecMapArea?
        var selectedHall = SetecExhibitionHall.first
        /// 같은 부스를 다시 고를 때도 지도 카메라를 옮기기 위한 요청 번호.
        var focusRevision = 0
        /// 부스 상세.
        @Presents var detail: GameDetailFeature.State?
        /// 길안내.
        @Presents var route: RouteFeature.State?
        /// 방문 기록 (검색 결과의 방문 표시).
        @Shared(.visitLog) var visitLog
        /// 아래쪽 시트에서 고른 구분.
        var sheetTab = SheetTab.booths
        /// 부스 목록 필터.
        var boothFilter = BoothFilter.all
        /// 부스 목록 정렬.
        var boothSort = BoothSort.boothNumber
        /// 편의시설 필터.
        var facilityFilter = MapFacility.Category.all

        /// 시트의 부스 목록 (필터 적용).
        var filteredGames: [CatalogGame] {
            let games = boothFilter.games()
            switch boothSort {
            case .boothNumber: return games.sorted { $0.no < $1.no }
            case .title: return games.sorted { $0.titleKo.localizedStandardCompare($1.titleKo) == .orderedAscending }
            }
        }

        var focusedUnitID: UUID? { selectedMapBooth?.unitID ?? selectedArea?.unitID }
    }

    enum Action: BindableAction {
        case binding(BindingAction<State>)
        /// 지도 위 검색창을 눌렀을 때. 검색 화면을 연다.
        case searchBarTapped
        /// 검색 화면을 열면서 음성 입력을 시작한다.
        case searchMicrophoneTapped
        /// 부모가 보낸다: 이 부스를 지도에서 보여준다.
        case showBooth(CatalogGame)
        /// 시트의 부스 카드를 눌렀을 때. 부스 상세를 연다.
        case boothCardTapped(CatalogGame)
        case mapBoothTapped(String)
        case mapAreaTapped(SetecMapArea)
        /// 빈 지도를 누르면 선택 카드와 강조 표시를 닫는다.
        case mapEmptySpaceTapped
        case mapBoothSheetClosed
        case mapAreaSheetClosed
        case exhibitionHallTapped(SetecExhibitionHall)
        /// 시트 부스 카드의 「이 부스 찾아가기」. 그 부스가 도착지다.
        case findBoothButtonTapped(CatalogGame)
        /// 다른 탭의 부스 상세에서 「찾아가기」를 눌렀을 때. 상세에서 연 것과 같은 안내로 출발 위치 카메라를 연다.
        case boothDetailRouteRequested(CatalogGame)
        case detail(PresentationAction<GameDetailFeature.Action>)
        case search(PresentationAction<SearchFeature.Action>)
        case route(PresentationAction<RouteFeature.Action>)
    }

    @Dependency(\.analytics) private var analytics

    var body: some Reducer<State, Action> {
        BindingReducer()
            .onChange(of: \.sheetTab) { _, tab in
                Reduce { _, _ in
                    analytics.log(.mapFilterSelect(.category, value: tab == .booths ? "booths" : "facilities"))
                    return .none
                }
            }
            .onChange(of: \.boothFilter) { _, filter in
                Reduce { _, _ in
                    analytics.log(.mapFilterSelect(.genre, value: filter == .all ? "all" : filter.title))
                    return .none
                }
            }
            .onChange(of: \.facilityFilter) { _, filter in
                Reduce { _, _ in
                    let value = switch filter {
                    case .all: "all"
                    case .toilet: "toilet"
                    case .infoDesk: "info_desk"
                    case .rewardZone: "reward_zone"
                    }
                    analytics.log(.mapFilterSelect(.facility, value: value))
                    return .none
                }
            }
        Reduce { state, action in
            switch action {
            case .binding:
                return .none

            case .searchBarTapped:
                state.search = SearchFeature.State()
                return .none

            case .searchMicrophoneTapped:
                guard state.search == nil else { return .none }
                var search = SearchFeature.State()
                search.isFocused = false
                state.search = search
                return .send(.search(.presented(.microphoneTapped)))

            case .search(.presented(.delegate(.close))):
                state.search = nil
                return .none

            // 검색 화면은 남겨 두고 그 위에 상세를 연다. 상세에서 돌아오면 결과가 그대로 있다.
            case let .search(.presented(.delegate(.openBooth(game)))):
                openBooth(game, source: .search, in: &state)
                return .none

            case .search:
                return .none

            case let .showBooth(game):
                focus(game, in: &state)
                return .none

            case let .boothCardTapped(game):
                if state.selectedMapBooth != nil, state.detail?.game == game { return .none }
                openBooth(game, source: state.selectedMapBooth == nil ? .list : .map, in: &state)
                return .none

            case let .mapBoothTapped(code):
                guard let booth = EventBooth.byCode[code] else { return .none }
                select(booth, in: &state)
                return .none

            case let .mapAreaTapped(area):
                state.selectedMapBooth = nil
                state.selectedArea = area
                return .none

            case .mapEmptySpaceTapped:
                select(nil, in: &state)
                return .none

            case .mapBoothSheetClosed:
                state.selectedMapBooth = nil
                return .none

            case .mapAreaSheetClosed:
                state.selectedArea = nil
                return .none

            case let .exhibitionHallTapped(hall):
                select(nil, in: &state)
                state.selectedHall = hall
                return .none

            // 상세 또는 시트에서 부스를 고르면 출발 위치를 찍는 카메라를 연다.
            case let .detail(.presented(.delegate(.showOnMapRequested(game)))),
                 let .boothDetailRouteRequested(game):
                state.detail = nil
                focus(game, in: &state)
                state.route = RouteFeature.State(destination: game, entry: .boothDetail)
                return .none

            case let .findBoothButtonTapped(game):
                state.detail = nil
                focus(game, in: &state)
                state.route = RouteFeature.State(destination: game, entry: .mapSheet)
                return .none

            case .route(.presented(.delegate(.close))):
                state.route = nil
                return .none

            // 도착하면 길안내를 닫고 그 부스 상세의 내 평론을 연다 (Hi-Fi 「도착 완료 눌렀을 경우」).
            case let .route(.presented(.delegate(.arrived(game)))):
                state.route = nil
                focus(game, in: &state)
                openBooth(game, source: .route, in: &state)
                state.detail?.selectedTab = .myReview
                return .none

            case .route(.dismiss):
                if let event = state.route?.endEvent(.closed) { analytics.log(event) }
                return .none

            case .route:
                return .none

            case .detail:
                return .none
            }
        }
        .ifLet(\.$detail, action: \.detail) {
            GameDetailFeature()
        }
        .ifLet(\.$search, action: \.search) {
            SearchFeature()
        }
        .ifLet(\.$route, action: \.route) {
            RouteFeature()
        }
    }

    private func openBooth(_ game: CatalogGame, source: AnalyticsEvent.BoothSource, in state: inout State) {
        state.detail = GameDetailFeature.State(game: game)
        analytics.log(.boothView(game, source: source))
    }

    private func select(_ booth: EventBooth?, in state: inout State) {
        state.selectedArea = nil
        state.selectedMapBooth = booth
        if let booth { state.selectedHall = booth.hall }
    }

    /// 검색을 닫고 배정된 부스를 선택한 뒤 그곳으로 카메라를 옮긴다.
    private func focus(_ game: CatalogGame, in state: inout State) {
        state.search = nil
        let booth = game.eventBooth
        select(booth, in: &state)
        if booth != nil { state.focusRevision &+= 1 }
    }
}
