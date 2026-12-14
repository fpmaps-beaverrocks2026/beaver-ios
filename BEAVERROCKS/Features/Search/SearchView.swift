import BeaverDesignSystem
import ComposableArchitecture
import SwiftUI

/// 검색 화면 (Hi-Fi 「검색 시작」). 지도 홈 위를 덮는다.
/// 위쪽 검색창 아래에 최근 검색어 · 추천 검색어 · 결과 카드 중 하나를 보여준다.
struct SearchView: View {
    @Bindable var store: StoreOf<SearchFeature>
    @FocusState private var isFocused: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        VStack(alignment: .leading, spacing: BeaverUI.Spacing._16) {
            searchField
                .padding(.horizontal, BeaverUI.Spacing._16)
            Group {
                switch store.phase {
                case .recent: recent
                case .suggestions: suggestions
                case .results: results
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            // 최근 검색어 · 추천어 · 결과가 바뀔 때는 움직이지 않고 밝기만 바꾼다 (입력할 때마다 일어나는 일이라 짧고 조용하게).
            .motion(Motion.swap, value: store.phase)
        }
        // Hi-Fi: 상태 막대 바로 아래 (66 = 62 + 4).
        .padding(.top, BeaverUI.Spacing._4)
        .background(BeaverUI.ColorToken.Surface.background.ignoresSafeArea())
        .bind($store.isFocused, to: $isFocused)
        .analyticsScreen(.search)
        .alert($store.scope(state: \.voiceNotice, action: \.voiceNotice))
        .onChange(of: scenePhase) { _, phase in
            if phase == .background { store.send(.sceneEnteredBackground) }
        }
    }

    // MARK: - 검색창

    /// 유리 캡슐 검색창. 오른쪽에 음성 입력과 닫기 버튼을 둔다.
    private var searchField: some View {
        HStack(spacing: 6) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 17))
                .foregroundStyle(BeaverUI.ColorToken.SearchBar.icon)
                .accessibilityHidden(true)
            TextField("부스 검색", text: $store.query,
                      prompt: Text(store.isListening ? "듣고 있어요…" : "가고싶은 부스를 입력하세요")
                        .foregroundStyle(BeaverUI.ColorToken.Text.onOverlay))
                .font(.system(size: 17))
                .foregroundStyle(BeaverUI.ColorToken.Text.onOverlay)
                .tint(.blue)
                .submitLabel(.search)
                .autocorrectionDisabled()
                .focused($isFocused)
                .onSubmit { store.send(.submitted) }
            HStack(spacing: 0) {
                microphoneButton
                clearButton
            }
        }
        .padding(.leading, 12)
        .padding(.trailing, 2)
        .frame(height: Theme.searchBarHeight)
        .glassEffect(.regular.tint(BeaverUI.ColorToken.glassBackground).interactive(), in: .capsule)
    }

    private var microphoneButton: some View {
        Button {
            store.send(.microphoneTapped)
        } label: {
            Image(systemName: store.isListening ? "microphone.fill" : "microphone")
                .font(.system(size: 17))
                .foregroundStyle(store.isListening ? BeaverUI.ColorToken.accent : BeaverUI.ColorToken.SearchBar.icon)
                .frame(width: Theme.touchMinimum, height: Theme.touchMinimum)
                .contentShape(.rect)
        }
        .buttonStyle(PressScaleButtonStyle())
        .accessibilityLabel(store.voiceInput == nil ? "음성으로 검색" : "음성 입력 멈추기")
    }

    private var clearButton: some View {
        Button {
            store.send(.clearButtonTapped)
        } label: {
            Image(systemName: "xmark")
                .font(.system(size: 17))
                .foregroundStyle(BeaverUI.ColorToken.SearchBar.icon)
                .frame(width: Theme.touchMinimum, height: Theme.touchMinimum)
                .contentShape(.rect)
        }
        .buttonStyle(PressScaleButtonStyle())
        .accessibilityLabel(store.voiceInput != nil || store.query.isEmpty ? "검색 닫기" : "검색어 지우기")
    }

    // MARK: - 최근 검색어

    private var recent: some View {
        VStack(alignment: .leading, spacing: BeaverUI.Spacing._12) {
            Text("최근 검색어")
                .beaverTypography(.body2)
                .foregroundStyle(.white)
                .accessibilityAddTraits(.isHeader)
            if store.recentSearches.isEmpty {
                Text("부스 번호, 게임 이름, 팀 이름, 장르로 찾아보세요")
                    .beaverTypography(.caption1)
                    .foregroundStyle(BeaverUI.ColorToken.Text.onOverlaySecondary)
            } else {
                FlowLayout(horizontalSpacing: BeaverUI.Spacing._8, verticalSpacing: BeaverUI.Spacing._8) {
                    ForEach(store.recentSearches, id: \.self) { term in
                        RecentSearchChip(term: term,
                                         onTap: { store.send(.recentTapped(term)) },
                                         onRemove: { store.send(.recentRemoved(term), animation: Motion.resolved(Motion.settle, reduceMotion: reduceMotion)) })
                    }
                }
            }
        }
        // Hi-Fi: 검색창 아래 20.
        .padding(.top, BeaverUI.Spacing._4)
        .padding(.horizontal, BeaverUI.Spacing._16)
    }

    // MARK: - 추천 검색어

    @ViewBuilder
    private var suggestions: some View {
        let items = store.suggestions
        if items.isEmpty {
            NoResultView(query: store.trimmedQuery)
        } else {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) {
                    ForEach(items) { game in
                        Button {
                            store.send(.suggestionTapped(game))
                        } label: {
                            Text(game.titleKo)
                                .beaverTypography(.body2)
                                .foregroundStyle(BeaverUI.ColorToken.Text.onOverlay)
                                .lineLimit(1)
                                .padding(.top, BeaverUI.Spacing._4)
                                .frame(maxWidth: .infinity, minHeight: 35, alignment: .topLeading)
                                .contentShape(.rect)
                        }
                        // 목록 줄은 크기를 바꾸지 않고 눌린 동안만 어두워진다.
                        .buttonStyle(PressScaleButtonStyle(pressedScale: 1))
                    }
                }
                .padding(.horizontal, 19)
            }
            .scrollIndicators(.hidden)
            .scrollDismissesKeyboard(.immediately)
        }
    }

    // MARK: - 결과

    @ViewBuilder
    private var results: some View {
        let games = store.results
        VStack(alignment: .leading, spacing: 27) {
            FilterChipRow(options: store.genreOptions, title: \.title,
                          selection: $store.genreFilter) {
                sortMenu
            }
            .padding(.horizontal, BeaverUI.Spacing._16)

            ScrollView {
                LazyVStack(alignment: .leading, spacing: 9) {
                    Text("총 \(games.count)개")
                        .beaverTypography(.caption1)
                        .foregroundStyle(BeaverUI.ColorToken.Text.onOverlaySecondary)
                        .contentTransition(.numericText(value: Double(games.count)))
                    if games.isEmpty {
                        NoResultView(query: store.trimmedQuery)
                    }
                    ForEach(games) { game in
                        Button {
                            store.send(.resultTapped(game))
                        } label: {
                            SearchResultCard(game: game)
                        }
                        // 넓은 카드는 조금만 줄인다.
                        .buttonStyle(PressScaleButtonStyle(pressedScale: 0.98))
                        .accessibilityHint("부스 정보를 엽니다")
                    }
                }
                .padding(.horizontal, BeaverUI.Spacing._16)
                .padding(.bottom, BeaverUI.Spacing._24)
            }
            .scrollIndicators(.hidden)
            .scrollDismissesKeyboard(.immediately)
            .id(ResultIdentity(filter: store.genreFilter, sort: store.sort))
            .transition(.swapFade)
        }
    }

    /// 칩 앞 원형 정렬 버튼 (지도 시트와 같은 모양).
    private var sortMenu: some View {
        Menu {
            Picker("정렬", selection: $store.sort.animation(Motion.resolved(Motion.settle, reduceMotion: reduceMotion))) {
                ForEach(SearchFeature.ResultSort.allCases, id: \.self) { sort in
                    Text(sort.title).tag(sort)
                }
            }
        } label: {
            Image(systemName: "line.3.horizontal.decrease")
                .font(.system(size: 15))
                .foregroundStyle(BeaverUI.ColorToken.Text.onOverlay)
                .frame(width: FilterChipLabel.height, height: FilterChipLabel.height)
                .background(FilterChipLabel.background, in: .circle)
                .contentShape(.circle)
        }
        .accessibilityLabel("정렬")
    }

    /// 필터 · 정렬이 바뀌면 목록을 처음부터 보여준다.
    private struct ResultIdentity: Hashable {
        let filter: MapHomeFeature.BoothFilter
        let sort: SearchFeature.ResultSort
    }
}

/// 최근 검색어 칩 (Hi-Fi: #282828 캡슐, 글자 14, 오른쪽 ✕ 20).
private struct RecentSearchChip: View {
    let term: String
    let onTap: () -> Void
    let onRemove: () -> Void

    var body: some View {
        HStack(spacing: 2) {
            Button(action: onTap) {
                Text(term)
                    .beaverTypography(.caption1, scaling: .fixed)
                    .foregroundStyle(.white)
                    .lineLimit(1)
            }
            .buttonStyle(PressScaleButtonStyle(pressedScale: 1))
            Button(action: onRemove) {
                Image(systemName: "xmark")
                    .font(.system(size: 13, weight: .light))
                    .foregroundStyle(.white)
                    .frame(width: 20, height: 20)
                    .contentShape(.rect)
            }
            .buttonStyle(PressScaleButtonStyle())
            .accessibilityLabel("\(term) 지우기")
        }
        .padding(.horizontal, BeaverUI.Spacing._12)
        .padding(.vertical, BeaverUI.Spacing._8)
        .background(BeaverUI.ColorToken.Surface.card, in: .capsule)
    }
}

/// 검색 결과 카드 (Hi-Fi: 370 × 120, 모서리 20, 아래쪽에 제목 · 부스 정보 · 한 줄 소개).
struct SearchResultCard: View {
    let game: CatalogGame

    var body: some View {
        GameArtBackgroundView(art: game.art)
            .frame(height: 120)
            .overlay { BoothBannerMetrics.imageScrim }
            .overlay(alignment: .bottomLeading) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(game.titleKo)
                        .beaverTypography(.title2)
                        .foregroundStyle(BeaverUI.ColorToken.Text.onOverlay)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                    Text(game.cardLocationSummary)
                        .beaverTypography(.caption1)
                        .foregroundStyle(BeaverUI.ColorToken.Text.onOverlaySecondary)
                        .lineLimit(1)
                    Text(game.coreKo)
                        .beaverTypography(.caption2)
                        .foregroundStyle(BeaverUI.ColorToken.Text.onOverlaySecondary)
                        .lineLimit(1)
                        .truncationMode(.tail)
                }
                .multilineTextAlignment(.leading)
                .padding(BeaverUI.Spacing._16)
                .accessibilityElement(children: .combine)
            }
            .clipShape(.rect(cornerRadius: BoothBannerMetrics.cornerRadius))
            .contentShape(.rect(cornerRadius: BoothBannerMetrics.cornerRadius))
    }
}

/// 찾는 부스가 없을 때.
private struct NoResultView: View {
    let query: String

    var body: some View {
        VStack(spacing: BeaverUI.Spacing._8) {
            Text("‘\(query)’에 맞는 부스가 없어요")
                .beaverTypography(.body2)
                .foregroundStyle(BeaverUI.ColorToken.Text.primary)
                .multilineTextAlignment(.center)
            Text("부스 번호, 게임 이름, 팀 이름, 장르로 찾아보세요")
                .beaverTypography(.caption1)
                .foregroundStyle(BeaverUI.ColorToken.Text.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 80)
        .padding(.horizontal, BeaverUI.Spacing._24)
        .accessibilityElement(children: .combine)
    }
}

#Preview {
    SearchView(store: Store(initialState: SearchFeature.State()) { SearchFeature() })
        .preferredColorScheme(.dark)
}
