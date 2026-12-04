import BeaverDesignSystem
import SwiftUI

extension View {
    /// 주요 버튼 ("간판으로 부스 찾기", "이 부스 평론하기"). iOS 기본 `.glassProminent`에 BeaverUI 주요색(라임) 틴트와 어두운 글자, 가로 꽉 채움.
    func primaryButton() -> some View {
        self
            .buttonStyle(.glassProminent)
            .buttonSizing(.flexible)
            .controlSize(.extraLarge)
            .tint(BeaverUI.ColorToken.primaryLight)
            .foregroundStyle(BeaverUI.ColorToken.Button.primaryText)
            .font(BeaverUI.SystemFont.button)
    }

    /// 보조 버튼 ("부스 정보 보기", "다시 찍기"). iOS 기본 `.glass`, 가로 꽉 채움.
    func secondaryButton() -> some View {
        self
            .buttonStyle(.glass)
            .buttonSizing(.flexible)
            .controlSize(.large)
            .foregroundStyle(BeaverUI.ColorToken.neutralPrimary)
            .font(BeaverUI.SystemFont.button)
    }
}
