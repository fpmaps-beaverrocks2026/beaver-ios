import BeaverDesignSystem
import ComposableArchitecture
import SwiftUI

/// 기록에서 부스를 열 때는 방문으로 기록하지 않는다.
struct MyRecordsView: View {
    @Bindable var store: StoreOf<MyRecordsFeature>
    @State private var showsProgress = false

    private let catalog = Catalog.bundled
    private static let gamesInBoothOrder = Catalog.bundled.games.sorted { lhs, rhs in
        let lhsHall = lhs.eventBooth?.hall.rawValue ?? Int.max
        let rhsHall = rhs.eventBooth?.hall.rawValue ?? Int.max
        if lhsHall != rhsHall { return lhsHall < rhsHall }
        return lhs.displayBooth.localizedStandardCompare(rhs.displayBooth) == .orderedAscending
    }
    private let columns = Array(repeating: GridItem(.flexible(), spacing: BeaverUI.Spacing._12), count: 5)

    var body: some View {
        let visited = store.visitLog.visitedGames(in: catalog)
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    header
                        .padding(.bottom, BeaverUI.Spacing._16)
                    SegmentedToggle(options: MyRecordsFeature.Filter.allCases, title: \.title,
                                    selection: $store.filter, appearance: .system)
                        .accessibilityLabel("방문 기록 필터")
                        .padding(.bottom, BeaverUI.Spacing._20)
                    content
                }
                .padding(.horizontal, BeaverUI.Spacing._16)
                .padding(.top, 13)
                .padding(.bottom, BeaverUI.Spacing._24)
            }
            .scrollBounceBehavior(.basedOnSize)
            .background(BeaverUI.ColorToken.Surface.background)
            .toolbar(.hidden, for: .navigationBar)
            .sheet(isPresented: $showsProgress) {
                RecordsProgressView(count: visited.count, total: catalog.games.count, last: visited.first)
                    .presentationDetents([.medium])
            }
            .sheet(item: $store.scope(state: \.reviewSettings, action: \.reviewSettings)) { settingsStore in
                ReviewSettingsView(store: settingsStore)
            }
            .navigationDestination(item: $store.scope(state: \.detail, action: \.detail)) { detailStore in
                GameDetailView(store: detailStore)
                    .toolbar(.visible, for: .navigationBar)
            }
        }
    }

    private var header: some View {
        HStack(spacing: BeaverUI.Spacing._4) {
            Text("나의 기록")
                .beaverTypography(.largeTitle)
                .accessibilityAddTraits(.isHeader)
            Spacer()
            Menu {
                Button("방문 진행 현황", systemImage: "chart.bar") { showsProgress = true }
                Button("평론 설정", systemImage: "gearshape") { store.send(.reviewSettingsTapped) }
            } label: {
                Image(systemName: "ellipsis")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(BeaverUI.ColorToken.Text.secondary)
                    .frame(width: 44, height: 44)
                    .contentShape(.rect)
            }
            .accessibilityLabel("기록 옵션")
        }
        .foregroundStyle(BeaverUI.ColorToken.neutralPrimary)
    }

    @ViewBuilder
    private var content: some View {
        let games: [CatalogGame] = switch store.filter {
        case .all: Self.gamesInBoothOrder
        case .visited: Self.gamesInBoothOrder.filter { store.visitLog.isVisited($0) }
        case .remaining: Self.gamesInBoothOrder.filter { !store.visitLog.isVisited($0) }
        }

        if games.isEmpty {
            if store.filter == .visited {
                ContentUnavailableView {
                    Label("아직 방문한 부스가 없어요", systemImage: "camera")
                } description: {
                    Text("카메라로 간판을 찍으면 방문이 자동으로 기록돼요.")
                }
            } else {
                ContentUnavailableView("모든 부스를 방문했어요", systemImage: "checkmark.circle")
            }
        } else {
            LazyVGrid(columns: columns, spacing: 14) {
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
    }
}
