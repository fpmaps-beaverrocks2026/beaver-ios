import SwiftUI

/// 컴포넌트에 포함된 SETEC 1층 IMDF 지도를 표시합니다.
///
/// Xcode에서 BeaverComponents 패키지의 `IndoorMapComponents` 제품을 iOS 앱 타깃에 추가합니다.
/// 지도 데이터는 패키지가 리소스로 제공합니다.
///
/// ```swift
/// import IndoorMapComponents
///
/// SetecIndoorMapView()
/// ```
@MainActor
public struct SetecIndoorMapView: View {
    @State private var loadState = LoadState.loading

    private let viewportInsets: UIEdgeInsets

    /// 헤더나 바텀시트가 지도를 덮을 때 지도 화면을 맞출 여백을 지정합니다.
    public init(viewportInsets: UIEdgeInsets = .zero) {
        self.viewportInsets = viewportInsets
    }

    public var body: some View {
        Group {
            switch loadState {
            case .loading:
                ProgressView("세텍 지도 불러오는 중")
            case .loaded(let map):
                IndoorMapView(map: map, markers: [], viewportInsets: viewportInsets)
            case .failed(let message):
                ContentUnavailableView("세텍 지도를 열 수 없습니다", systemImage: "map", description: Text(message))
            }
        }
        .task { await loadMap() }
    }

    private func loadMap() async {
        guard case .loading = loadState else { return }
        do {
            #if SWIFT_PACKAGE
            let bundledDirectory = Bundle.module.url(forResource: "SETEC", withExtension: "bundle")
            #else
            let bundledDirectory = Bundle(for: ResourceAnchor.self).url(forResource: "SETEC", withExtension: "bundle")
                ?? Bundle.main.url(forResource: "SETEC", withExtension: "bundle")
            #endif
            guard let directory = bundledDirectory else {
                throw IndoorMapLoadError.missingResource("SETEC.bundle")
            }
            let map = try await IMDFMapLoader().load(
                directory: directory.appending(path: "IMDF", directoryHint: .isDirectory)
            )
            try Task.checkCancellation()
            loadState = .loaded(map)
        } catch is CancellationError {
            return
        } catch {
            loadState = .failed(error.localizedDescription)
        }
    }

    private enum LoadState {
        case loading
        case loaded(IndoorMap)
        case failed(String)
    }

    #if !SWIFT_PACKAGE
    private final class ResourceAnchor: NSObject {}
    #endif
}
