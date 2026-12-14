import BeaverDesignSystem
import ComposableArchitecture
import SwiftUI

/// 검색 화면 (Hi-Fi 「검색 시작」). 지도 홈 위를 덮는다.
/// 위쪽 검색창 아래에 최근 검색어 · 추천 검색어 · 결과 카드 중 하나를 보여준다.
struct SearchView: View {
    @Bindable var store: StoreOf<SearchFeature>
    @FocusState private var isFocused: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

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
    }

    // MARK: - 검색창

    /// Hi-Fi: 370 × 48 유리 캡슐, 왼쪽 돋보기, 오른쪽 ✕.
    private var searchField: some View {
        HStack(spacing: 6) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 17, weight: .regular))
                .foregroundStyle(BeaverUI.ColorPrimitive.Grayscale._500)
                .accessibilityHidden(true)
            TextField("가고싶은 부스를 입력하세요", text: $store.query)
                .beaverTypography(.body1.size(17).weight(.regular))
                .foregroundStyle(BeaverUI.ColorToken.Text.primary)
                .submitLabel(.search)
                .autocorrectionDisabled()
                .focused($isFocused)
                .onSubmit { store.send(.submitted) }
            Button {
                store.send(.clearButtonTapped)
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(BeaverUI.ColorPrimitive.Grayscale._500)
                    .frame(width: Theme.touchMinimum, height: Theme.touchMinimum)
                    .contentShape(.rect)
            }
            .buttonStyle(PressScaleButtonStyle())
            .accessibilityLabel(store.query.isEmpty ? "검색 닫기" : "검색어 지우기")
        }
        .padding(.leading, 12)
        .padding(.trailing, 2)
        .frame(height: Theme.searchBarHeight)
        .glassEffect(.regular.interactive(), in: .capsule)
    }

    // MARK: - 최근 검색어

    private var recent: some View {
        VStack(alignment: .leading, spacing: BeaverUI.Spacing._12) {
            Text("최근 검색어")
                .beaverTypography(.body2)
                .foregroundStyle(BeaverUI.ColorToken.Text.primary)
                .accessibilityAddTraits(.isHeader)
            if store.recentSearches.isEmpty {
                Text("부스 번호, 게임 이름, 팀 이름, 장르로 찾아보세요")
                    .beaverTypography(.caption1)
                    .foregroundStyle(BeaverUI.ColorToken.Text.secondary)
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
                    ForEach(items, id: \.self) { term in
                        Button {
                            store.send(.suggestionTapped(term))
                        } label: {
                            Text(term)
                                .beaverTypography(.caption1)
                                .foregroundStyle(BeaverUI.ColorToken.Text.primary)
                                .lineLimit(1)
                                .frame(maxWidth: .infinity, minHeight: 35, alignment: .leading)
                                .contentShape(.rect)
                        }
                        // 목록 줄은 크기를 바꾸지 않고 눌린 동안만 어두워진다.
                        .buttonStyle(PressScaleButtonStyle(pressedScale: 1))
                    }
                }
                .padding(.horizontal, BeaverUI.Spacing._16)
            }
            .scrollIndicators(.hidden)
            .scrollDismissesKeyboard(.immediately)
        }
    }

    // MARK: - 결과

    @ViewBuilder
    private var results: some View {
        let games = store.results
        VStack(alignment: .leading, spacing: BeaverUI.Spacing._16) {
            FilterChipRow(options: store.genreOptions, title: \.title,
                          selection: $store.genreFilter) {
                sortMenu
            }
            .padding(.horizontal, BeaverUI.Spacing._16)

            if store.matchedGames.isEmpty {
                NoResultView(query: store.trimmedQuery)
            } else {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: BeaverUI.Spacing._12) {
                        Text("총 \(games.count)개")
                            .beaverTypography(.caption1)
                            .foregroundStyle(BeaverUI.ColorToken.Text.secondary)
                            .contentTransition(.numericText(value: Double(games.count)))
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
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(BeaverUI.ColorToken.Text.primary)
                .frame(width: FilterChipLabel.height, height: FilterChipLabel.height)
                .background(BeaverUI.ColorToken.Chip.filterBackground, in: .circle)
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
                    .foregroundStyle(BeaverUI.ColorToken.Text.primary)
                    .lineLimit(1)
            }
            .buttonStyle(PressScaleButtonStyle(pressedScale: 1))
            Button(action: onRemove) {
                Image(systemName: "xmark")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(BeaverUI.ColorToken.Text.primary)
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
            .overlay {
                // Hi-Fi: 왼쪽 70%에서 42% 지점까지 30%로 옅어지는 검은 그라데이션.
                LinearGradient(stops: [.init(color: .black.opacity(0.7), location: 0),
                                       .init(color: .black.opacity(0.3), location: 0.42)],
                               startPoint: .leading, endPoint: .trailing)
            }
            .overlay(alignment: .bottomLeading) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(game.titleKo)
                        .beaverTypography(.title2)
                        .foregroundStyle(BeaverUI.ColorToken.Text.primary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                    Text(game.bannerSubtitle)
                        .beaverTypography(.caption1)
                        .foregroundStyle(BeaverUI.ColorToken.Text.secondary)
                        .lineLimit(1)
                    Text(game.coreKo)
                        .beaverTypography(.caption2)
                        .foregroundStyle(BeaverUI.ColorToken.Text.secondary)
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
