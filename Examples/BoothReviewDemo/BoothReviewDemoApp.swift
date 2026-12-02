import SwiftUI

@main
struct BoothReviewDemoApp: App {
    @State private var map: IndoorMap?
    @State private var loadError: String?

    private let setecDirectory = Bundle.main.bundleURL.appending(path: "SETEC", directoryHint: .isDirectory)

    var body: some Scene {
        WindowGroup {
            Group {
                if let map {
                    BoothReviewDemoScreen(
                        map: map,
                        drawingsDirectory: setecDirectory.appending(path: "Drawings", directoryHint: .isDirectory),
                        boothID: "demo-booth-a01",
                        boothName: "샘플 부스 A01"
                    )
                } else if let loadError {
                    ContentUnavailableView(
                        "세텍 지도를 열 수 없습니다",
                        systemImage: "map",
                        description: Text(loadError)
                    )
                } else {
                    ProgressView("세텍 지도 불러오는 중")
                }
            }
            .preferredColorScheme(.dark)
            .task {
                guard map == nil, loadError == nil else { return }
                do {
                    let directory = setecDirectory.appending(path: "IMDF", directoryHint: .isDirectory)
                    map = try await IMDFMapLoader().load(directory: directory)
                } catch is CancellationError {
                    return
                } catch {
                    loadError = error.localizedDescription
                }
            }
        }
    }
}
