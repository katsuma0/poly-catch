import Foundation
import PolyCatchCore

/// Something you can tap on: a segmentation instance or an auto detected hand area.
public enum RegionID: Hashable, Sendable {
    case instance(UInt8)
    case hand(Int)
}

/// Everything the masking stage found in the photo. Input to the composer.
public struct MaskRegions: Sendable {
    public let labels: LabelMap
    public let handPolygons: [[Point2]]
    /// Rasterized hand polygons, same size as `labels`.
    public let handMasks: [BinaryMask]

    public init(labels: LabelMap, handPolygons: [[Point2]]) {
        self.labels = labels
        self.handPolygons = handPolygons
        self.handMasks = handPolygons.map { polygon in
            var mask = BinaryMask(width: labels.width, height: labels.height)
            let xs = polygon.map(\.x), ys = polygon.map(\.y)
            guard let minX = xs.min(), let maxX = xs.max(), let minY = ys.min(), let maxY = ys.max() else { return mask }
            let x0 = max(0, Int(minX)), x1 = min(labels.width - 1, Int(maxX.rounded(.up)))
            let y0 = max(0, Int(minY)), y1 = min(labels.height - 1, Int(maxY.rounded(.up)))
            guard x0 <= x1, y0 <= y1 else { return mask }
            for y in y0...y1 {
                for x in x0...x1 where Polygon2.contains(polygon, Point2(Double(x) + 0.5, Double(y) + 0.5)) {
                    mask[x, y] = true
                }
            }
            return mask
        }
    }

    public var width: Int { labels.width }
    public var height: Int { labels.height }

    public var allRegions: [RegionID] {
        labels.instanceLabels.map { RegionID.instance($0) } + handPolygons.indices.map { RegionID.hand($0) }
    }

    public func area(of region: RegionID) -> Int {
        switch region {
        case .instance(let label): return labels.pixelCount(of: label)
        case .hand(let i): return handMasks[i].count
        }
    }
}

/// Which regions you've marked as "not fish".
public struct MaskSelection: Equatable, Sendable {
    public var excluded: Set<RegionID>

    public init(excluded: Set<RegionID> = []) {
        self.excluded = excluded
    }

    public mutating func toggle(_ region: RegionID) {
        if excluded.contains(region) { excluded.remove(region) } else { excluded.insert(region) }
    }

    public func isExcluded(_ region: RegionID) -> Bool { excluded.contains(region) }
}

/// Turns regions plus your taps into the final fish mask.
public enum MaskComposer {
    /// The region under a tap. When a hand area and an instance overlap, the
    /// smaller one wins, since that's almost always what you meant.
    public static func region(at p: Point2, in regions: MaskRegions) -> RegionID? {
        let x = Int(p.x), y = Int(p.y)
        var candidates: [RegionID] = []
        for (i, mask) in regions.handMasks.enumerated() where mask[x, y] {
            candidates.append(.hand(i))
        }
        let label = regions.labels.label(x: x, y: y)
        if label != 0 { candidates.append(.instance(label)) }
        return candidates.min { regions.area(of: $0) < regions.area(of: $1) }
    }

    /// Included instances minus excluded hand areas, holes filled, biggest blob kept.
    public static func compose(_ regions: MaskRegions, selection: MaskSelection) -> BinaryMask {
        let w = regions.width, h = regions.height
        var keep = [Bool](repeating: false, count: 256)
        for label in regions.labels.instanceLabels where !selection.isExcluded(.instance(label)) {
            keep[Int(label)] = true
        }
        var bits = regions.labels.labels.map { keep[Int($0)] }
        for (i, hand) in regions.handMasks.enumerated() where selection.isExcluded(.hand(i)) {
            for idx in 0..<(w * h) where hand.bits[idx] { bits[idx] = false }
        }
        let mask = BinaryMask(width: w, height: h, bits: bits)
        guard !mask.isEmpty else { return mask }
        return mask.fillingHoles().largestComponent()
    }

    /// A smart starting point: hide every hand area and any instance that's mostly
    /// hand or looks like skin.
    public static func suggestedSelection(for regions: MaskRegions, image inputImage: RGBAImage?) -> MaskSelection {
        // Colors only count when the image lines up with the label map.
        let image = (inputImage?.width == regions.width && inputImage?.height == regions.height) ? inputImage : nil
        var selection = MaskSelection()
        for i in regions.handPolygons.indices { selection.excluded.insert(.hand(i)) }

        let labels = regions.labels.instanceLabels
        let areas = Dictionary(uniqueKeysWithValues: labels.map { ($0, regions.labels.pixelCount(of: $0)) })
        let largest = labels.max { (areas[$0] ?? 0) < (areas[$1] ?? 0) }

        for label in labels {
            let total = max(1, areas[label] ?? 1)
            var inHand = 0
            var sum = RGB.black
            for idx in 0..<regions.labels.labels.count where regions.labels.labels[idx] == label {
                if regions.handMasks.contains(where: { $0.bits[idx] }) { inHand += 1 }
                if let image {
                    let c = image.color(x: idx % image.width, y: idx / image.width)
                    sum = RGB(r: sum.r + c.r, g: sum.g + c.g, b: sum.b + c.b)
                }
            }
            let handShare = Double(inHand) / Double(total)
            let mean = RGB(r: sum.r / Double(total), g: sum.g / Double(total), b: sum.b / Double(total))
            let skin = image != nil && label != largest && SkinTone.looksLikeSkin(mean)
            if handShare > 0.4 || skin {
                selection.excluded.insert(.instance(label))
            }
        }

        // Never hide everything. If the suggestion wipes the fish, back off.
        if compose(regions, selection: selection).isEmpty {
            selection.excluded = selection.excluded.filter {
                if case .hand = $0 { return true }
                return false
            }
            if compose(regions, selection: selection).isEmpty { selection.excluded = [] }
        }
        return selection
    }
}

public enum SkinTone {
    /// A deliberately narrow skin test: warm, mid saturation, red clearly over green.
    public static func looksLikeSkin(_ c: RGB) -> Bool {
        let maxC = max(c.r, c.g, c.b), minC = min(c.r, c.g, c.b)
        guard maxC > 0.3 else { return false }
        let saturation = (maxC - minC) / maxC
        return c.r >= c.g && c.g >= c.b
            && (c.r - c.g) > 0.08
            && (c.r - c.b) > 0.12
            && saturation > 0.15 && saturation < 0.5
    }
}
