import BeaverDesignSystem
import SwiftUI

/// 후보가 여러 개이거나 카메라를 쓸 수 없을 때의 선택 패널.
struct ScanSheetView: View {
    let phase: ScanFeature.Phase
    let onSelectCandidate: (CatalogGame) -> Void
    let onRestart: () -> Void
    let onSearch: () -> Void
    let onOpenSettings: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: BeaverUI.Spacing._16) {
            switch phase {
            case .starting, .scanning, .recognized:
                EmptyView()

            case .candidates(let games):
                SheetHeaderView(title: "혹시 이 게임인가요?",
                                subtitle: "글자가 일부만 읽혔어요. 간판에 조금 더 가까이 가 보세요.")
                GameListPanelView(items: games, game: { $0 }, onSelect: onSelectCandidate) { _ in
                    Image(systemName: "chevron.forward")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(BeaverUI.ColorToken.Text.secondary)
                }
                HStack {
                    Button("목록에서 찾기", action: onSearch)
                    Spacer()
                    Button("다시 스캔", action: onRestart)
                }
                .beaverTypography(.caption1)
                .foregroundStyle(BeaverUI.ColorToken.Text.primary)
                .buttonStyle(PressScaleButtonStyle())

            case .cameraDenied:
                SheetHeaderView(title: "카메라 권한이 필요해요",
                                subtitle: "설정에서 카메라 접근을 허용하면 간판을 읽을 수 있어요.")
                Button("설정에서 카메라 허용하기", action: onOpenSettings)
                    .buttonStyle(.capsulePrimary)
                Button("목록에서 찾기", action: onSearch)
                    .buttonStyle(.capsuleSecondary)

            case .cameraUnavailable:
                SheetHeaderView(title: "이 기기에서는 카메라를 쓸 수 없어요",
                                subtitle: "부스 목록에서 직접 찾아볼 수 있어요.")
                Button("목록에서 찾기", action: onSearch)
                    .buttonStyle(.capsulePrimary)
            }
        }
        .padding(BeaverUI.Spacing._16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            RoundedRectangle(cornerRadius: BeaverUI.Radius.bottomSheet)
                .fill(.ultraThinMaterial)
                .overlay {
                    RoundedRectangle(cornerRadius: BeaverUI.Radius.bottomSheet)
                        .fill(BeaverUI.ColorToken.Surface.sheet)
                }
        }
        .motion(Motion.morph, value: phase)
    }
}
