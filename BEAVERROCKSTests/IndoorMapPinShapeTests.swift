import CoreGraphics
import IndoorMapComponents
import Testing

struct IndoorMapPinShapeTests {
    @Test(arguments: [
        CGRect(x: 0, y: 0, width: 16.5, height: 22.5),
        CGRect(x: 2, y: 3, width: 22, height: 30),
    ])
    func 핀은_머리와_꼬리가_이어진_하나의_닫힌_윤곽이다(frame: CGRect) {
        let path = IndoorMapPinShape.cgPath(in: frame)
        var starts: [CGPoint] = []
        var closedSubpathCount = 0
        path.applyWithBlock { elementPointer in
            let element = elementPointer.pointee
            switch element.type {
            case .moveToPoint: starts.append(element.points[0])
            case .closeSubpath: closedSubpathCount += 1
            default: break
            }
        }

        let tip = CGPoint(x: frame.midX, y: frame.maxY)
        #expect(starts == [tip])
        #expect(closedSubpathCount == 1)
        #expect(path.boundingBoxOfPath.maxY == tip.y)

        let radius = frame.width / 2
        let nearJoin = CGPoint(x: frame.midX, y: frame.minY + radius * 1.85)
        #expect(path.contains(nearJoin, using: .winding))
        #expect(IndoorMapPinShape().path(in: frame).contains(nearJoin))
    }
}
