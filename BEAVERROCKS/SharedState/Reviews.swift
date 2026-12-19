import ComposableArchitecture
import Foundation

extension SharedKey where Self == FileStorageKey<IdentifiedArrayOf<Review>>.Default {
    /// 내가 남긴 평론과 서버 문서 ID를 이 기기의 JSON 파일에 저장한다. 항목당 부스 하나다.
    nonisolated static var reviews: Self {
        Self[.fileStorage(.documentsDirectory.appending(component: "reviews.json")), default: []]
    }
}
