import ComposableArchitecture
import CoreGraphics
import Foundation
import Testing
@testable import BEAVERROCKS

/// `MapHomeFeature`: 검색 화면 열고 닫기, 부스 보여주기와 강조 끄기, 안내 카드로 상세 열기, 지도 공간 id 읽기.
@MainActor
@Suite("지도 홈")
struct MapHomeFeatureTests {
    let game = Catalog.bundled.games[0]

    @Test func 부스를_보여주면_키보드를_내리고_강조하며_닫기로_끈다() async {
        let store = TestStore(initialState: MapHomeFeature.State()) { MapHomeFeature() }
        await store.send(.showBooth(game)) {
            $0.focusedGame = game
            $0.focusRevision = 1
        }
        await store.send(.clearFocusButtonTapped) {
            $0.focusedGame = nil
        }
    }

    @Test func 공식_부스_배치를_찾고_유효한_카탈로그_지도_id를_우선한다() throws {
        var state = MapHomeFeature.State()
        let booth = try #require(EventBooth.byCode["B001"])
        state.focusedGame = game
        #expect(state.focusedUnitID == booth.unitID)

        let unit = UUID()
        var placed = game
        placed.unitId = unit.uuidString
        state.focusedGame = placed
        #expect(state.focusedUnitID == unit)

        placed.unitId = "잘못된 id"
        state.focusedGame = placed
        #expect(state.focusedUnitID == booth.unitID)
    }

    @Test func 지도에서_부스를_누르면_강조하고_시트에서_게임_상세를_연다() async throws {
        let booth = try #require(EventBooth.byCode["B001"])
        let recorder = AnalyticsRecorder()
        let store = TestStore(initialState: MapHomeFeature.State()) { MapHomeFeature() } withDependencies: {
            $0.analytics = recorder.client
        }
        await store.send(.mapBoothTapped("B001")) {
            $0.selectedMapBooth = booth
        }
        #expect(store.state.focusedUnitID == booth.unitID)
        #expect(booth.game == game)

        await store.send(.boothCardTapped(game)) {
            $0.detail = GameDetailFeature.State(game: game)
        }
        await store.send(.boothCardTapped(game))
        #expect(recorder.events == [.boothView(game, source: .map)])
        await store.send(.mapBoothSheetClosed) {
            $0.selectedMapBooth = nil
        }
        #expect(store.state.focusedUnitID == nil)
        #expect(!store.state.visitLog.isVisited(game))
    }

    @Test(arguments: [
        (CGSize(width: 0, height: -50), true),
        (CGSize(width: -40, height: -50), true),
        (CGSize(width: 41, height: -50), false),
        (CGSize(width: 0, height: -49), false),
        (CGSize(width: 0, height: 80), false),
        (CGSize(width: 100, height: 0), false),
    ])
    func 부스_시트는_충분히_위로_이동한_드래그만_상세로_처리한다(translation: CGSize, opensDetail: Bool) {
        #expect(MapBoothSelectionSheet.isDetailSwipe(translation) == opensDetail)
    }

    @Test func 지도_빈_곳을_누르면_선택_시트를_닫고_편의시설_탭으로_돌아간다() async throws {
        let booth = try #require(EventBooth.byCode["S003"])
        var state = MapHomeFeature.State()
        state.sheetTab = .facilities
        let store = TestStore(initialState: state) { MapHomeFeature() }

        await store.send(.mapBoothTapped(booth.code)) {
            $0.selectedMapBooth = booth
            $0.selectedHall = .second
        }
        await store.send(.mapEmptySpaceTapped) {
            $0.selectedMapBooth = nil
        }
        #expect(store.state.focusedUnitID == nil)
    }

    @Test func 지도_빈_곳을_누르면_다른_화면에서_표시한_부스_강조를_끈다() async {
        let store = TestStore(initialState: MapHomeFeature.State()) { MapHomeFeature() }
        await store.send(.showBooth(game)) {
            $0.focusedGame = game
            $0.focusRevision = 1
        }
        await store.send(.mapEmptySpaceTapped) {
            $0.focusedGame = nil
        }
        #expect(store.state.focusedUnitID == nil)
    }

    @Test func 선택된_부스가_없으면_지도_빈_곳을_눌러도_상태가_바뀌지_않는다() async {
        let store = TestStore(initialState: MapHomeFeature.State()) { MapHomeFeature() }
        await store.send(.mapEmptySpaceTapped)
    }

    @Test func 카탈로그에_없는_부스도_홀_전환_후_시트에서_볼_수_있다() async throws {
        let booth = try #require(EventBooth.byCode["S003"])
        let store = TestStore(initialState: MapHomeFeature.State()) { MapHomeFeature() }
        await store.send(.exhibitionHallTapped(.second)) {
            $0.selectedHall = .second
        }
        await store.send(.mapBoothTapped("S003")) {
            $0.selectedMapBooth = booth
        }
        #expect(store.state.focusedUnitID == booth.unitID)
        #expect(booth.title == "팀 테트라포드")
        #expect(booth.game == nil)
    }

    @Test func 배치도의_코드와_지도_공간을_중복_없이_카탈로그에_연결한다() {
        let booths = EventBooth.bundled
        #expect(booths.filter { $0.hall == .first }.count == 75)
        #expect(booths.filter { $0.hall == .second }.count == 46)
        #expect(Set(booths.map(\.code)).count == booths.count)
        #expect(Set(booths.map(\.unitID)).count == booths.count)
        #expect(booths.compactMap(\.game).count == 100)
        #expect(BoothSearch.games(matching: "B001", in: Catalog.bundled.games).first == game)
        #expect(BoothSearch.games(matching: "Y1", in: Catalog.bundled.games).first?.titleKo == "Castle Away")
    }

    @Test func 검색창을_누르면_검색_화면을_열고_결과_카드는_검색_위에_상세를_연다() async {
        let store = TestStore(initialState: MapHomeFeature.State()) { MapHomeFeature() }
        await store.send(.searchBarTapped) {
            $0.search = SearchFeature.State()
        }
        await store.send(\.search.resultTapped, game)
        await store.receive(\.search.delegate.openBooth) {
            $0.detail = GameDetailFeature.State(game: game)
        }
        #expect(store.state.search != nil)
        #expect(!store.state.visitLog.isVisited(game))
    }

    @Test func 검색_후보에서_상세를_열고_카메라로_길안내를_시작해_도착하면_내_평론을_연다() async throws {
        let destination = try #require(Catalog.bundled.games.booth(9))
        let start = game
        let now = Date(timeIntervalSince1970: 0)
        let recorder = AnalyticsRecorder()
        let store = TestStore(initialState: MapHomeFeature.State()) { MapHomeFeature() } withDependencies: {
            $0.date.now = now
            $0.analytics = recorder.client
            $0.cameraScanClient.setPaused = { _ in }
        }

        await store.send(.searchBarTapped) {
            $0.search = SearchFeature.State()
        }
        await store.send(\.search.binding, .set(\.query, destination.titleKo)) {
            $0.search?.query = destination.titleKo
        }
        #expect(store.state.search?.suggestions.contains(destination) == true)
        await store.send(\.search.suggestionTapped, destination) {
            $0.search?.isFocused = false
            $0.search?.$recentSearches.withLock { $0 = [destination.titleKo] }
        }
        await store.receive(\.search.delegate.openBooth) {
            $0.detail = GameDetailFeature.State(game: destination)
        }
        #expect(store.state.search?.phase == .suggestions)

        await store.send(\.detail.showOnMapButtonTapped)
        await store.receive(\.detail.delegate.showOnMapRequested) {
            $0.detail = nil
            $0.search = nil
            $0.focusedGame = destination
            $0.selectedHall = .second
            $0.focusRevision = 1
            $0.route = RouteFeature.State(destination: destination, entry: .boothDetail)
        }
        #expect(store.state.route?.phase == .locating)
        #expect(store.state.route?.locate?.purpose == .routeStart(.boothDetail))

        let sign = TrackedSign(game: start, box: CGRect(x: 0.1, y: 0.2, width: 0.5, height: 0.1))
        await store.send(\.route.locate.scanEvent, .frame(SignTracker.Update(signs: [sign]))) {
            $0.route?.locate?.phase = .scanning
            $0.route?.locate?.signs = [sign]
        }
        await store.send(\.route.locate.confirmBoothButtonTapped) {
            $0.route?.locate?.phase = .recognized(start)
            $0.route?.locate?.didFindBooth = true
            $0.$visitLog.withLock { _ = $0.markVisited(start, at: now) }
        }
        await store.receive(\.route.locate.delegate.startLocated) {
            $0.route?.locate = nil
            $0.route?.start = start
            $0.route?.startType = .scan
            $0.route?.routing = .fallback(.graphUnavailable)
        }
        #expect(store.state.route?.phase == .guiding)
        #expect(!store.state.visitLog.isVisited(destination))

        await store.send(\.route.arrivedButtonTapped) {
            $0.$visitLog.withLock { _ = $0.markVisited(destination, at: now) }
        }
        await store.receive(\.route.delegate.arrived) {
            $0.route = nil
            $0.focusRevision = 2
            var detail = GameDetailFeature.State(game: destination)
            detail.selectedTab = .myReview
            $0.detail = detail
        }
        #expect(store.state.visitLog.isVisited(destination))
        let position = try #require(BoothSearch.games(matching: destination.titleKo, in: Catalog.bundled.games).firstIndex(of: destination)) + 1
        #expect(recorder.events == [
            .searchSelect(boothCode: destination.displayBooth, position: position),
            .boothView(destination, source: .search),
            .scanSuccess(boothCode: start.displayBooth),
            .routeStart(boothCode: destination.displayBooth, startType: .scan),
            .routeEnd(boothCode: destination.displayBooth, startType: .scan, outcome: .arrived),
            .boothView(destination, source: .route),
        ])
    }

    @Test func 빈_검색창의_닫기는_검색_화면을_닫는다() async {
        var state = MapHomeFeature.State()
        state.search = SearchFeature.State()
        let store = TestStore(initialState: state) { MapHomeFeature() }
        await store.send(\.search.clearButtonTapped)
        await store.receive(\.search.delegate.close) {
            $0.search = nil
        }
    }

    @Test func 안내_카드를_누르면_상세를_열고_상세의_부스_찾아가기는_길안내를_연다() async {
        var state = MapHomeFeature.State()
        state.focusedGame = game
        let store = TestStore(initialState: state) { MapHomeFeature() }
        await store.send(.focusCardTapped) {
            $0.detail = GameDetailFeature.State(game: game)
        }
        await store.send(\.detail.showOnMapButtonTapped)
        await store.receive(\.detail.delegate.showOnMapRequested) {
            $0.detail = nil
            $0.focusRevision = 1
            $0.route = RouteFeature.State(destination: game, entry: .boothDetail)
        }
        #expect(!store.state.visitLog.isVisited(game))
    }

    @Test func 다른_탭에서_부스를_보여줄_때_열려_있던_검색을_닫고_같은_부스도_다시_초점을_맞춘다() async {
        var state = MapHomeFeature.State()
        state.search = SearchFeature.State()
        let store = TestStore(initialState: state) { MapHomeFeature() }

        await store.send(.showBooth(game)) {
            $0.search = nil
            $0.focusedGame = game
            $0.focusRevision = 1
        }
        await store.send(.showBooth(game)) {
            $0.focusRevision = 2
        }
    }

    @Test func 시트의_부스_카드를_누르면_상세를_열고_장르_필터로_목록을_거른다() async throws {
        let store = TestStore(initialState: MapHomeFeature.State()) { MapHomeFeature() }
        await store.send(.boothCardTapped(game)) {
            $0.detail = GameDetailFeature.State(game: game)
        }
        let genre = try #require(game.genres.first)
        await store.send(.binding(.set(\.boothFilter, .genre(genre)))) {
            $0.boothFilter = .genre(genre)
        }
        #expect(store.state.filteredGames.contains(game))
        #expect(store.state.filteredGames.allSatisfy { $0.genres.contains(genre) })
    }

    @Test func 이_부스_찾아가기는_시트의_부스를_도착지로_열고_출발_확인_뒤_길을_안내한다() async {
        let destination = Catalog.bundled.games[1]
        let now = Date(timeIntervalSince1970: 0)
        let store = TestStore(initialState: MapHomeFeature.State()) { MapHomeFeature() } withDependencies: {
            $0.date.now = now
            $0.cameraScanClient = .previewValue
        }

        await store.send(.findBoothButtonTapped(destination)) {
            $0.focusedGame = destination
            $0.focusRevision = 1
            $0.route = RouteFeature.State(destination: destination, entry: .mapSheet)
        }
        #expect(store.state.route?.phase == .locating)
        #expect(store.state.route?.locate?.purpose == .routeStart(.mapSheet))
        #expect(store.state.route?.start == nil)

        let sign = TrackedSign(game: game, box: CGRect(x: 0.1, y: 0.2, width: 0.5, height: 0.1))
        await store.send(\.route.locate.scanEvent, .frame(SignTracker.Update(signs: [sign]))) {
            $0.route?.locate?.phase = .scanning
            $0.route?.locate?.signs = [sign]
        }
        await store.send(\.route.locate.confirmBoothButtonTapped) {
            $0.route?.locate?.phase = .recognized(game)
            $0.route?.locate?.didFindBooth = true
            $0.$visitLog.withLock { _ = $0.markVisited(game, at: now) }
        }
        await store.receive(\.route.locate.delegate.startLocated) {
            $0.route?.locate = nil
            $0.route?.start = game
            $0.route?.startType = .scan
            $0.route?.routing = .fallback(.graphUnavailable)
        }
        #expect(store.state.route?.phase == .guiding)
        #expect(store.state.route?.destination == destination)
        #expect(!store.state.visitLog.isVisited(destination))

        await store.send(\.route.arrivedButtonTapped) {
            $0.$visitLog.withLock { _ = $0.markVisited(destination, at: now) }
        }
        await store.receive(\.route.delegate.arrived) {
            $0.route = nil
            $0.focusRevision = 2
            var detail = GameDetailFeature.State(game: destination)
            detail.selectedTab = .myReview
            $0.detail = detail
        }
        #expect(store.state.visitLog.isVisited(destination))
    }

    @Test func 부스_카드_버튼_문구는_화면의_동작에_맞춘다() {
        #expect(BoothCardActionLabel.Kind.findBooth.title == "이 부스 찾아가기")
        #expect(BoothCardActionLabel.Kind.startHere.title == "여기서 출발 →")
        #expect(BoothCardActionLabel.Kind.confirmBooth.title == "여기가 맞아요!")
    }

    @Test func 길안내의_홈으로_돌아가기는_길안내만_닫는다() async {
        var state = MapHomeFeature.State()
        state.route = RouteFeature.State(start: game)
        let store = TestStore(initialState: state) { MapHomeFeature() }
        await store.send(\.route.closeButtonTapped)
        await store.receive(\.route.delegate.close) {
            $0.route = nil
        }
    }
}
