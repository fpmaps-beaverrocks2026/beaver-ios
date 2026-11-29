import SwiftUI

@main
struct BoothReviewDemoApp: App {
    var body: some Scene {
        WindowGroup {
            BoothReviewDemoScreen(
                map: SampleVenue.map,
                boothID: "demo-booth-a01",
                boothName: "샘플 부스 A01"
            )
            .preferredColorScheme(.dark)
        }
    }
}

private enum SampleVenue {
    static let map: IndoorMap = {
        let floorID = UUID()
        let outline = rectangle(south: 37.49480, west: 127.07180, north: 37.49515, east: 127.07228)
        let floor = IndoorMapFloor(id: floorID, ordinal: 0, name: "1층", geometry: outline)
        let venue = IndoorMapElement(sourceID: UUID(), kind: .venue, geometry: outline)
        let booth = IndoorMapElement(
            sourceID: UUID(),
            kind: .unit,
            floorID: floorID,
            geometry: rectangle(south: 37.49491, west: 127.07193, north: 37.49505, east: 127.07209)
        )
        return IndoorMap(venue: venue, floors: [floor], features: [booth])
    }()

    private static func rectangle(south: Double, west: Double, north: Double, east: Double) -> IndoorMapGeometry {
        let southwest = IndoorMapCoordinate(latitude: south, longitude: west)
        let southeast = IndoorMapCoordinate(latitude: south, longitude: east)
        let northeast = IndoorMapCoordinate(latitude: north, longitude: east)
        let northwest = IndoorMapCoordinate(latitude: north, longitude: west)
        return .polygon([[southwest, southeast, northeast, northwest, southwest]])
    }
}
