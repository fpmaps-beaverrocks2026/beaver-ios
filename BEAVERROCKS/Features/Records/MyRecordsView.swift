import BeaverDesignSystem
import ComposableArchitecture
import SwiftUI

/// 나의 기록: 스탬프 북. 105개 부스를 번호 칸으로 보여주고, 방문한 칸에는 게임 이미지가 찍힌다.
/// 여기서 부스를 열어도 방문으로 기록하지 않는다.
struct MyRecordsView: View {
    @Bindable var store: StoreOf<MyRecordsFeature>

    /// 105개 부스 전체.
    private let catalog = Catalog.bundled
    /// 스탬프 칸 5열.
    private let columns = Array(repeating: GridItem(.flexible(), spacing: 10), count: 5)

    var body: some View {
        let visited = store.visitLog.visitedGames(in: catalog)
        let total = catalog.games.count
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("나의 스탬프 북")
                            .beaverTypography(.title2.weight(.bold))
                            .foregroundStyle(.white)
                            .accessibilityAddTraits(.isHeader)
                        Text("간판을 찍은 부스가 자동으로 기록돼요")
                            .beaverTypography(.body2.weight(.regular))
                            .foregroundStyle(BeaverUI.ColorPrimitive.Grayscale._400)
                    }
                    .padding(.top, 8)

                    ProgressCardView(count: visited.count, total: total, last: visited.first)
                        .padding(.top, 24)

                    Picker("보기", selection: $store.filter) {
                        Text("전체 \(total)").tag(MyRecordsFeature.Filter.all)
                        Text("방문 \(visited.count)").tag(MyRecordsFeature.Filter.visited)
                        Text("남은 부스 \(total - visited.count)").tag(MyRecordsFeature.Filter.remaining)
                    }
                    .pickerStyle(.segmented)
                    .padding(.top, 18)

                    content(visited: visited)
                        .padding(.top, 16)
                }
                .padding(.horizontal, BeaverUI.Spacing._24)
                .padding(.bottom, 24)
            }
            .scrollBounceBehavior(.basedOnSize)
            .background(BeaverUI.ColorToken.neutralDark)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("평론 설정", systemImage: "gearshape") { store.send(.reviewSettingsTapped) }
                        .labelStyle(.iconOnly)
                }
            }
            .sheet(item: $store.scope(state: \.reviewSettings, action: \.reviewSettings)) { settingsStore in
                ReviewSettingsView(store: settingsStore)
            }
            .navigationDestination(item: $store.scope(state: \.detail, action: \.detail)) { detailStore in
                GameDetailView(store: detailStore)
            }
        }
    }

    /// 고른 보기에 맞는 아래쪽 내용.
    @ViewBuilder
    private func content(visited: [VisitedGame]) -> some View {
        switch store.filter {
        case .all:
            stampGrid(catalog.games)
        case .remaining:
            stampGrid(catalog.games.filter { !store.visitLog.isVisited($0) })
        case .visited:
            if visited.isEmpty {
                ContentUnavailableView {
                    Label("아직 방문한 부스가 없어요", systemImage: "camera")
                } description: {
                    Text("간판 스캔 탭에서 부스 간판을 찍으면\n방문이 자동으로 기록돼요.")
                }
            } else {
                visitedList(visited)
            }
        }
    }

    /// 번호 칸 격자. 칸을 누르면 그 부스 상세를 연다.
    private func stampGrid(_ games: [CatalogGame]) -> some View {
        LazyVGrid(columns: columns, spacing: 10) {
            ForEach(games) { game in
                Button {
                    store.send(.gameTapped(game))
                } label: {
                    StampCellView(game: game, isVisited: store.visitLog.isVisited(game))
                }
                .buttonStyle(PressScaleButtonStyle())
            }
        }
    }

    /// 방문한 부스를 최근 순으로, 방문 시각과 함께.
    private func visitedList(_ visited: [VisitedGame]) -> some View {
        GameListPanelView(items: visited, game: \.game, onSelect: { store.send(.gameTapped($0)) }) { item in
            Text(item.date.formatted(date: .omitted, time: .shortened))
                .beaverTypography(.caption1)
                .monospacedDigit()
                .foregroundStyle(BeaverUI.ColorToken.neutralPrimary.opacity(0.66))
        }
    }
}

/// 진행 카드 (surface): 방문 수, 진행 막대, 마지막 방문.
private struct ProgressCardView: View {
    /// 방문한 부스 수.
    let count: Int
    /// 전체 부스 수.
    let total: Int
    /// 가장 최근 방문 (없으면 첫 스탬프 안내 문구를 보여준다).
    let last: VisitedGame?

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text("\(count)")
                    .beaverTypography(.largeTitle.weight(.bold))
                    .monospacedDigit()
                    .foregroundStyle(BeaverUI.ColorToken.primaryLight)
                    .contentTransition(.numericText())
                Text("/ \(total) 부스 방문")
                    .beaverTypography(.body2.weight(.semibold))
                    .foregroundStyle(BeaverUI.ColorToken.neutralPrimary.opacity(0.72))
            }
            .accessibilityElement(children: .combine)

            StampProgressBarView(count: count, total: total)

            Group {
                if let last {
                    Text("마지막 방문 \(last.date.formatted(date: .omitted, time: .shortened)) · 부스 \(last.game.booth) \(last.game.titleKo)")
                } else {
                    Text("간판 스캔 탭에서 간판을 찍으면 첫 스탬프가 찍혀요.")
                }
            }
            .beaverTypography(.caption1)
            .foregroundStyle(BeaverUI.ColorToken.neutralPrimary.opacity(0.66))
            .lineLimit(1)
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(BeaverUI.ColorPrimitive.Grayscale._700, in: .rect(cornerRadius: Theme.cardRadius))
    }
}

/// 스탬프 북 한 칸. 방문했으면 게임 이미지 + 체크, 아니면 점선 칸에 부스 번호.
private struct StampCellView: View {
    /// 칸에 해당하는 부스.
    let game: CatalogGame
    /// 방문했으면 이미지 + 체크, 아니면 점선 칸.
    let isVisited: Bool

    /// 썸네일과 같은 모서리로 점선 칸을 그린다.
    private var radius: CGFloat { GameArtThumbnailView.radius(for: Theme.stampCell) }

    var body: some View {
        ZStack(alignment: .bottomTrailing) {
            if isVisited {
                GameArtThumbnailView(art: game.art, size: Theme.stampCell)
                VisitedCheckView()
                    .offset(x: 4, y: 4)
            } else {
                RoundedRectangle(cornerRadius: radius)
                    .strokeBorder(BeaverUI.ColorPrimitive.Grayscale._600, style: StrokeStyle(lineWidth: 1.5, dash: [4, 3]))
                    .frame(width: Theme.stampCell, height: Theme.stampCell)
                    .overlay {
                        Text(game.booth)
                            .beaverTypography(.caption1.weight(.bold))
                            .monospacedDigit()
                            .foregroundStyle(BeaverUI.ColorPrimitive.Grayscale._400)
                    }
            }
        }
        .frame(maxWidth: .infinity)
        .contentShape(.rect)
        .accessibilityElement()
        .accessibilityLabel("부스 \(game.booth) \(game.titleKo), \(isVisited ? "방문함" : "아직 방문 안 함")")
    }
}
