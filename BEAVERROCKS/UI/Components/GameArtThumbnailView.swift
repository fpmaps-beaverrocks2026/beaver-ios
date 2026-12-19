import BeaverDesignSystem
import SwiftUI

/// 게임 대표 이미지 썸네일. 작은 크기로 메인 스레드 밖에서 줄여 읽는다.
struct GameArtThumbnailView: View {
    /// 번들에 든 이미지 파일 이름 (`CatalogGame.art`).
    let art: String
    /// 한 변 길이(pt). 정사각형으로 그린다.
    var size: CGFloat = Theme.listThumbnail
    var cornerRadius: CGFloat? = nil
    /// 크기에 비례한 모서리 (작은 썸네일도 같은 모양으로 보이게).
    static func radius(for size: CGFloat) -> CGFloat { (size * 0.25).rounded() }
    private var radius: CGFloat { cornerRadius ?? Self.radius(for: size) }

    /// 줄여 읽은 이미지. 읽기 전에는 `BeaverUI.ColorPrimitive.Grayscale._900` 바탕만 보인다.
    @State private var image: UIImage?
    /// 화면 배율. 썸네일을 실제 픽셀 크기에 맞춰 줄이는 데 쓴다.
    @Environment(\.displayScale) private var displayScale

    var body: some View {
        BeaverUI.ColorPrimitive.Grayscale._900
            .overlay {
                if let image {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                        .transition(.opacity)
                }
            }
            .frame(width: size, height: size)
            .clipShape(.rect(cornerRadius: radius))
            // 넘친 그림이 이웃 줄의 누르는 영역을 가리지 않게 한다.
            .contentShape(.rect(cornerRadius: radius))
            .accessibilityHidden(true)
            .task(id: art) {
                let pixels = CGSize(width: size * displayScale * 1.6, height: size * displayScale)
                guard let path = Bundle.main.path(forResource: art, ofType: nil),
                      let thumb = await UIImage(contentsOfFile: path)?.byPreparingThumbnail(ofSize: pixels)
                else { return }
                withAnimation(Motion.reveal) { image = thumb }
            }
    }
}
