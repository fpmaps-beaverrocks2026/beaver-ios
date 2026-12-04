import CoreGraphics
import CoreImage
import Foundation
import Testing
@testable import BEAVERROCKS

/// 신뢰도 · 위치를 지정할 수 있는 OCR 줄 하나.
private func ocrLine(_ text: String, confidence: Float = 1, box: CGRect = CGRect(x: 0.1, y: 0.1, width: 0.6, height: 0.08)) -> OCRLine {
    OCRLine(candidates: [OCRCandidate(text: text, confidence: confidence)], box: box)
}

/// 리팩터링 전후로 매칭 점수 · 근거 형식 · 판정이 그대로인지 고정해 두는 테스트.
@MainActor
@Suite("기존 동작 고정 (리팩터링 검증)")
struct CharacterizationTests {
    let matcher = TitleMatcher(catalog: .bundled)

    // MARK: - 정규화 및 카탈로그 보조

    @Test func 회사_형태_표기를_대소문자_구분_없이_제거한다() {
        #expect(TextNormalizer.strippingCompanyWords("(주)팀타파스") == "팀타파스")
        #expect(TextNormalizer.strippingCompanyWords("주식회사 브라키오 Co., Ltd.") == "브라키오")
        #expect(TextNormalizer.strippingCompanyWords("Indie Corp.") == "Indie")
    }

    @Test func 두_글자_묶음은_순서를_유지하고_한_글자_이하는_비운다() {
        #expect(TextNormalizer.bigrams([]).isEmpty)
        #expect(TextNormalizer.bigrams([42]).isEmpty)
        let pairs = TextNormalizer.bigrams([10, 20, 30])
        #expect(pairs == [UInt64(10) << 32 | 20, UInt64(20) << 32 | 30])
    }

    @Test func 카탈로그_사용자_단어_목록은_정렬되고_부제_앞부분을_포함한다() {
        let words = Catalog.bundled.customWords
        #expect(!words.isEmpty)
        #expect(words == words.sorted())
        #expect(words.contains("더 코마 3: 블러드라인"))
        #expect(words.contains("더 코마 3"))
        #expect(words.contains("드보라 스튜디오"))
    }

    // MARK: - 매칭 상세 결과 및 표시 문구

    @Test func 제목_팀_부스번호가_모두_맞으면_상세_근거와_표시_항목을_채운다() {
        let titleBox = CGRect(x: 0.12, y: 0.24, width: 0.7, height: 0.09)
        let input = [
            ocrLine("BEAVERROCKS 2026", box: CGRect(x: 0.1, y: 0.05, width: 0.5, height: 0.05)),
            ocrLine("모듈 버서크", box: titleBox),
            ocrLine("스튜디오 브라키오", box: CGRect(x: 0.1, y: 0.4, width: 0.5, height: 0.06)),
            ocrLine("25", box: CGRect(x: 0.8, y: 0.05, width: 0.1, height: 0.06)),
        ]
        let result = matcher.match(input)
        #expect(result.verdict == .accepted)
        #expect(result.accepted.count == 1)

        guard let match = result.accepted.first else {
            Issue.record("확정된 게임이 있어야 한다")
            return
        }
        #expect(match.game.no == 25)
        #expect(match.score == 1.0)
        #expect(match.titleScore == 1.0)
        #expect(match.percent == 100)
        #expect(match.lineIndex == 1)
        #expect(match.box == titleBox)
        #expect(match.corroborated == true)
        #expect(match.titleEvidenceLength == TextNormalizer.scalars("모듈 버서크").count)
        #expect(match.evidence == ["제목 1.00: 모듈 버서크", "팀 1.00", "부스 번호"])
    }

    @Test func 제목_없이_팀_부스_소개로_확정된_경우의_근거_형식을_유지한다() {
        let input = [
            ocrLine("White Babel Games"),
            ocrLine("98"),
            ocrLine("중국 설화의 만화풍 미스터리 속에서 단서를 바탕으로 불가능해 보이는 살인 사건을 해결하세요."),
        ]
        let result = matcher.match(input)
        guard let match = result.accepted.first else {
            Issue.record("98번 게임이 확정되어야 한다")
            return
        }
        #expect(match.game.no == 98)
        #expect(match.titleScore == 0)
        #expect(match.percent == 80)
        #expect(match.lineIndex == nil)
        #expect(match.box == nil)
        #expect(match.corroborated == false)
        #expect(match.evidence == ["팀 1.00 (제목 없음)", "부스 번호", "소개 1.00"])
    }

    @Test func 같은_줄에서_경쟁하는_두_후보는_점수_차이가_작으면_확정하지_않는다() {
        let g1 = CatalogGame(
            no: 1, titleKo: "스타 라이트 어드벤처", titleEn: "Star Light Adventure",
            teamKo: "알파", teamEn: "Alpha", country: "한국", platform: "PC",
            genres: ["액션"], coreKo: "첫 번째 설명 문장입니다.", descKo: "", youtubeId: nil,
            childFriendly: true, art: "art-001.jpg", aliases: []
        )
        let g2 = CatalogGame(
            no: 2, titleKo: "스타 라이트 어드벤쳐", titleEn: "Star Light Adventures",
            teamKo: "베타", teamEn: "Beta", country: "한국", platform: "PC",
            genres: ["액션"], coreKo: "두 번째 설명 문장입니다.", descKo: "", youtubeId: nil,
            childFriendly: true, art: "art-002.jpg", aliases: []
        )
        let customCatalog = Catalog(
            version: 1, eventName: "BEAVERROCKS 2026",
            matching: Catalog.bundled.matching, games: [g1, g2]
        )
        let customMatcher = TitleMatcher(catalog: customCatalog)
        let result = customMatcher.match([ocrLine("스타 라이트 어드벤처")])
        #expect(result.accepted.isEmpty)
        #expect(result.verdict == .ambiguous)
        #expect(result.ranked.count == 2)
    }

    // MARK: - 프레임 합치기

    @Test func 프레임_합치기는_최대_프레임_수를_지키고_최신_줄_위치를_우선한다() {
        var fusion = FrameFusion(window: 0.8, maxFrames: 3)
        let t0 = Date(timeIntervalSinceReferenceDate: 100)
        let oldBox = CGRect(x: 0.1, y: 0.1, width: 0.5, height: 0.08)
        let newBox = CGRect(x: 0.2, y: 0.3, width: 0.5, height: 0.08)

        _ = fusion.add([ocrLine("첫 프레임")], at: t0)
        #expect(!fusion.hasHistory)

        _ = fusion.add([ocrLine("모듈 버서크", box: oldBox)], at: t0.addingTimeInterval(0.1))
        #expect(fusion.hasHistory)

        _ = fusion.add([ocrLine("스튜디오 브라키오")], at: t0.addingTimeInterval(0.2))
        let fused = fusion.add([ocrLine("모듈 버서크", box: newBox)], at: t0.addingTimeInterval(0.3))

        // 4번째 프레임이 들어오면 1번째("첫 프레임")는 빠지고, 중복 줄은 최신 프레임의 박스를 유지한다.
        #expect(!fused.map(\.text).contains("첫 프레임"))
        #expect(fused.first { $0.text == "모듈 버서크" }?.box == newBox)
        #expect(fused.map(\.text).contains("스튜디오 브라키오"))
    }

    @Test func 한_프레임씩_나눠_읽힌_단서를_합치면_확정으로_승격된다() {
        var fusion = FrameFusion()
        let t0 = Date(timeIntervalSinceReferenceDate: 200)

        _ = fusion.add([ocrLine("White Babel Games")], at: t0)
        _ = fusion.add([ocrLine("98")], at: t0.addingTimeInterval(0.2))
        let thirdLine = [ocrLine("중국 설화의 만화풍 미스터리 속에서 단서를 바탕으로 불가능해 보이는 살인 사건을 해결하세요.")]
        let singleResult = matcher.match(thirdLine)
        #expect(singleResult.verdict == .none)

        let fusedLines = fusion.add(thirdLine, at: t0.addingTimeInterval(0.4))
        let fusedResult = matcher.match(fusedLines)
        #expect(fusedResult.verdict == .accepted)
        #expect(fusedResult.accepted.map(\.game.no) == [98])
    }

    // MARK: - 좌표 변환 및 인식기 설정

    @Test func 잘라낸_영역의_박스를_원본_정규화_좌표로_되돌린다() {
        let region = CGRect(x: 0.1, y: 0.2, width: 0.4, height: 0.5)
        let cropped = [ocrLine("테스트", box: CGRect(x: 0.25, y: 0.5, width: 0.5, height: 0.2))]
        let mapped = ImageEnhancer.mapBack(cropped, from: region)
        let box = try! #require(mapped.first?.box)
        #expect(abs(box.minX - 0.2) < 1e-9)
        #expect(abs(box.minY - 0.45) < 1e-9)
        #expect(abs(box.width - 0.2) < 1e-9)
        #expect(abs(box.height - 0.1) < 1e-9)
    }

    @Test func 화면_비율_맞춤과_채움에_맞춰_정규화_좌표를_뷰_좌표로_바꾼다() {
        let normalized = CGRect(x: 0.25, y: 0.5, width: 0.5, height: 0.25)

        // 카메라 모드 (aspect fill): 1080×1920 이미지를 360×360 정사각형에 채움 → 360×640, y 원점 -140
        let filled = ImageGeometry.viewRect(
            for: normalized, imageSize: CGSize(width: 1080, height: 1920),
            in: CGSize(width: 360, height: 360), fill: true
        )
        #expect(filled == CGRect(x: 90, y: 180, width: 180, height: 160))

        // 데모 모드 (aspect fit): 1200×600 이미지를 300×300 정사각형에 맞춤 → 300×150, y 원점 75
        let fitted = ImageGeometry.viewRect(
            for: CGRect(x: 0.1, y: 0.2, width: 0.5, height: 0.4),
            imageSize: CGSize(width: 1200, height: 600),
            in: CGSize(width: 300, height: 300), fill: false
        )
        #expect(fitted == CGRect(x: 30, y: 105, width: 150, height: 60))

        // 크기가 0이면 빈 사각형
        #expect(ImageGeometry.viewRect(for: normalized, imageSize: .zero, in: CGSize(width: 100, height: 100), fill: true) == .zero)
    }

    @Test func 인식기_관심_영역_해제_복사본은_나머지_설정을_유지한다() {
        var recognizer = TextRecognizer(customWords: ["모듈 버서크"], minimumTextHeight: 0.02, usesLanguageCorrection: false)
        recognizer.regionOfInterest = CGRect(x: 0, y: 0.2, width: 1, height: 0.6)
        let copy = recognizer.withoutRegionOfInterest
        #expect(copy.regionOfInterest == nil)
        #expect(copy.customWords == ["모듈 버서크"])
        #expect(copy.minimumTextHeight == 0.02)
        #expect(copy.usesLanguageCorrection == false)
    }

    @Test func 글자_영역_확대는_너무_작은_조각을_거르고_경계를_넘지_않는다() throws {
        #expect(ImageEnhancer.textRegion(of: []) == nil)
        let padded = try #require(ImageEnhancer.textRegion(of: [
            ocrLine("테스트", box: CGRect(x: 0.02, y: 0.22, width: 0.5, height: 0.1)),
        ]))
        let roi = CGRect(x: 0, y: 0.2, width: 1, height: 0.6)
        let clamped = padded.intersection(roi)
        #expect(clamped.minX >= roi.minX)
        #expect(clamped.minY >= roi.minY)
        #expect(clamped.maxX <= roi.maxX)
        #expect(clamped.maxY <= roi.maxY)

        let source = CIImage(color: .white).cropped(to: CGRect(x: 0, y: 0, width: 200, height: 200))
        // 32×16px 미만으로 잘리면 nil
        #expect(ImageEnhancer.enhance(source, region: CGRect(x: 0, y: 0, width: 0.05, height: 0.05), sharpen: false) == nil)
        let enhanced = try #require(ImageEnhancer.enhance(source, region: clamped, sharpen: true, targetWidth: 300))
        #expect(enhanced.image.width >= 200)
        #expect(enhanced.region.minY >= roi.minY - 0.01)
    }
}
