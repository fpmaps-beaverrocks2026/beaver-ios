import BeaverDesignSystem
import SwiftUI

/// 부스 목록 검색 (지도 홈 검색, 인식이 안 될 때). 부스 번호, 한글·영문 제목, 팀 이름으로 찾는다.
struct GameSearchView: View {
    /// 검색 대상 (카탈로그 전체).
    let games: [CatalogGame]
    /// 방문한 부스인지 (방문 체크 표시).
    let isVisited: (CatalogGame) -> Bool
    /// 게임을 골랐을 때. 시트를 닫고 부스 정보를 여는 일은 부르는 쪽이 한다.
    let onSelect: (CatalogGame) -> Void

    /// 검색창에 입력한 글자.
    @State private var query = ""
    @Environment(\.dismiss) private var dismiss

    /// 부스 번호 · 한/영 제목 · 팀 이름으로 거른 결과 (`CatalogGame+Search`).
    private var results: [CatalogGame] { games.searched(query) }

    var body: some View {
        NavigationStack {
            List(results) { game in
                Button {
                    onSelect(game)
                } label: {
                    GameRowView(game: game) {
                        if isVisited(game) {
                            Image(systemName: "checkmark.circle.fill")
                                .foregroundStyle(BeaverUI.ColorToken.Button.primaryText, BeaverUI.ColorToken.primaryLight)
                                .accessibilityLabel("방문함")
                        }
                    }
                }
                .listRowBackground(BeaverUI.ColorToken.neutralDark)
                .listRowSeparatorTint(BeaverUI.ColorPrimitive.Grayscale._800)
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .background(BeaverUI.ColorToken.neutralDark)
            .overlay {
                if results.isEmpty {
                    ContentUnavailableView.search(text: query)
                }
            }
            .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: "부스 번호, 게임, 팀 이름")
            .navigationTitle("부스 목록")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(role: .close) { dismiss() }
                }
            }
        }
        .presentationBackground(BeaverUI.ColorToken.neutralDark)
    }
}
