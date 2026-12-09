import MapKit

/// A neutral backdrop for the indoor event drawing, including when the device is offline.
final class IndoorMapBackgroundTiles: MKTileOverlay {
    private let tile: Data?

    override init(urlTemplate: String? = nil) {
        tile = UIGraphicsImageRenderer(size: CGSize(width: 256, height: 256)).pngData { context in
            UIColor(white: 0.11, alpha: 1).setFill()
            context.fill(CGRect(x: 0, y: 0, width: 256, height: 256))
        }
        super.init(urlTemplate: nil)
        canReplaceMapContent = true
    }

    override func loadTile(at path: MKTileOverlayPath, result: @escaping @Sendable (Data?, (any Error)?) -> Void) {
        result(tile, nil)
    }
}
