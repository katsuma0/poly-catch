import Foundation
import PolyCatchCore

/// Color based segmentation used when Vision isn't available (the simulator,
/// older phones). It models the background from the photo border, then splits
/// the foreground into color groups so a hand and a fish end up as separate taps.
public enum FallbackSegmenter {
    public static func segment(_ image: RGBAImage, colorGroups: Int = 3) -> LabelMap {
        let w = image.width, h = image.height
        let border = borderColors(image, ring: max(2, min(w, h) / 60))
        let bgCenters = KMeans.cluster(border, k: 3, iterations: 6)
        // Spread of the border around its own centers sets the threshold.
        var spread = 0.0
        for c in border { spread += bgCenters.map { $0.distance(to: c) }.min() ?? 0 }
        spread /= Double(max(1, border.count))
        let threshold = max(0.12, spread * 3)

        var fg = BinaryMask(width: w, height: h)
        for y in 0..<h {
            for x in 0..<w {
                let c = image.color(x: x, y: y)
                let d = bgCenters.map { $0.distance(to: c) }.min() ?? 1
                if d > threshold { fg[x, y] = true }
            }
        }
        fg = fg.eroded().dilated().fillingHoles()
        guard !fg.isEmpty else { return LabelMap(width: w, height: h, labels: [UInt8](repeating: 0, count: w * h)) }

        // Group foreground colors.
        var samples: [RGB] = []
        let step = max(1, Int((Double(fg.count) / 6000).squareRoot()))
        for y in stride(from: 0, to: h, by: step) {
            for x in stride(from: 0, to: w, by: step) where fg[x, y] {
                samples.append(image.color(x: x, y: y))
            }
        }
        let centers = KMeans.cluster(samples, k: colorGroups, iterations: 8)
        var group = [Int](repeating: -1, count: w * h)
        for y in 0..<h {
            for x in 0..<w where fg[x, y] {
                let c = image.color(x: x, y: y)
                var best = 0
                var bestD = Double.infinity
                for (i, center) in centers.enumerated() {
                    let d = center.distance(to: c)
                    if d < bestD { bestD = d; best = i }
                }
                group[y * w + x] = best
            }
        }
        group = majorityFilter(group, width: w, height: h, groups: centers.count)

        // Connected pieces of each color group become instances.
        var labels = [UInt8](repeating: 0, count: w * h)
        let minArea = max(20, w * h / 300)
        var nextLabel = 1
        for g in 0..<centers.count {
            let mask = BinaryMask(width: w, height: h, bits: group.map { $0 == g })
            let (ids, sizes) = mask.connectedComponents()
            var mapping = [Int32: UInt8]()
            for (id, size) in sizes.enumerated() where id > 0 && size >= minArea && nextLabel < 255 {
                mapping[Int32(id)] = UInt8(nextLabel)
                nextLabel += 1
            }
            for idx in 0..<(w * h) where ids[idx] != 0 {
                if let l = mapping[ids[idx]] { labels[idx] = l }
            }
        }
        // Small leftover specks inside the fish take a neighbor's label.
        for _ in 0..<3 {
            var changed = false
            for y in 0..<h {
                for x in 0..<w where labels[y * w + x] == 0 && fg[x, y] {
                    for (dx, dy) in [(-1, 0), (1, 0), (0, -1), (0, 1)] {
                        let nx = x + dx, ny = y + dy
                        guard nx >= 0, ny >= 0, nx < w, ny < h else { continue }
                        let l = labels[ny * w + nx]
                        if l != 0 { labels[y * w + x] = l; changed = true; break }
                    }
                }
            }
            if !changed { break }
        }
        return LabelMap(width: w, height: h, labels: labels)
    }

    static func borderColors(_ image: RGBAImage, ring: Int) -> [RGB] {
        var out: [RGB] = []
        let w = image.width, h = image.height
        let step = max(1, (w + h) / 400)
        for r in 0..<ring {
            for x in stride(from: 0, to: w, by: step) {
                out.append(image.color(x: x, y: r))
                out.append(image.color(x: x, y: h - 1 - r))
            }
            for y in stride(from: 0, to: h, by: step) {
                out.append(image.color(x: r, y: y))
                out.append(image.color(x: w - 1 - r, y: y))
            }
        }
        return out
    }

    static func majorityFilter(_ group: [Int], width w: Int, height h: Int, groups: Int) -> [Int] {
        var out = group
        var counts = [Int](repeating: 0, count: max(groups, 1))
        for y in 1..<max(1, h - 1) {
            for x in 1..<max(1, w - 1) where group[y * w + x] >= 0 {
                for i in 0..<counts.count { counts[i] = 0 }
                for dy in -1...1 {
                    for dx in -1...1 {
                        let g = group[(y + dy) * w + (x + dx)]
                        if g >= 0 { counts[g] += 1 }
                    }
                }
                var best = group[y * w + x]
                for i in 0..<counts.count where counts[i] > counts[best] { best = i }
                out[y * w + x] = best
            }
        }
        return out
    }
}

/// Tiny deterministic k-means for colors.
public enum KMeans {
    public static func cluster(_ colors: [RGB], k: Int, iterations: Int) -> [RGB] {
        guard !colors.isEmpty, k > 0 else { return [] }
        // Seed by luminance quantiles so results don't depend on randomness.
        let sorted = colors.sorted { $0.luminance < $1.luminance }
        var centers: [RGB] = (0..<k).map { i in
            sorted[min(sorted.count - 1, (2 * i + 1) * sorted.count / (2 * k))]
        }
        for _ in 0..<iterations {
            var sums = [RGB](repeating: .black, count: k)
            var counts = [Int](repeating: 0, count: k)
            for c in colors {
                var best = 0
                var bestD = Double.infinity
                for (i, center) in centers.enumerated() {
                    let d = center.distance(to: c)
                    if d < bestD { bestD = d; best = i }
                }
                sums[best] = RGB(r: sums[best].r + c.r, g: sums[best].g + c.g, b: sums[best].b + c.b)
                counts[best] += 1
            }
            for i in 0..<k where counts[i] > 0 {
                let n = Double(counts[i])
                centers[i] = RGB(r: sums[i].r / n, g: sums[i].g / n, b: sums[i].b / n)
            }
        }
        return centers
    }
}
