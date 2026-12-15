import MapKit

/// SETEC 지도에서 상세 정보를 열 수 있는 행사 구역입니다.
public nonisolated enum SetecMapArea: CaseIterable, Equatable, Sendable {
    case creatorLounge, beaverFriendsLounge, mainStage, fgtZone, rewardZone, smilegateIndieHall

    public var unitID: UUID {
        switch self {
        case .creatorLounge: UUID(uuidString: "415465a4-3247-4734-a6cb-d7582ebb80e2")!
        case .beaverFriendsLounge: UUID(uuidString: "045a128e-0eaa-4f28-924f-20972342b4a1")!
        case .mainStage: UUID(uuidString: "31c47358-645c-4eb2-80c3-7efb373a130d")!
        case .fgtZone: UUID(uuidString: "72f793ed-7772-4aac-8444-b098ff1981ab")!
        case .rewardZone: UUID(uuidString: "a9f5e526-f411-472f-a5fa-5a63da5d1f6e")!
        case .smilegateIndieHall: UUID(uuidString: "978452d4-574b-47a5-a3ee-3eebc21213ef")!
        }
    }

    func selectionGeometry(for unit: IndoorMapGeometry, on floor: [IndoorMapElement]) -> IndoorMapGeometry {
        switch self {
        case .mainStage:
            // 무대 section은 객석과 무대 구조물을 모두 포함한다. 외곽의 구조물 홈을 펴서 마름모로 표시한다.
            let sectionID = UUID(uuidString: "32df2522-d542-4687-ad61-8391da23a902")!
            guard let section = floor.first(where: { $0.kind == .section && $0.sourceID == sectionID }) else {
                return unit
            }
            return Self.rectangularOutline(of: section.geometry)
        case .fgtZone:
            // 첫 변은 세로 방향이다. 아래쪽 경계를 기준으로 Figma 877:6608의 비율을 맞춘다.
            return Self.rectangularOutline(of: unit) { bounds in
                let length = bounds.height * 73 / 78
                return CGRect(x: bounds.maxX - length, y: bounds.minY, width: length, height: bounds.height)
            }
        case .rewardZone:
            // 첫 변은 가로 방향이다. 중심과 세로 길이를 기준으로 Figma 877:6612의 비율을 맞춘다.
            return Self.rectangularOutline(of: unit) { bounds in
                let width = bounds.height * 26 / 87
                return CGRect(x: bounds.midX - width / 2, y: bounds.minY, width: width, height: bounds.height)
            }
        default:
            return unit
        }
    }

    private static func rectangularOutline(of geometry: IndoorMapGeometry,
                                           fitting bounds: (CGRect) -> CGRect = { $0 }) -> IndoorMapGeometry {
        guard case .polygon(let rings) = geometry, let exterior = rings.first, exterior.count >= 3 else {
            return geometry
        }
        let points = exterior.map { MKMapPoint($0.clCoordinate) }
        let origin = points[0]
        let firstEdge = CGPoint(x: points[1].x - origin.x, y: points[1].y - origin.y)
        guard firstEdge != .zero else { return geometry }

        let alignToEdge = CGAffineTransform(rotationAngle: -atan2(firstEdge.y, firstEdge.x))
        let extent = points.reduce(CGRect.null) { rect, point in
            let local = CGPoint(x: point.x - origin.x, y: point.y - origin.y).applying(alignToEdge)
            return rect.union(CGRect(origin: local, size: .zero))
        }
        guard !extent.isEmpty else { return geometry }

        let rect = bounds(extent)
        let corners = [CGPoint(x: rect.minX, y: rect.minY), CGPoint(x: rect.maxX, y: rect.minY),
                       CGPoint(x: rect.maxX, y: rect.maxY), CGPoint(x: rect.minX, y: rect.maxY)]
        let alignToMap = alignToEdge.inverted()
        return .polygon([corners.map { corner in
            let local = corner.applying(alignToMap)
            let coordinate = MKMapPoint(x: origin.x + local.x, y: origin.y + local.y).coordinate
            return IndoorMapCoordinate(latitude: coordinate.latitude, longitude: coordinate.longitude)
        }])
    }

    public var title: String {
        switch self {
        case .creatorLounge: "크리에이터 라운지"
        case .beaverFriendsLounge: "비버프렌즈 라운지"
        case .mainStage: "메인 무대"
        case .fgtZone: "FGT존"
        case .rewardZone: "리워드존"
        case .smilegateIndieHall: "스마일게이트 인디관"
        }
    }

    var label: String {
        switch self {
        case .creatorLounge: "크리에이터\n라운지"
        case .beaverFriendsLounge: "비버프렌즈\n라운지"
        case .fgtZone: "FGT 존"
        case .rewardZone: "리워드 존"
        case .smilegateIndieHall: "스마일게이트\n인디관"
        default: title
        }
    }

    var selectionLabel: String {
        switch self {
        case .creatorLounge, .beaverFriendsLounge: title
        default: label
        }
    }
}
