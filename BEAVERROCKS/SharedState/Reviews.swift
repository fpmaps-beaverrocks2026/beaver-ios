import ComposableArchitecture
import Foundation

extension SharedKey where Self == FileStorageKey<IdentifiedArrayOf<Review>>.Default {
    /// 내가 남긴 평론. 부스마다 하나이고(식별자 = 게임 번호), 기기 안 문서 폴더의 JSON 파일에 저장한다.
    static var reviews: Self {
        Self[.fileStorage(.documentsDirectory.appending(component: "reviews.json")), default: []]
    }
}
