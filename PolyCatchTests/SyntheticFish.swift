import Foundation
import PolyCatchCore

/// Draws a simple fish so tests don't need real photos.
/// Nose at `nose`, tail fork `length` pixels along `angle` radians.
struct SyntheticFish {
    let width: Int
    let height: Int
    let nose: Point2
    let length: Double
    let angle: Double
    var withHand = false

    static let backColor = RGB(r: 0.25, g: 0.45, b: 0.2)
    static let bellyColor = RGB(r: 0.85, g: 0.88, b: 0.75)
    static let background = RGB(r: 0.45, g: 0.32, b: 0.2)
    static let skin = RGB(r: 0.87, g: 0.66, b: 0.55)

    var fork: Point2 { nose + axis * length }
    var axis: Point2 { Point2(cos(angle), sin(angle)) }
    /// Points at the back (up in the image when angle is 0).
    var up: Point2 { Point2(sin(angle), -cos(angle)) }

    /// Half height of the fish at station t (fraction of fork length), as a fraction of length.
    /// Returns the allowed |h| range: inside when lower <= |h| <= upper.
    static func halfHeightRange(_ t: Double) -> (lower: Double, upper: Double)? {
        if t < 0 || t > 1.1 { return nil }
        if t < 0.82 { return (0, 0.2 * pow(sin(Double.pi * t / 0.9), 0.7)) }
        if t < 0.88 { return (0, 0.06) }
        let upper = 0.06 + (t - 0.88) / 0.22 * 0.16
        let lower = t > 1.0 ? (t - 1.0) / 0.1 * 0.12 : 0
        return (lower, upper)
    }

    func normalized(_ p: Point2) -> (t: Double, h: Double) {
        let d = p - nose
        return (d.dot(axis) / length, d.dot(up) / length)
    }

    func isFish(_ p: Point2) -> Bool {
        let n = normalized(p)
        guard let r = Self.halfHeightRange(n.t) else { return false }
        return abs(n.h) >= r.lower && abs(n.h) <= r.upper
    }

    func isHand(_ p: Point2) -> Bool {
        guard withHand else { return false }
        // A palm and thumb gripping the fish just behind the head.
        let center = nose + axis * (length * 0.35) - up * (length * 0.12)
        let d = p - center
        let local = Point2(d.dot(axis), d.dot(up))
        return abs(local.x) < length * 0.09 && abs(local.y) < length * 0.14
    }

    func render() -> (image: RGBAImage, mask: BinaryMask) {
        var image = RGBAImage(width: width, height: height, fill: Self.background)
        var mask = BinaryMask(width: width, height: height)
        for y in 0..<height {
            for x in 0..<width {
                let p = Point2(Double(x) + 0.5, Double(y) + 0.5)
                if isHand(p) {
                    image.setColor(x: x, y: y, Self.skin)
                } else if isFish(p) {
                    mask[x, y] = true
                    image.setColor(x: x, y: y, normalized(p).h > 0 ? Self.backColor : Self.bellyColor)
                }
            }
        }
        return (image, mask)
    }
}
