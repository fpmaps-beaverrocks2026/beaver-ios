import ComposableArchitecture
import Foundation
import UIKit

/// 지도 홈의 검색 화면.
///
/// - 검색어가 비어 있으면 최근 검색어를 보여준다. 누르면 그 검색어로 찾고, ✕로 하나씩 지운다.
/// - 입력하는 동안에는 일치하는 부스를 보여준다. 후보를 누르면 해당 부스 상세를 바로 연다.
/// - 키보드의 「검색」, 음성 입력 완료, 최근 검색어로 검색을 확정하고 최근 검색어에 남긴다.
///   결과는 장르 칩으로 거르고 정렬 버튼으로 순서를 바꾼다.
/// - 결과 카드를 누르면 부모가 부스 상세를 연다. 상세에서 돌아오면 검색 결과가 그대로 있다.
@Reducer
struct SearchFeature {
    /// 결과 정렬.
    nonisolated enum ResultSort: CaseIterable, Hashable, Sendable {
        case relevance, boothNumber, title

        var title: String {
            switch self {
            case .relevance: "정확도순"
            case .boothNumber: "부스 번호순"
            case .title: "이름순"
            }
        }
    }

    /// 화면에 보여줄 단계.
    nonisolated enum Phase: Equatable, Sendable {
        /// 검색어가 비어 있다: 최근 검색어.
        case recent
        /// 입력 중: 추천 검색어.
        case suggestions
        /// 검색을 확정했다: 결과 카드.
        case results
    }

    enum QuerySource { case typed, voice, retainedText }

    struct VoiceInput: Equatable {
        let id: UUID
        var isListening = false
        var transcript: String?
    }

    nonisolated enum VoiceEnd: Equatable, Sendable {
        case completed, permissionDenied, unavailable
    }

    @ObservableState
    struct State: Equatable {
        /// 검색창에 입력한 글자.
        var query = ""
        var querySource = QuerySource.typed
        /// 검색창에 키보드가 올라와 있는지. 화면을 열면 바로 입력할 수 있게 true로 시작한다.
        var isFocused = true
        /// 결과를 보여주고 있는 검색어. 검색창 글자를 고치면 다시 입력 중으로 돌아간다.
        var submittedQuery: String?
        /// 결과 장르 필터.
        var genreFilter = MapHomeFeature.BoothFilter.all
        /// 결과 정렬.
        var sort = ResultSort.relevance
        /// 최근 검색어.
        @Shared(.recentSearches) var recentSearches
        var voiceInput: VoiceInput?
        @Presents var voiceNotice: AlertState<Action.VoiceNotice>?

        var isListening: Bool { voiceInput?.isListening == true }

        var trimmedQuery: String { query.trimmingCharacters(in: .whitespacesAndNewlines) }

        var phase: Phase {
            if trimmedQuery.isEmpty { return .recent }
            return submittedQuery == trimmedQuery ? .results : .suggestions
        }

        /// 입력 중 보여주는 부스 후보.
        var suggestions: [CatalogGame] {
            Array(BoothSearch.games(matching: query, in: Catalog.reviewableGames).prefix(8))
        }

        /// 검색어에 맞는 부스 (필터 전, 관련도 순).
        var matchedGames: [CatalogGame] {
            guard let submittedQuery else { return [] }
            return BoothSearch.games(matching: submittedQuery, in: Catalog.reviewableGames)
        }

        var showsResultFilters: Bool {
            phase == .results && matchedGames.count > 1
        }

        /// 결과 위 칩: 전체 + (결과에 파트너 부스가 있으면) 파트너 부스 + 결과에 많은 장르 순 6개.
        /// 결과가 한 갈래뿐이면 칩을 늘어놓지 않는다.
        var genreOptions: [MapHomeFeature.BoothFilter] {
            let counts = matchedGames.flatMap(\.genres).reduce(into: [String: Int]()) { $0[$1, default: 0] += 1 }
            let genres = counts.sorted { ($0.value, $1.key) > ($1.value, $0.key) }.prefix(6).map(\.key)
            let partner: [MapHomeFeature.BoothFilter] = matchedGames.contains(where: \.isPartnerBooth) ? [.partner] : []
            let options = partner + genres.map(MapHomeFeature.BoothFilter.genre)
            guard options.count > 1 else { return [.all] }
            return [.all] + options
        }

        /// 보여줄 결과 (장르 필터 · 정렬 적용).
        var results: [CatalogGame] {
            let games = switch genreFilter {
            case .all: matchedGames
            case let .genre(genre): matchedGames.filter { $0.genres.contains(genre) }
            case .partner: matchedGames.filter(\.isPartnerBooth)
            }
            switch sort {
            case .relevance: return games
            case .boothNumber: return games.sorted { $0.no < $1.no }
            case .title: return games.sorted { $0.titleKo.localizedStandardCompare($1.titleKo) == .orderedAscending }
            }
        }
    }

    enum Action: BindableAction {
        case binding(BindingAction<State>)
        /// 키보드의 「검색」.
        case submitted
        /// 추천 검색어를 눌렀을 때.
        case suggestionTapped(CatalogGame)
        /// 최근 검색어를 눌렀을 때.
        case recentTapped(String)
        /// 최근 검색어의 ✕.
        case recentRemoved(String)
        /// 검색창 오른쪽 ✕. 글자가 있으면 지우고, 비어 있으면 검색을 닫는다.
        case clearButtonTapped
        case microphoneTapped
        case voiceStarted(UUID)
        case voiceTranscript(UUID, SpeechTranscript)
        case voiceEnded(UUID, VoiceEnd)
        case voiceNotice(PresentationAction<VoiceNotice>)
        case sceneEnteredBackground
        /// 결과 카드를 눌렀을 때.
        case resultTapped(CatalogGame)
        case delegate(Delegate)

        @CasePathable
        enum VoiceNotice: Equatable {
            case openSettings
        }

        @CasePathable
        enum Delegate: Equatable {
            /// 검색을 닫는다.
            case close
            /// 이 부스의 상세를 연다.
            case openBooth(CatalogGame)
        }
    }

    nonisolated private enum CancelID {
        case voiceInput, voiceLimit, voicePause
    }

    @Dependency(\.speechRecognition) private var speechRecognition
    @Dependency(\.continuousClock) private var clock
    @Dependency(\.uuid) private var uuid
    @Dependency(\.openURL) private var openURL
    @Dependency(\.analytics) private var analytics

    var body: some Reducer<State, Action> {
        BindingReducer()
        Reduce { state, action in
            defer {
                if state.genreFilter != .all, !state.showsResultFilters {
                    state.genreFilter = .all
                }
            }
            switch action {
            case .binding(\.query):
                if state.trimmedQuery.isEmpty {
                    state.querySource = .typed
                } else if state.querySource == .voice {
                    state.querySource = .retainedText
                }
                return stopVoiceInput(in: &state)

            case .binding(\.isFocused) where state.isFocused:
                return stopVoiceInput(in: &state)

            case .binding:
                return .none

            case .submitted:
                search(state.trimmedQuery, source: state.querySource, in: &state)
                return stopVoiceInput(in: &state)

            case let .recentTapped(term):
                search(term, source: .retainedText, in: &state)
                return stopVoiceInput(in: &state)

            case let .suggestionTapped(game):
                logSelection(game, in: state.suggestions)
                state.isFocused = false
                remember(game.titleKo, in: &state)
                return .concatenate(stopVoiceInput(in: &state), .send(.delegate(.openBooth(game))))

            case let .recentRemoved(term):
                state.$recentSearches.withLock { $0.removeAll { $0 == term } }
                return .none

            case .clearButtonTapped:
                if state.voiceInput != nil {
                    return .concatenate(stopVoiceInput(in: &state), .send(.delegate(.close)))
                }
                guard state.query.isEmpty else {
                    state.query = ""
                    state.querySource = .typed
                    state.submittedQuery = nil
                    state.isFocused = true
                    return .none
                }
                return .send(.delegate(.close))

            case .microphoneTapped:
                guard state.voiceInput == nil else { return stopVoiceInput(in: &state) }
                let id = uuid()
                state.voiceInput = VoiceInput(id: id)
                state.isFocused = false
                return recognizeVoice(id: id)

            case let .voiceStarted(id):
                guard state.voiceInput?.id == id else { return .none }
                state.voiceInput?.isListening = true
                return voiceDeadline(id: id, after: .seconds(15), cancelID: .voiceLimit)

            case let .voiceTranscript(id, result):
                guard state.voiceInput?.id == id else { return .none }
                let text = result.text.trimmingCharacters(in: .whitespacesAndNewlines)
                let changed = !text.isEmpty && state.voiceInput?.transcript != text
                if changed {
                    state.query = text
                    state.querySource = .voice
                    state.submittedQuery = nil
                    state.voiceInput?.transcript = text
                }
                if result.isFinal { return completeVoiceInput(in: &state) }
                guard changed else { return .none }
                return voiceDeadline(id: id, after: .milliseconds(1500), cancelID: .voicePause)

            case let .voiceEnded(id, end):
                guard state.voiceInput?.id == id else { return .none }
                switch end {
                case .completed:
                    return completeVoiceInput(in: &state)
                case .permissionDenied:
                    state.voiceNotice = AlertState {
                        TextState("음성 검색 권한이 필요해요")
                    } actions: {
                        ButtonState(action: .openSettings) { TextState("설정 열기") }
                        ButtonState(role: .cancel) { TextState("취소") }
                    } message: {
                        TextState("설정에서 음성 인식과 마이크 사용을 허용해 주세요.")
                    }
                case .unavailable:
                    state.voiceNotice = AlertState {
                        TextState("지금은 음성 인식을 사용할 수 없어요")
                    } actions: {
                        ButtonState(role: .cancel) { TextState("확인") }
                    }
                }
                return stopVoiceInput(in: &state)

            case .voiceNotice(.presented(.openSettings)):
                guard let url = URL(string: UIApplication.openSettingsURLString) else { return .none }
                return .run { _ in await openURL(url) }

            case .voiceNotice:
                return .none

            case .sceneEnteredBackground:
                return stopVoiceInput(in: &state)

            case let .resultTapped(game):
                logSelection(game, in: state.results)
                return .concatenate(stopVoiceInput(in: &state), .send(.delegate(.openBooth(game))))

            case .delegate:
                return .none
            }
        }
        .ifLet(\.$voiceNotice, action: \.voiceNotice)
    }

    private func recognizeVoice(id: UUID) -> Effect<Action> {
        .run { @MainActor send in
            try Task.checkCancellation()
            let authorized = await speechRecognition.authorize()
            try Task.checkCancellation()
            guard authorized else {
                send(.voiceEnded(id, .permissionDenied))
                return
            }

            do {
                let transcripts = try speechRecognition.start(id)
                defer { speechRecognition.stop(id) }
                send(.voiceStarted(id))
                for try await transcript in transcripts {
                    try Task.checkCancellation()
                    send(.voiceTranscript(id, transcript))
                    if transcript.isFinal { return }
                }
                try Task.checkCancellation()
                send(.voiceEnded(id, .completed))
            } catch is CancellationError {
                return
            } catch {
                send(.voiceEnded(id, .unavailable))
            }
        }
        .cancellable(id: CancelID.voiceInput, cancelInFlight: true)
    }

    /// 인식기가 새 글자를 보낼 때마다 말이 멈췄는지 확인하는 시간을 다시 센다.
    private func voiceDeadline(id: UUID, after duration: Duration, cancelID: CancelID) -> Effect<Action> {
        .run { send in
            try await clock.sleep(for: duration)
            await send(.voiceEnded(id, .completed))
        }
        .cancellable(id: cancelID, cancelInFlight: true)
    }

    private func completeVoiceInput(in state: inout State) -> Effect<Action> {
        if let transcript = state.voiceInput?.transcript { search(transcript, source: .voice, in: &state) }
        return stopVoiceInput(in: &state)
    }

    private func stopVoiceInput(in state: inout State) -> Effect<Action> {
        guard state.voiceInput != nil else { return .none }
        state.voiceInput = nil
        return .merge(.cancel(id: CancelID.voiceInput), .cancel(id: CancelID.voiceLimit), .cancel(id: CancelID.voicePause))
    }

    /// 검색을 확정하고 결과를 보여준다. 빈 검색어는 무시한다.
    private func search(_ term: String, source: QuerySource, in state: inout State) {
        let trimmed = term.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        state.query = trimmed
        state.querySource = source
        state.submittedQuery = trimmed
        state.isFocused = false
        state.genreFilter = .all
        state.sort = .relevance
        remember(trimmed, in: &state)

        let count = state.matchedGames.count
        let method: AnalyticsEvent.SearchMethod = source == .voice ? .voice : .text
        // 최근 검색어와 편집한 음성 인식 결과에는 음성 입력이 남을 수 있다.
        let searchTerm = source == .typed ? trimmed : nil
        analytics.logSearch(term: searchTerm, method: method, resultCount: count)
    }

    private func logSelection(_ game: CatalogGame, in games: [CatalogGame]) {
        guard let index = games.firstIndex(of: game) else { return }
        analytics.log(.searchSelect(boothCode: game.displayBooth, position: index + 1))
    }

    private func remember(_ term: String, in state: inout State) {
        state.$recentSearches.withLock { $0 = RecentSearches.adding(term, to: $0) }
    }
}
