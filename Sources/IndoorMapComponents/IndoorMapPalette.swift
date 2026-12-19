import UIKit

/// 벽, 복도, 계단처럼 장소의 종류에 따라 지도를 그릴 색을 고릅니다.
///
/// `IndoorMapView`가 층을 그릴 때 이곳의 색을 사용합니다.
/// 예를 들어 복도 색을 바꾸려면 이 파일의 `walkway` 값을 바꿉니다.
enum IndoorMapPalette {
    static let floor = gray(0x35)
    static let furniture = gray(0x55)
    static let wall = gray(0x59)
    static let openSpace = gray(0x20)
    static let privateSpace = gray(0x54)
    static let wallOutline = gray(0x1D)
    static let walkway = gray(0x20)
    static let stairsAndElevator = gray(0x54)
    static let opening = gray(0x62)
    static let restroom = gray(0x55)
    static let relaxZone = gray(0x20)
    static let gameZone = gray(0x20)
    /// 강조한 공간(고른 부스). 디자인 시스템 주요색(라임 500)과 같은 값입니다.
    static let highlight = UIColor(red: 0xDD / 255, green: 0xF5 / 255, blue: 0x3C / 255, alpha: 1)
    static let areaSelection = UIColor(red: 0xE5 / 255, green: 0x09 / 255, blue: 0x14 / 255, alpha: 1)

    static func apply(to style: inout IndoorOverlayStyle, feature: IndoorMapElement?) {
        style.strokeColor = wallOutline
        guard let feature else {
            style.fillColor = floor
            return
        }
        switch (feature.kind, feature.category?.lowercased()) {
        case (.opening, _):
            style.fillColor = .clear
            style.strokeColor = opening
        case (.unit, "structure"), (.fixture, "wall"):
            style.fillColor = wall
        case (.unit, "stairs"), (.unit, "stairway"), (.unit, "elevator"):
            style.fillColor = stairsAndElevator
        case (.unit, "walkway"):
            style.fillColor = walkway
        case (.unit, "opentobelow"):
            style.fillColor = openSpace
        case (.unit, "nonpublic"):
            style.fillColor = privateSpace
        case (.unit, "lounge"):
            style.fillColor = relaxZone
        case (.unit, "recreation"):
            style.fillColor = gameZone
        case (.unit, let category?) where category.hasPrefix("restroom") || category == "toilets":
            style.fillColor = restroom
        case (.fixture, "desk"), (.fixture, "furniture"):
            style.fillColor = furniture
        case (.unit, _), (.section, _):
            style.fillColor = floor
        default:
            break
        }
    }

    private static func gray(_ value: CGFloat) -> UIColor {
        UIColor(red: value / 255, green: value / 255, blue: value / 255, alpha: 1)
    }
}
