import Foundation

/// 지도 확대 · 축소 요청. 확대 버튼처럼 지도 밖에서 배율을 바꿀 때 씁니다.
///
/// 누를 때마다 `id`를 바꿔 새 요청을 만듭니다. `scale`이 1보다 크면 확대, 작으면 축소합니다.
///
/// ```swift
/// zoom = IndoorMapZoomRequest(id: zoom.id + 1, scale: 2)
/// SetecIndoorMapView(zoomRequest: zoom)
/// ```
public nonisolated struct IndoorMapZoomRequest: Equatable, Sendable {
    public let id: Int
    public let scale: Double

    public init(id: Int, scale: Double) {
        self.id = id
        self.scale = scale
    }

    /// 아무 요청도 없는 처음 값.
    public static let none = IndoorMapZoomRequest(id: 0, scale: 1)
}
