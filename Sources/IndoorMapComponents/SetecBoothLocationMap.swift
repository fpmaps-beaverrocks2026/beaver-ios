import SwiftUI

/// 상세 카드에서 부스와 바로 주변 구역을 보여 주는 지도입니다.
@MainActor
public struct SetecBoothLocationMap<Pin: View>: View {
    private let unitID: UUID
    private let booths: [IndoorMapBooth]
    private let hall: SetecExhibitionHall
    private let pin: Pin
    @State private var map: IndoorMap?
    @State private var loadError: String?

    public init(unitID: UUID, booths: [IndoorMapBooth], exhibitionHall: SetecExhibitionHall, @ViewBuilder pin: () -> Pin) {
        self.unitID = unitID
        self.booths = booths
        self.hall = exhibitionHall
        self.pin = pin()
    }

    public var body: some View {
        Group {
            if let map, let unit = map.features.first(where: { $0.kind == .unit && $0.sourceID == unitID }) {
                IndoorMapView(
                    map: map,
                    floorID: unit.floorID,
                    markers: [],
                    viewportInsets: UIEdgeInsets(top: 14, left: 0, bottom: 14, right: 0),
                    booths: booths,
                    viewportUnitID: unitID,
                    heading: hall.heading
                )
                .overlay { pin }
            } else if let loadError {
                ContentUnavailableView("세텍 지도를 열 수 없습니다", systemImage: "map", description: Text(loadError))
            } else if map != nil {
                Text("등록된 부스 위치 정보가 없어요.")
            } else {
                ProgressView("세텍 지도 불러오는 중")
            }
        }
        .task { await loadMap() }
    }

    private func loadMap() async {
        guard map == nil, loadError == nil else { return }
        do {
            guard let directory = Bundle.module.url(forResource: "SETEC", withExtension: "bundle") else {
                throw IndoorMapLoadError.missingResource("SETEC.bundle")
            }
            let loadedMap = try await IMDFMapLoader().load(
                directory: directory.appending(path: "IMDF", directoryHint: .isDirectory)
            )
            try Task.checkCancellation()
            map = loadedMap
        } catch is CancellationError {
            return
        } catch {
            loadError = error.localizedDescription
        }
    }
}
