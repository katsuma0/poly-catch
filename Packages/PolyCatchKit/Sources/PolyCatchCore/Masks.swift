import Foundation

/// A yes/no mask, row major, same size as the working image.
public struct BinaryMask: Equatable, Sendable {
    public let width: Int
    public let height: Int
    public var bits: [Bool]

    public init(width: Int, height: Int, bits: [Bool]) {
        precondition(bits.count == width * height, "Mask size mismatch")
        self.width = width
        self.height = height
        self.bits = bits
    }

    public init(width: Int, height: Int) {
        self.init(width: width, height: height, bits: [Bool](repeating: false, count: width * height))
    }

    public subscript(x: Int, y: Int) -> Bool {
        get {
            guard x >= 0, y >= 0, x < width, y < height else { return false }
            return bits[y * width + x]
        }
        set {
            guard x >= 0, y >= 0, x < width, y < height else { return }
            bits[y * width + x] = newValue
        }
    }

    public var count: Int { bits.reduce(0) { $0 + ($1 ? 1 : 0) } }
    public var isEmpty: Bool { !bits.contains(true) }

    public struct Box: Equatable, Sendable {
        public var minX: Int, minY: Int, maxX: Int, maxY: Int
        public var width: Int { maxX - minX + 1 }
        public var height: Int { maxY - minY + 1 }
    }

    public func boundingBox() -> Box? {
        var minX = Int.max, minY = Int.max, maxX = Int.min, maxY = Int.min
        for y in 0..<height {
            for x in 0..<width where bits[y * width + x] {
                minX = min(minX, x); maxX = max(maxX, x)
                minY = min(minY, y); maxY = max(maxY, y)
            }
        }
        return minX == Int.max ? nil : Box(minX: minX, minY: minY, maxX: maxX, maxY: maxY)
    }

    /// Labels 4-connected components. Returns per pixel component ids (0 = empty)
    /// and the pixel count of each component (index 0 unused).
    public func connectedComponents() -> (ids: [Int32], sizes: [Int]) {
        var ids = [Int32](repeating: 0, count: width * height)
        var sizes: [Int] = [0]
        var stack: [Int] = []
        var next: Int32 = 0
        func visit(_ n: Int) {
            if bits[n] && ids[n] == 0 {
                ids[n] = next
                stack.append(n)
            }
        }
        for start in 0..<(width * height) where bits[start] && ids[start] == 0 {
            next += 1
            var size = 0
            ids[start] = next
            stack.append(start)
            while let idx = stack.popLast() {
                size += 1
                let x = idx % width, y = idx / width
                if x > 0 { visit(idx - 1) }
                if x < width - 1 { visit(idx + 1) }
                if y > 0 { visit(idx - width) }
                if y < height - 1 { visit(idx + width) }
            }
            sizes.append(size)
        }
        return (ids, sizes)
    }

    /// Keeps only the biggest blob. Stray specks never become fish parts.
    public func largestComponent() -> BinaryMask {
        let (ids, sizes) = connectedComponents()
        guard sizes.count > 1 else { return self }
        var best = 1
        for i in 1..<sizes.count where sizes[i] > sizes[best] { best = i }
        let target = Int32(best)
        return BinaryMask(width: width, height: height, bits: ids.map { $0 == target })
    }

    /// Fills holes that aren't connected to the border (eyes, glare spots).
    public func fillingHoles() -> BinaryMask {
        var outside = [Bool](repeating: false, count: width * height)
        var stack: [Int] = []
        func seed(_ i: Int) {
            if !bits[i] && !outside[i] { outside[i] = true; stack.append(i) }
        }
        for x in 0..<width { seed(x); seed((height - 1) * width + x) }
        for y in 0..<height { seed(y * width); seed(y * width + width - 1) }
        while let idx = stack.popLast() {
            let x = idx % width, y = idx / width
            if x > 0 { seed(idx - 1) }
            if x < width - 1 { seed(idx + 1) }
            if y > 0 { seed(idx - width) }
            if y < height - 1 { seed(idx + width) }
        }
        return BinaryMask(width: width, height: height, bits: outside.map { !$0 })
    }

    public func eroded() -> BinaryMask { morph(keepIfAll: true) }
    public func dilated() -> BinaryMask { morph(keepIfAll: false) }

    private func morph(keepIfAll: Bool) -> BinaryMask {
        var out = [Bool](repeating: false, count: width * height)
        for y in 0..<height {
            for x in 0..<width {
                let c = self[x, y]
                let n = [self[x - 1, y], self[x + 1, y], self[x, y - 1], self[x, y + 1]]
                out[y * width + x] = keepIfAll ? (c && !n.contains(false)) : (c || n.contains(true))
            }
        }
        return BinaryMask(width: width, height: height, bits: out)
    }
}

/// Instance labels from segmentation. 0 means background.
public struct LabelMap: Sendable {
    public let width: Int
    public let height: Int
    public var labels: [UInt8]

    public init(width: Int, height: Int, labels: [UInt8]) {
        precondition(labels.count == width * height, "Label map size mismatch")
        self.width = width
        self.height = height
        self.labels = labels
    }

    public func label(x: Int, y: Int) -> UInt8 {
        guard x >= 0, y >= 0, x < width, y < height else { return 0 }
        return labels[y * width + x]
    }

    /// Every non-background label present.
    public var instanceLabels: [UInt8] {
        var seen = [Bool](repeating: false, count: 256)
        for l in labels { seen[Int(l)] = true }
        return (1..<256).filter { seen[$0] }.map { UInt8($0) }
    }

    public func pixelCount(of label: UInt8) -> Int {
        labels.reduce(0) { $0 + ($1 == label ? 1 : 0) }
    }

    /// Nearest neighbor resample to a new size.
    public func resized(width w: Int, height h: Int) -> LabelMap {
        guard w != width || h != height else { return self }
        var out = [UInt8](repeating: 0, count: w * h)
        for y in 0..<h {
            let sy = min(height - 1, y * height / h)
            for x in 0..<w {
                let sx = min(width - 1, x * width / w)
                out[y * w + x] = labels[sy * width + sx]
            }
        }
        return LabelMap(width: w, height: h, labels: out)
    }
}
