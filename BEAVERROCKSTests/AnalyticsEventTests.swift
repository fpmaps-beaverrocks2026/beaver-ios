import Foundation
import Testing
@testable import BEAVERROCKS

@MainActor
@Suite("Analytics 이벤트")
struct AnalyticsEventTests {
    @Test func 모든_이벤트_이름과_파라미터가_GA4_제한을_지킨다() {
        let review = makeReview()
        let events: [AnalyticsEvent] = AnalyticsEvent.Screen.allCases.map(AnalyticsEvent.screenView) + [
            .boothView(boothCode: "R001", gameNo: 1, source: .map),
            .search(term: "퍼즐", method: .text, resultCount: 1),
            .searchNoResult(term: "퍼즐", method: .text),
            .searchSelect(boothCode: "R001", position: 1),
            .mapFilterSelect(.genre, value: String(repeating: "가", count: 101)),
            .scanOpen,
            .scanSuccess(boothCode: "R001"),
            .scanClose,
            .routeStart(boothCode: "R001", startType: .scan),
            .routeEnd(boothCode: "R001", startType: .scan, outcome: .arrived),
            .boothVisited(boothCode: "R001", visited: true),
            .trailerPlay(gameNo: 1),
            .reviewRulesAgree(boothCode: "R001"),
            .reviewRulesLater(boothCode: "R001"),
            .reviewEditorOpen(boothCode: "R001", mode: .new, source: .boothDetail),
            .reviewSubmit(boothCode: "R001", mode: .edit, metrics: .init(review)),
            .reviewSubmitFail(boothCode: "R001", reason: .contentRejected),
            .reviewDelete(boothCode: "R001"),
            .reviewDeleteAll(count: 2),
            .reviewReport(.personalInformation, mailOpened: false),
            .authorBlock,
            .authorUnblock,
            .reviewFeedSort(.highestRated),
            .externalLinkOpen(.privacyPolicy),
        ]

        for event in events {
            let (name, parameters) = event.payload
            #expect(isGA4Name(name))
            #expect(parameters.count <= 10)
            for (key, value) in parameters {
                #expect(isGA4Name(key))
                if let text = value.firebaseValue as? String { #expect(text.count <= 100) }
            }
        }
        #expect(Set(events.map { $0.payload.name }).count == 25)
        #expect(AnalyticsEvent.mapFilterSelect(.genre, value: "퍼즐").payload.parameters == [
            "filter_type": .text("genre"),
            "filter_value": .text("퍼즐"),
        ])
        #expect(AnalyticsEvent.reviewSubmitFail(boothCode: "R001", reason: .contentRejected).payload.parameters["reason"] == .text("content_rejected"))
        #expect(AnalyticsEvent.reviewReport(.personalInformation, mailOpened: false).payload.parameters == [
            "reason": .text("personal_information"),
            "mail_opened": .integer(0),
        ])
    }

    @Test func 텍스트_검색어는_공백을_합치고_40자에서_자른다() {
        let term = " \t 보드  게임\n" + String(repeating: "가", count: 50)
        let expected = "보드 게임 " + String(repeating: "가", count: 34)
        #expect(AnalyticsEvent.search(term: term, method: .text, resultCount: 2).payload.parameters == [
            "search_term": .text(expected),
            "method": .text("text"),
            "result_count": .integer(2),
        ])
        #expect(AnalyticsEvent.searchNoResult(term: "12345", method: .text).payload.parameters["search_term"] == .text("12345"))
    }

    @Test(arguments: AnalyticsEvent.Screen.allCases)
    func 화면_이름과_짧은_클래스_이름을_함께_보낸다(screen: AnalyticsEvent.Screen) {
        let payload = AnalyticsEvent.screenView(screen).payload
        #expect(payload.name == "screen_view")
        #expect(payload.parameters == ["screen_name": .text(screen.rawValue), "screen_class": .text(screen.rawValue)])
    }

    @Test(arguments: ["user@example.com", "123456", "텍스트 １２３４５６", String(repeating: "가", count: 41) + "@", " \n\t "])
    func 개인정보_패턴과_빈_문자열은_검색어에서_제외한다(term: String) {
        #expect(AnalyticsEvent.search(term: term, method: .text, resultCount: 0).payload.parameters["search_term"] == nil)
        #expect(AnalyticsEvent.searchNoResult(term: term, method: .text).payload.parameters["search_term"] == nil)
    }

    @Test func 음성_검색에서_검색어를_제외한다() {
        #expect(AnalyticsEvent.search(term: "음성으로 받은 내용", method: .voice, resultCount: 0).payload.parameters == [
            "method": .text("voice"), "result_count": .integer(0),
        ])
        #expect(AnalyticsEvent.searchNoResult(term: "음성으로 받은 내용", method: .voice).payload.parameters == [
            "method": .text("voice"),
        ])
    }

    @Test func 평론에서는_본문과_닉네임_대신_길이_구간과_존재_여부를_보낸다() {
        let review = makeReview()
        let event = AnalyticsEvent.reviewSubmit(boothCode: "R001", mode: .new, metrics: .init(review))
        #expect(event.payload.parameters == [
            "booth_code": .text("R001"),
            "mode": .text("new"),
            "score": .integer(4),
            "tag_count": .integer(1),
            "text_length": .text("1_20"),
            "has_nickname": .integer(1),
            "monitor_consent": .integer(0),
        ])
        #expect([0, 1, 20, 21, 50, 51].map { AnalyticsEvent.TextLength(count: $0).rawValue }
                == ["0", "1_20", "1_20", "21_50", "21_50", "51_plus"])
    }

    private func isGA4Name(_ name: String) -> Bool {
        name.range(of: "^[a-z][a-z0-9_]{0,39}$", options: .regularExpression) != nil
            && !["firebase_", "google_", "ga_"].contains { name.hasPrefix($0) }
    }

    private func makeReview() -> Review {
        Review(gameNo: 1, score: 80, text: "수집하면 안 되는 본문", tags: [.fun], date: .distantPast,
               authorName: "수집하면 안 되는 닉네임")
    }
}
