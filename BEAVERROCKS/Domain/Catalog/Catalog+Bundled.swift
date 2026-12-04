import Foundation

extension Catalog {
    /// 앱에 내장된 행사 카탈로그.
    nonisolated static let bundled: Catalog = {
        guard let url = Bundle.main.url(forResource: "catalog", withExtension: "json"),
              let catalog = try? Catalog.load(from: url)
        else { fatalError("catalog.json을 읽을 수 없어요. Tools/build_catalog.py로 다시 만들어 주세요.") }
        return catalog
    }()
}
