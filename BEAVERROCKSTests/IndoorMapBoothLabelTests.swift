import Testing
@testable import BEAVERROCKS
@testable import IndoorMapComponents

@MainActor
@Suite("지도 부스 레이블")
struct IndoorMapBoothLabelTests {
    @Test func 실제_배치에서_홀별_번호_범위와_두_파트너_스트립을_묶는다() async throws {
        let map = try await IndoorMap.loadSetec()
        let units = Dictionary(uniqueKeysWithValues: map.features.filter { $0.kind == .unit }
            .map { ($0.sourceID, $0.geometry) })
        let booths = EventBooth.mapBooths.compactMap { booth in
            units[booth.unitID].flatMap { IndoorMapBoothAnnotation(booth: booth, geometry: $0) }
        }
        #expect(booths.count == EventBooth.mapBooths.count)

        let layout = IndoorMapBoothLabelLayout(booths: booths)
        let ranges = layout.groups.filter { $0.zone != .partner }
        #expect(ranges.map(\.text).sorted() == ["B01 ~ B40", "R01 ~ R14", "Y01 ~ Y20", "Y21 ~ Y46"])
        for group in ranges {
            let hall: SetecExhibitionHall = ["R01 ~ R14", "Y21 ~ Y46"].contains(group.text) ? .second : .first
            let members = booths.filter {
                $0.booth.zone == group.zone && EventBooth.byCode[$0.booth.code]?.hall == hall
            }
            let latitudes = members.map(\.coordinate.latitude).sorted()
            let longitudes = members.map(\.coordinate.longitude).sorted()
            let south = try #require(latitudes.first)
            let north = try #require(latitudes.last)
            let west = try #require(longitudes.first)
            let east = try #require(longitudes.last)
            #expect((south...north).contains(group.coordinate.latitude))
            #expect((west...east).contains(group.coordinate.longitude))
        }
        let partners = layout.groups.filter { $0.zone == .partner }
        #expect(partners.map(\.text) == ["파트너 부스", "파트너 부스"])
        #expect(partners.first?.coordinate.longitude != partners.last?.coordinate.longitude)

        let indieWidths = booths.filter { [.blue, .yellow, .red].contains($0.booth.zone) }
            .map(\.widthInMapPoints).sorted()
        let partnerWidths = booths.filter { $0.booth.zone == .partner }.map(\.widthInMapPoints).sorted()
        let indieWidth = try #require(indieWidths.dropFirst(indieWidths.count / 2).first)
        let partnerWidth = try #require(partnerWidths.dropFirst(partnerWidths.count / 2).first)
        #expect(layout.level(at: 16.9 / indieWidth) == .overview)
        #expect(layout.level(at: 17.1 / indieWidth) == .individual)
        #expect(layout.level(at: 28.9 / partnerWidth) == .individual)
        #expect(layout.level(at: 29.1 / partnerWidth) == .partners)
    }

    @Test func 표시_단계에_따라_공통_텍스트와_번호를_바꾸고_강조한_번호는_유지한다() throws {
        let indie = try #require(EventBooth.byCode["B001"]?.mapBooth)
        let partner = try #require(EventBooth.byCode["P001"]?.mapBooth)
        let special = try #require(EventBooth.byCode["S001"]?.mapBooth)
        let other = try #require(EventBooth.byCode["O001"]?.mapBooth)
        typealias Level = IndoorMapBoothLabelLayout.Level

        #expect(Level.overview.label(for: indie, selected: false) == nil)
        #expect(Level.overview.label(for: indie, selected: true) == "1")
        #expect(Level.overview.label(for: special, selected: false) == "S1")
        #expect(Level.overview.label(for: other, selected: false) == "O1")
        #expect(Level.overview.showsGroup(.blue))
        #expect(Level.individual.label(for: indie, selected: false) == "1")
        #expect(Level.individual.label(for: partner, selected: false) == nil)
        #expect(Level.individual.label(for: partner, selected: true) == "P01")
        #expect(!Level.individual.showsGroup(.blue))
        #expect(Level.individual.showsGroup(.partner))
        #expect(Level.partners.label(for: partner, selected: false) == "P01")
        #expect(!Level.partners.showsGroup(.partner))
    }
}
