/// 화면에 표시할 지도와 항목의 위치를 한곳에 모아 둡니다.
/// 지도에서 편의시설을 찾는 작업은 처음 만들 때 한 번 수행합니다.
///
/// 지도를 읽은 뒤 아래 값을 만들어 화면에 넘깁니다. 찜 목록은 지도 화면에 따로 넘길 수 있습니다.
///
/// ```swift
/// let content = IndoorMapContent(map: map, favoritePlacements: placements)
/// ```
public nonisolated struct IndoorMapContent: Sendable {
    public let map: IndoorMap
    public var favoritePlacements: [MapFavoritePlacement]
    private let amenities: [IndoorMapMarker]

    public init(map: IndoorMap, favoritePlacements: [MapFavoritePlacement] = []) {
        self.map = map
        self.favoritePlacements = favoritePlacements
        self.amenities = IndoorMapMarker.amenities(in: map)
    }

    func markers(favoriteIDs: Set<String>) -> [IndoorMapMarker] {
        amenities + IndoorMapMarker.favorites(favoritePlacements, favoriteIDs: favoriteIDs)
    }
}
