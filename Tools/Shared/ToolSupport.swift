import CoreImage
import Foundation

/// 명령줄 도구의 옵션(`--name value`)과 플래그(`--flag`)를 꺼내고 남은 위치 인자를 돌려준다.
struct CLIArgs {
    private(set) var positional: [String]

    init(_ arguments: [String] = Array(CommandLine.arguments.dropFirst())) {
        positional = arguments
    }

    mutating func option(_ name: String) -> String? {
        guard let index = positional.firstIndex(of: name), index + 1 < positional.count else { return nil }
        defer { positional.removeSubrange(index...(index + 1)) }
        return positional[index + 1]
    }

    mutating func flag(_ name: String) -> Bool {
        guard let index = positional.firstIndex(of: name) else { return false }
        positional.remove(at: index)
        return true
    }
}

/// 평가 도구(`Evaluate`, `Sequence`)가 공통으로 쓰는 준비·출력 함수.
enum ToolSupport {
    /// 폴더 안의 간판 이미지 파일(jpg, jpeg, png)을 이름순으로 읽어 돌려준다.
    static func signFiles(in directory: URL, limit: Int? = nil) throws -> [URL] {
        let files = try FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)
            .filter { ["jpg", "jpeg", "png"].contains($0.pathExtension.lowercased()) }
            .sorted { $0.lastPathComponent < $1.lastPathComponent }
        if let limit { return Array(files.prefix(limit)) }
        return files
    }

    /// 파일 이름 앞자리 숫자에서 정답 게임 번호를 뽑는다 (`006-A-red.jpg` → `6`, `sign-001-A-red.jpg` → `1`).
    static func expectedGameNumber(for file: URL) -> Int {
        let name = file.lastPathComponent
        let trimmed = name.hasPrefix("sign-") ? name.dropFirst(5) : name[...]
        return Int(trimmed.prefix { $0.isNumber }) ?? -1
    }

    /// 정답 게임을 하나씩 뺀 카탈로그로 매처를 만든다 (목록에 없는 간판 오인식 측정용).
    static func leaveOneOutMatchers(for catalog: Catalog) -> [Int: TitleMatcher] {
        Dictionary(uniqueKeysWithValues: catalog.games.map { game in
            (game.no, TitleMatcher(catalog: catalog.withoutGame(game.no)))
        })
    }

    /// 백분율 문자열 (예: " 11.4%"). 개수가 0이면 "-".
    static func pct(_ count: Int, _ total: Int) -> String {
        total == 0 ? "-" : String(format: "%5.1f%%", Double(count) / Double(total) * 100)
    }

    static let canvas = CGSize(width: 1920, height: 1080)

    static var background: CIImage {
        CIImage(color: CIColor(red: 0.12, green: 0.11, blue: 0.13))
            .cropped(to: CGRect(origin: .zero, size: canvas))
    }

    /// 작업을 최대 `concurrency`개씩 병렬 실행하고 50건마다 진행률을 출력한다.
    static func runPool<Job: Sendable, Output: Sendable>(
        _ jobs: [Job],
        concurrency: Int = 6,
        work: @escaping @Sendable (Job) async throws -> Output
    ) async throws -> [Output] {
        var results: [Output] = []
        try await withThrowingTaskGroup(of: Output.self) { group in
            var iterator = jobs.makeIterator()
            for _ in 0..<concurrency {
                if let job = iterator.next() { group.addTask { try await work(job) } }
            }
            while let result = try await group.next() {
                results.append(result)
                if results.count % 50 == 0 { print("… \(results.count)/\(jobs.count)") }
                if let job = iterator.next() { group.addTask { try await work(job) } }
            }
        }
        return results
    }
}

extension CIImage {
    func motionBlurred(radius: Double, angle: Double, croppedTo rect: CGRect? = nil) -> CIImage {
        clampedToExtent()
            .applyingFilter("CIMotionBlur", parameters: [kCIInputRadiusKey: radius, kCIInputAngleKey: angle])
            .cropped(to: rect ?? extent)
    }
}
