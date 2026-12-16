import ComposableArchitecture
import Foundation
import Testing
@testable import BEAVERROCKS

/// `SearchFeature`: 최근 · 추천 · 결과 단계, 최근 검색어 저장, 필터와 정렬.
@MainActor
@Suite("검색 화면")
struct SearchFeatureTests {
    let game = Catalog.bundled.games[0]

    @Test func 입력하면_추천을_보여주고_검색하면_결과를_보여주며_최근_검색어에_남긴다() async {
        let store = TestStore(initialState: SearchFeature.State()) { SearchFeature() }
        #expect(store.state.phase == .recent)

        await store.send(.binding(.set(\.query, game.titleKo))) {
            $0.query = game.titleKo
        }
        #expect(store.state.phase == .suggestions)
        #expect(store.state.suggestions.first == game)

        await store.send(.submitted) {
            $0.submittedQuery = game.titleKo
            $0.isFocused = false
            $0.$recentSearches.withLock { $0 = [game.titleKo] }
        }
        #expect(store.state.phase == .results)
        #expect(store.state.results.first == game)

        // 글자를 고치면 다시 입력 중이다.
        await store.send(.binding(.set(\.query, game.titleKo + "x"))) {
            $0.query = game.titleKo + "x"
        }
        #expect(store.state.phase == .suggestions)
    }

    @Test func 최근_검색어를_누르면_그_검색어로_찾고_맨_앞으로_올리며_X로_지운다() async {
        let state = SearchFeature.State()
        state.$recentSearches.withLock { $0 = ["퍼즐", "호러"] }
        let store = TestStore(initialState: state) { SearchFeature() }

        await store.send(.recentTapped("호러")) {
            $0.query = "호러"
            $0.querySource = .retainedText
            $0.submittedQuery = "호러"
            $0.isFocused = false
            $0.$recentSearches.withLock { $0 = ["호러", "퍼즐"] }
        }
        #expect(!store.state.results.isEmpty)

        await store.send(.recentRemoved("퍼즐")) {
            $0.$recentSearches.withLock { $0 = ["호러"] }
        }
    }

    @Test func 닫기는_글자가_있으면_지우고_비어_있으면_닫기를_요청한다() async {
        var state = SearchFeature.State()
        state.query = "퍼즐"
        state.submittedQuery = "퍼즐"
        state.isFocused = false
        let store = TestStore(initialState: state) { SearchFeature() }

        await store.send(.clearButtonTapped) {
            $0.query = ""
            $0.submittedQuery = nil
            $0.isFocused = true
        }
        await store.send(.clearButtonTapped)
        await store.receive(\.delegate.close)
    }

    @Test func 결과를_장르로_거르고_정렬을_바꾼다() async throws {
        let store = TestStore(initialState: SearchFeature.State()) { SearchFeature() }
        await store.send(.recentTapped("어드벤처")) {
            $0.query = "어드벤처"
            $0.querySource = .retainedText
            $0.submittedQuery = "어드벤처"
            $0.isFocused = false
            $0.$recentSearches.withLock { $0 = ["어드벤처"] }
        }
        let all = store.state.results
        #expect(all.count > 1)

        let filter = try #require(store.state.genreOptions.dropFirst().first)
        await store.send(.binding(.set(\.genreFilter, filter))) {
            $0.genreFilter = filter
        }
        guard case let .genre(genre) = filter else { Issue.record("장르 칩이 아님"); return }
        #expect(store.state.results.allSatisfy { $0.genres.contains(genre) })

        await store.send(.binding(.set(\.sort, .boothNumber))) {
            $0.sort = .boothNumber
        }
        #expect(store.state.results.map(\.no) == store.state.results.map(\.no).sorted())
    }

    @Test func 필터_전_검색_결과가_여러_개일_때만_필터를_보이고_숨기면_전체로_되돌린다() async {
        var state = SearchFeature.State()
        state.query = "경영"
        state.submittedQuery = state.query
        state.isFocused = false
        let store = TestStore(initialState: state) { SearchFeature() }
        let filter = MapHomeFeature.BoothFilter.genre("요리 시뮬레이션")
        #expect(store.state.showsResultFilters)
        #expect(store.state.genreOptions.contains(filter))

        await store.send(.binding(.set(\.genreFilter, filter))) {
            $0.genreFilter = filter
        }
        #expect(store.state.results.count == 1)
        #expect(store.state.showsResultFilters)

        let single = String(game.no)
        await store.send(.binding(.set(\.query, single))) {
            $0.query = single
            $0.genreFilter = .all
        }
        #expect(!store.state.showsResultFilters)

        await store.send(.submitted) {
            $0.submittedQuery = single
            $0.$recentSearches.withLock { $0 = [single] }
        }
        #expect(store.state.results == [game])
        #expect(!store.state.showsResultFilters)
        await store.send(.binding(.set(\.genreFilter, filter)))
        #expect(store.state.results == [game])

        let missing = "일치하는부스가없는테스트문자열"
        await store.send(.recentTapped(missing)) {
            $0.query = missing
            $0.querySource = .retainedText
            $0.submittedQuery = missing
            $0.$recentSearches.withLock { $0 = [missing, single] }
        }
        #expect(store.state.results.isEmpty)
        #expect(!store.state.showsResultFilters)
    }

    @Test func 입력을_확정한_검색만_로그를_남기고_결과가_없으면_추가_이벤트를_기록한다() async {
        let recorder = AnalyticsRecorder()
        let term = "일치하는부스가없는테스트문자열"
        let store = TestStore(initialState: SearchFeature.State()) { SearchFeature() } withDependencies: {
            $0.analytics = recorder.client
        }
        await store.send(.binding(.set(\.query, term))) { $0.query = term }
        #expect(recorder.events.isEmpty)

        await store.send(.submitted) {
            $0.submittedQuery = term
            $0.isFocused = false
            $0.$recentSearches.withLock { $0 = [term] }
        }
        #expect(recorder.events == [
            .search(term: term, method: .text, resultCount: 0),
            .searchNoResult(term: term, method: .text),
        ])
    }

    @Test func 빈_검색어로는_검색하지_않는다() async {
        var state = SearchFeature.State()
        state.query = "   "
        let store = TestStore(initialState: state) { SearchFeature() }
        await store.send(.submitted)
        #expect(store.state.phase == .recent)
    }

    @Test func 음성_부분_결과로_추천하고_최종_결과로_검색한다() async {
        let voice = VoiceStub()
        let store = voice.store()
        await startVoice(voice, in: store)

        let partial = SpeechTranscript(text: game.titleKo, isFinal: false)
        voice.continuation.yield(partial)
        await store.receive(\.voiceTranscript) {
            $0.query = partial.text
            $0.querySource = .voice
            $0.voiceInput?.transcript = partial.text
        }
        #expect(store.state.phase == .suggestions)
        #expect(store.state.suggestions.first == game)

        voice.continuation.yield(SpeechTranscript(text: game.titleKo, isFinal: true))
        await store.receive(\.voiceTranscript) {
            $0.voiceInput = nil
            $0.submittedQuery = game.titleKo
            $0.$recentSearches.withLock { $0 = [game.titleKo] }
        }
        #expect(store.state.results.first == game)
        await store.finish()
        #expect(voice.stopped.value == [voice.id])
    }

    @Test func 음성_검색_권한이_없으면_설정_안내를_띄운다() async {
        let voice = VoiceStub()
        let store = TestStore(initialState: SearchFeature.State()) { SearchFeature() } withDependencies: {
            $0.speechRecognition = .testValue
            $0.speechRecognition.start = { _ in
                Issue.record("권한 없이 녹음을 시작함")
                return .finished()
            }
            $0.uuid = .constant(voice.id)
        }
        await store.send(.microphoneTapped) {
            $0.voiceInput = SearchFeature.VoiceInput(id: voice.id)
            $0.isFocused = false
        }
        await store.receive(\.voiceEnded) {
            $0.voiceInput = nil
            $0.voiceNotice = AlertState {
                TextState("음성 검색 권한이 필요해요")
            } actions: {
                ButtonState(action: .openSettings) { TextState("설정 열기") }
                ButtonState(role: .cancel) { TextState("취소") }
            } message: {
                TextState("설정에서 음성 인식과 마이크 사용을 허용해 주세요.")
            }
        }
    }

    @Test func 듣는_중_마이크를_다시_누르면_검색하지_않고_받은_글자를_남긴다() async {
        let voice = VoiceStub()
        let store = voice.store()
        await startVoice(voice, in: store)

        voice.continuation.yield(SpeechTranscript(text: "퍼즐", isFinal: false))
        await store.receive(\.voiceTranscript) {
            $0.query = "퍼즐"
            $0.querySource = .voice
            $0.voiceInput?.transcript = "퍼즐"
        }
        await store.send(.microphoneTapped) { $0.voiceInput = nil }
        await store.finish()
        #expect(store.state.phase == .suggestions)
        #expect(store.state.recentSearches.isEmpty)
        #expect(voice.stopped.value == [voice.id])
    }

    @Test func 지도에서_마이크로_열고_검색_화면을_닫으면_녹음도_멈춘다() async {
        let voice = VoiceStub()
        let store = TestStore(initialState: MapHomeFeature.State()) { MapHomeFeature() } withDependencies: {
            $0.speechRecognition = voice.client
            $0.continuousClock = voice.clock
            $0.uuid = .constant(voice.id)
        }
        await store.send(.searchMicrophoneTapped) {
            var search = SearchFeature.State()
            search.isFocused = false
            $0.search = search
        }
        await store.receive(\.search.microphoneTapped) {
            $0.search?.voiceInput = SearchFeature.VoiceInput(id: voice.id)
        }
        await store.receive(\.search.voiceStarted) { $0.search?.voiceInput?.isListening = true }
        voice.continuation.yield(SpeechTranscript(text: "퍼즐", isFinal: false))
        await store.receive(\.search.voiceTranscript) {
            $0.search?.query = "퍼즐"
            $0.search?.querySource = .voice
            $0.search?.voiceInput?.transcript = "퍼즐"
        }
        let recent = store.state.search?.$recentSearches
        await store.send(\.search.clearButtonTapped) { $0.search?.voiceInput = nil }
        await store.receive(\.search.delegate.close) { $0.search = nil }
        await store.finish()
        #expect(recent?.wrappedValue.isEmpty == true)
        #expect(voice.stopped.value == [voice.id])
    }

    @Test func 마지막_부분_결과_후_일점오_초가_지나면_검색한다() async {
        let voice = VoiceStub()
        let store = voice.store()
        await startVoice(voice, in: store)

        voice.continuation.yield(SpeechTranscript(text: "퍼", isFinal: false))
        await store.receive(\.voiceTranscript) {
            $0.query = "퍼"
            $0.querySource = .voice
            $0.voiceInput?.transcript = "퍼"
        }
        await voice.clock.advance(by: .seconds(1))
        voice.continuation.yield(SpeechTranscript(text: "퍼즐", isFinal: false))
        await store.receive(\.voiceTranscript) {
            $0.query = "퍼즐"
            $0.voiceInput?.transcript = "퍼즐"
        }
        await voice.clock.advance(by: .seconds(1))
        #expect(store.state.phase == .suggestions)
        await voice.clock.advance(by: .milliseconds(500))
        await store.receive(\.voiceEnded) {
            $0.voiceInput = nil
            $0.submittedQuery = "퍼즐"
            $0.$recentSearches.withLock { $0 = ["퍼즐"] }
        }
        await store.finish()
        #expect(voice.stopped.value == [voice.id])
    }

    @Test func 음성이_없으면_십오_초_후_기존_검색어를_그대로_둔다() async {
        let voice = VoiceStub()
        var state = SearchFeature.State()
        state.query = "호러"
        let store = voice.store(initialState: state)
        await startVoice(voice, in: store)

        await voice.clock.advance(by: .seconds(15))
        await store.receive(\.voiceEnded) { $0.voiceInput = nil }
        #expect(store.state.query == "호러")
        #expect(store.state.submittedQuery == nil)
        #expect(store.state.recentSearches.isEmpty)
        await store.finish()
        #expect(voice.stopped.value == [voice.id])
    }

    private func startVoice(_ voice: VoiceStub, in store: TestStoreOf<SearchFeature>) async {
        await store.send(.microphoneTapped) {
            $0.voiceInput = SearchFeature.VoiceInput(id: voice.id)
            $0.isFocused = false
        }
        await store.receive(\.voiceStarted) { $0.voiceInput?.isListening = true }
    }

    private struct VoiceStub {
        let id = UUID()
        let clock = TestClock()
        let stopped = LockIsolated<[UUID]>([])
        let stream: AsyncThrowingStream<SpeechTranscript, Error>
        let continuation: AsyncThrowingStream<SpeechTranscript, Error>.Continuation

        init() {
            let voice = AsyncThrowingStream<SpeechTranscript, Error>.makeStream()
            stream = voice.stream
            continuation = voice.continuation
        }

        var client: SpeechRecognitionClient {
            SpeechRecognitionClient(authorize: { true }, start: { _ in stream },
                                    stop: { id in stopped.withValue { $0.append(id) } })
        }

        @MainActor
        func store(initialState: SearchFeature.State? = nil) -> TestStoreOf<SearchFeature> {
            TestStore(initialState: initialState ?? SearchFeature.State()) { SearchFeature() } withDependencies: {
                $0.speechRecognition = client
                $0.continuousClock = clock
                $0.uuid = .constant(id)
            }
        }
    }
}
