import Foundation

nonisolated enum AnalyticsEvent: Equatable, Sendable {
    enum Screen: String, CaseIterable, Sendable {
        case map, search, scan, route
        case boothDetail = "booth_detail"
        case reviewFeed = "review_feed"
        case reviewDetail = "review_detail"
        case reviewEditor = "review_editor"
        case myRecords = "my_records"
        case reviewSettings = "review_settings"
    }

    enum BoothSource: String, Sendable {
        case map, search, scan, records, list, route, other
        case reviewFeed = "review_feed"
    }

    enum EditorSource: String, Sendable {
        case boothDetail = "booth_detail"
        case reviewFeed = "review_feed"
    }

    enum EditorMode: String, Sendable {
        case new, edit

        init(isEditing: Bool) { self = isEditing ? .edit : .new }
    }

    enum SearchMethod: String, Sendable { case text, voice }
    enum MapFilter: String, Sendable { case genre, category, facility }
    enum RouteStart: String, Sendable { case scan, list, other }
    enum RouteEnd: String, Sendable { case arrived, closed, relocated }
    enum ReviewSort: String, Sendable {
        case latest
        case highestRated = "highest_rated"
    }

    enum LinkTarget: String, Sendable {
        case privacyPolicy = "privacy_policy"
        case communityRules = "community_rules"
        case supportEmail = "support_email"
        case officialGameSite = "official_game_site"
    }

    enum TextLength: String, Sendable {
        case empty = "0"
        case upTo20 = "1_20"
        case upTo50 = "21_50"
        case over50 = "51_plus"

        init(count: Int) {
            switch count {
            case 0: self = .empty
            case 1...20: self = .upTo20
            case 21...50: self = .upTo50
            default: self = .over50
            }
        }
    }

    // Only the length and nickname presence leave the review model.
    struct ReviewMetrics: Equatable, Sendable {
        let score: Int
        let tagCount: Int
        let textLength: TextLength
        let hasNickname: Bool
        let monitorConsent: Bool

        @MainActor
        init(_ review: Review) {
            score = min(5, max(1, review.stars))
            tagCount = review.tags.count
            textLength = TextLength(count: review.text.count)
            hasNickname = review.authorName?.isEmpty == false
            monitorConsent = review.monitorConsent == true
        }
    }

    enum Parameter: Equatable, Sendable {
        case text(String)
        case integer(Int)

        var firebaseValue: Any {
            switch self {
            case let .text(value): String(value.prefix(100))
            case let .integer(value): value
            }
        }
    }

    case screenView(Screen)
    case boothView(boothCode: String, gameNo: Int, source: BoothSource)
    case search(term: String?, method: SearchMethod, resultCount: Int)
    case searchNoResult(term: String?, method: SearchMethod)
    case searchSelect(boothCode: String, position: Int)
    case mapFilterSelect(MapFilter, value: String)
    case scanOpen
    case scanSuccess(boothCode: String)
    case scanClose
    case routeStart(boothCode: String, startType: RouteStart)
    case routeEnd(boothCode: String, startType: RouteStart, outcome: RouteEnd)
    case boothVisited(boothCode: String, visited: Bool)
    case trailerPlay(gameNo: Int)
    case reviewRulesAgree(boothCode: String)
    case reviewRulesLater(boothCode: String)
    case reviewEditorOpen(boothCode: String, mode: EditorMode, source: EditorSource)
    case reviewSubmit(boothCode: String, mode: EditorMode, metrics: ReviewMetrics)
    case reviewSubmitFail(boothCode: String, reason: ReviewSaveError)
    case reviewDelete(boothCode: String)
    case reviewDeleteAll(count: Int)
    case reviewReport(ReviewReportReason, mailOpened: Bool)
    case authorBlock
    case authorUnblock
    case reviewFeedSort(ReviewSort)
    case externalLinkOpen(LinkTarget)

    @MainActor
    static func boothView(_ game: CatalogGame, source: BoothSource) -> Self {
        .boothView(boothCode: game.displayBooth, gameNo: game.no, source: source)
    }

    var payload: (name: String, parameters: [String: Parameter]) {
        switch self {
        case let .screenView(screen):
            ("screen_view", ["screen_name": .text(screen.rawValue), "screen_class": .text(screen.rawValue)])
        case let .boothView(code, number, source):
            ("booth_view", ["booth_code": .text(code), "game_no": .integer(number), "source": .text(source.rawValue)])
        case let .search(term, method, count):
            ("search", Self.searchParameters(term, method: method).merging(["result_count": .integer(count)]) { _, new in new })
        case let .searchNoResult(term, method):
            ("search_no_result", Self.searchParameters(term, method: method))
        case let .searchSelect(code, position):
            ("search_select", ["booth_code": .text(code), "position": .integer(position)])
        case let .mapFilterSelect(type, value):
            ("map_filter_select", ["filter_type": .text(type.rawValue), "filter_value": .text(value)])
        case .scanOpen:
            ("scan_open", [:])
        case let .scanSuccess(code):
            ("scan_success", ["booth_code": .text(code)])
        case .scanClose:
            ("scan_close", [:])
        case let .routeStart(code, startType):
            ("route_start", ["booth_code": .text(code), "start_type": .text(startType.rawValue)])
        case let .routeEnd(code, startType, outcome):
            ("route_end", ["booth_code": .text(code), "start_type": .text(startType.rawValue), "outcome": .text(outcome.rawValue)])
        case let .boothVisited(code, visited):
            ("booth_visited", ["booth_code": .text(code), "visited": .integer(visited ? 1 : 0)])
        case let .trailerPlay(number):
            ("trailer_play", ["game_no": .integer(number)])
        case let .reviewRulesAgree(code):
            ("review_rules_agree", ["booth_code": .text(code)])
        case let .reviewRulesLater(code):
            ("review_rules_later", ["booth_code": .text(code)])
        case let .reviewEditorOpen(code, mode, source):
            ("review_editor_open", ["booth_code": .text(code), "mode": .text(mode.rawValue), "source": .text(source.rawValue)])
        case let .reviewSubmit(code, mode, metrics):
            ("review_submit", [
                "booth_code": .text(code),
                "mode": .text(mode.rawValue),
                "score": .integer(metrics.score),
                "tag_count": .integer(metrics.tagCount),
                "text_length": .text(metrics.textLength.rawValue),
                "has_nickname": .integer(metrics.hasNickname ? 1 : 0),
                "monitor_consent": .integer(metrics.monitorConsent ? 1 : 0),
            ])
        case let .reviewSubmitFail(code, reason):
            ("review_submit_fail", ["booth_code": .text(code), "reason": .text(Self.saveErrorName(reason))])
        case let .reviewDelete(code):
            ("review_delete", ["booth_code": .text(code)])
        case let .reviewDeleteAll(count):
            ("review_delete_all", ["count": .integer(count)])
        case let .reviewReport(reason, mailOpened):
            ("review_report", [
                "reason": .text(reason == .personalInformation ? "personal_information" : reason.rawValue),
                "mail_opened": .integer(mailOpened ? 1 : 0),
            ])
        case .authorBlock:
            ("author_block", [:])
        case .authorUnblock:
            ("author_unblock", [:])
        case let .reviewFeedSort(sort):
            ("review_feed_sort", ["sort": .text(sort.rawValue)])
        case let .externalLinkOpen(target):
            ("external_link_open", ["target": .text(target.rawValue)])
        }
    }

    private static func searchParameters(_ term: String?, method: SearchMethod) -> [String: Parameter] {
        var parameters: [String: Parameter] = ["method": .text(method.rawValue)]
        guard method == .text, let term else { return parameters }
        let normalized = term.split(whereSeparator: \.isWhitespace).joined(separator: " ")
        guard !normalized.isEmpty, !normalized.contains("@") else { return parameters }
        var digitCount = 0
        for character in normalized {
            digitCount = character.isNumber ? digitCount + 1 : 0
            if digitCount == 6 { return parameters }
        }
        parameters["search_term"] = .text(String(normalized.prefix(40)))
        return parameters
    }

    private static func saveErrorName(_ error: ReviewSaveError) -> String {
        switch error {
        case .configuration: "configuration"
        case .permissionDenied: "permission_denied"
        case .unavailable: "unavailable"
        case .alreadySaving: "already_saving"
        case .unknown: "unknown"
        case .contentRejected: "content_rejected"
        }
    }
}
