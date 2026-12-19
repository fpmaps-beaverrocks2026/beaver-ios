import Foundation

/// 부스 하나에 남긴 평론. 부스마다 하나만 남기고, 다시 쓰면 덮어쓴다.
nonisolated struct Review: Codable, Equatable, Identifiable, Sendable {
    /// 평론한 게임(부스) 번호. 부스마다 하나이므로 식별자로 쓴다.
    let gameNo: Int
    /// 점수 (0~100).
    var score: Int
    /// 한 줄 평. 이전 버전에서 작성된 평론은 최대 200자다.
    var text: String
    /// 좋았던 점.
    var tags: [ReviewTag]
    /// 남긴 시각.
    var date: Date
    var authorName: String? = nil
    /// 행사 당일 비버롹스 앱 부스의 대형 모니터에 닉네임과 평론을 표시하는 데 대한 동의.
    var monitorConsent: Bool? = nil
    var saveReceipt: ReviewSaveReceipt? = nil

    var id: Int { gameNo }

    var displayAuthor: String { authorName.flatMap { $0.isEmpty ? nil : $0 } ?? "익명" }

    /// 점수에 따른 등급.
    var grade: ReviewGrade { ReviewGrade(score: score) }
}

/// Firestore가 저장 트랜잭션에 응답했다는 기기 내 기록.
nonisolated struct ReviewSaveReceipt: Codable, Equatable, Sendable {
    let projectID: String
    let reviewID: String

    var documentPath: String { "boothReviews/\(reviewID)" }

    init(projectID: String, reviewID: String) {
        self.projectID = projectID
        self.reviewID = reviewID
    }

    init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        projectID = try values.decode(String.self, forKey: .projectID)
        if let id = try values.decodeIfPresent(String.self, forKey: .reviewID) {
            reviewID = id
        } else {
            let legacy = try decoder.container(keyedBy: LegacyCodingKeys.self)
            let path = try legacy.decode(String.self, forKey: .documentPath)
            let prefix = "boothReviews/"
            guard path.hasPrefix(prefix), path.count > prefix.count else {
                throw DecodingError.dataCorruptedError(forKey: .documentPath, in: legacy,
                                                       debugDescription: "Expected a boothReviews document path.")
            }
            reviewID = String(path.dropFirst(prefix.count))
        }
    }

    private enum CodingKeys: String, CodingKey { case projectID, reviewID }
    private enum LegacyCodingKeys: String, CodingKey { case documentPath }
}

/// 서버가 저장한 평론과 해당 문서의 영수증.
nonisolated struct SavedReview: Equatable, Sendable {
    let review: Review
    let receipt: ReviewSaveReceipt
}

/// 점수 등급. 90 이상 걸작, 75 이상 호평, 50 이상 보통, 50 미만 혹평.
nonisolated enum ReviewGrade: Equatable, Sendable {
    case masterpiece, acclaimed, average, panned

    init(score: Int) {
        switch score {
        case 90...: self = .masterpiece
        case 75...: self = .acclaimed
        case 50...: self = .average
        default: self = .panned
        }
    }

    /// 등급 이름.
    var title: String {
        switch self {
        case .masterpiece: "걸작"
        case .acclaimed: "호평"
        case .average: "보통"
        case .panned: "혹평"
        }
    }

    /// 미리보기 카드에 붙는 한 줄 설명.
    var summary: String {
        switch self {
        case .masterpiece: "꼭 해 봐야 할 게임"
        case .acclaimed: "추천할 만한 게임"
        case .average: "한 번쯤 해 볼 만한 게임"
        case .panned: "아쉬운 점이 많은 게임"
        }
    }
}

/// 평론에 고를 수 있는 좋았던 점 (여러 개 선택).
nonisolated enum ReviewTag: String, Codable, CaseIterable, Identifiable, Sendable {
    case fun, graphics, sound, controls, story, originality

    var id: Self { self }

    /// 칩에 보여줄 이름.
    var title: String {
        switch self {
        case .fun: "재미"
        case .graphics: "그래픽"
        case .sound: "사운드"
        case .controls: "조작감"
        case .story: "스토리"
        case .originality: "독창성"
        }
    }
}
