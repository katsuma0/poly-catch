import SwiftUI
import PolyCatchCore
import CaptureStage
import MaskingStage
import KeypointStage
import TrophyPipeline

/// Debug screen. Runs the whole pipeline on bundled sample fish so you can
/// test everything in the simulator without a real catch.
struct TestTankView: View {
    @Environment(\.dismiss) private var dismiss
    @StateObject private var runner = TestTankRunner()
    @State private var editorSample: SampleFish?

    var body: some View {
        NavigationStack {
            ZStack {
                WaterBackground(bubbles: false)
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        Text(Copy.testTankHint)
                            .font(Theme.body(15))
                            .foregroundStyle(.secondary)

                        if runner.samples.isEmpty {
                            Text(Copy.testTankNoSamples).font(Theme.body())
                        }

                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 12) {
                                ForEach(runner.samples) { sample in
                                    Button {
                                        Haptics.tap()
                                        SoundFX.pop.play(volume: 0.4)
                                        Task {
                                            await runner.run(sample)
                                            Haptics.success()
                                            SoundFX.coin.play(volume: 0.5)
                                        }
                                    } label: {
                                        VStack {
                                            Image(uiImage: sample.image)
                                                .resizable()
                                                .scaledToFill()
                                                .frame(width: 120, height: 80)
                                                .clipShape(RoundedRectangle(cornerRadius: 10))
                                            Text(sample.species.displayName)
                                                .font(.caption.weight(.bold))
                                        }
                                        .padding(6)
                                        .background(RoundedRectangle(cornerRadius: 14)
                                            .fill(runner.current?.sample.id == sample.id ? Theme.accent.opacity(0.4) : Theme.card))
                                    }
                                    .buttonStyle(SquishyButtonStyle())
                                    .disabled(runner.isRunning)
                                }
                            }
                        }

                        if runner.isRunning {
                            ProgressView(Copy.buildingSteps[0])
                                .transition(.opacity)
                        }

                        if let result = runner.current {
                            resultView(result)
                                .id(result.sample.id + "\(result.mesh.triangleCount)")
                                .transition(.asymmetric(insertion: .move(edge: .bottom).combined(with: .opacity),
                                                        removal: .opacity))
                        }
                    }
                    .padding()
                    .animation(.spring(response: 0.5, dampingFraction: 0.8), value: runner.isRunning)
                }
            }
            .navigationTitle(Copy.testTank)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(Copy.back) { dismiss() }
                }
            }
            .fullScreenCover(item: $editorSample) { sample in
                NewCatchFlowView(preloaded: CaptureResult(image: sample.cgImage, depth: nil), species: sample.species)
            }
        }
        .preferredColorScheme(.dark)
    }

    @ViewBuilder
    private func resultView(_ r: TestTankResult) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Stage times").font(Theme.body())
            let slowest = max(r.timings.map(\.milliseconds).max() ?? 1, 1)
            ForEach(r.timings) { timing in
                VStack(alignment: .leading, spacing: 3) {
                    HStack {
                        Text(timing.name)
                        Spacer()
                        Text(String(format: "%.0f ms", timing.milliseconds)).monospacedDigit()
                    }
                    .font(.footnote.weight(.semibold))
                    XPBar(progress: timing.milliseconds / slowest, height: 8)
                }
            }
            Text("Segmenter: \(r.usedVision ? "Vision" : "color fallback"), \(r.regionCount) regions, \(r.mesh.triangleCount) triangles")
                .font(.footnote)
                .foregroundStyle(.secondary)

            HStack(spacing: 10) {
                stageImage(r.overlay, title: "Mask")
                stageImage(r.keypointImage, title: "Keypoints")
            }
            TrophyViewer(mesh: r.mesh)
                .frame(height: 300)

            Button(Copy.testTankEdit) { editorSample = r.sample }
                .buttonStyle(ChunkyButtonStyle())
        }
    }

    private func stageImage(_ image: CGImage?, title: String) -> some View {
        VStack {
            if let image {
                Image(decorative: image, scale: 1)
                    .resizable()
                    .scaledToFit()
                    .clipShape(RoundedRectangle(cornerRadius: 8))
            }
            Text(title).font(.caption)
        }
        .frame(maxWidth: .infinity)
    }
}

struct SampleFish: Identifiable {
    let id: String
    let image: UIImage
    let cgImage: CGImage
    let species: Species

    /// Guesses species from the file name (sample_bass.jpg and so on).
    static func species(forName name: String) -> Species {
        let n = name.lowercased()
        if n.contains("pike") { return .northernPike }
        if n.contains("walleye") { return .walleye }
        if n.contains("trout") { return .rainbowTrout }
        return .largemouthBass
    }

    static func typicalLength(_ species: Species) -> Double {
        switch species {
        case .largemouthBass: return 0.45
        case .northernPike: return 0.8
        case .walleye: return 0.55
        case .rainbowTrout: return 0.5
        }
    }

    static func loadAll(bundle: Bundle = .main) -> [SampleFish] {
        var urls: [URL] = []
        for ext in ["jpg", "jpeg", "png"] {
            urls += bundle.urls(forResourcesWithExtension: ext, subdirectory: nil) ?? []
            urls += bundle.urls(forResourcesWithExtension: ext, subdirectory: "SampleFish") ?? []
        }
        var seen = Set<String>()
        return urls
            .filter { $0.lastPathComponent.hasPrefix("sample_") }
            .sorted { $0.lastPathComponent < $1.lastPathComponent }
            .compactMap { url in
                let name = url.lastPathComponent
                guard !seen.contains(name),
                      let image = UIImage(contentsOfFile: url.path),
                      let cg = PhotoImport.upright(image) else { return nil }
                seen.insert(name)
                return SampleFish(id: name, image: image, cgImage: cg, species: species(forName: name))
            }
    }
}

struct StageTiming: Identifiable {
    let name: String
    let milliseconds: Double
    var id: String { name }
}

struct TestTankResult {
    let sample: SampleFish
    let timings: [StageTiming]
    let usedVision: Bool
    let regionCount: Int
    let overlay: CGImage?
    let keypointImage: CGImage?
    let mesh: FishMesh
}

@MainActor
final class TestTankRunner: ObservableObject {
    @Published var samples: [SampleFish] = SampleFish.loadAll()
    @Published var current: TestTankResult?
    @Published var isRunning = false

    func run(_ sample: SampleFish) async {
        isRunning = true
        defer { isRunning = false }
        var timings: [StageTiming] = []
        func time<T>(_ name: String, _ work: () async -> T) async -> T {
            let start = Date()
            let value = await work()
            timings.append(StageTiming(name: name, milliseconds: Date().timeIntervalSince(start) * 1000))
            return value
        }

        guard let working = RGBAImage(cgImage: sample.cgImage, maxDimension: 768) else { return }
        let masking = await time("Masking") { await MaskingPipeline.prepare(photo: sample.cgImage, working: working) }
        let mask = masking.initialMask
        guard let keypoints = await time("Keypoints", { KeypointDetector.detect(in: mask) }) else { return }
        let input = TrophyInput(image: working, mask: mask, keypoints: keypoints, species: sample.species,
                                totalLengthMeters: SampleFish.typicalLength(sample.species), style: .current)
        let build = await time("Fit and color") {
            await Task.detached { TrophyBuilder.build(input) }.value
        }

        let overlay = MaskRendering.overlay(masking.regions, selection: masking.suggested, mask: mask)
        current = TestTankResult(
            sample: sample,
            timings: timings,
            usedVision: masking.usedVision,
            regionCount: masking.regions.allRegions.count,
            overlay: composite(working, overlay),
            keypointImage: drawKeypoints(working, keypoints),
            mesh: build.mesh
        )
    }

    private func composite(_ base: RGBAImage, _ overlay: RGBAImage) -> CGImage? {
        var out = base
        for i in 0..<(base.width * base.height) {
            let a = Double(overlay.pixels[i * 4 + 3]) / 255
            guard a > 0 else { continue }
            for k in 0..<3 {
                let src = Double(overlay.pixels[i * 4 + k]) // premultiplied
                let dst = Double(base.pixels[i * 4 + k])
                out.pixels[i * 4 + k] = UInt8(min(255, src + dst * (1 - a)))
            }
        }
        return out.makeCGImage()
    }

    private func drawKeypoints(_ base: RGBAImage, _ kp: FishKeypoints) -> CGImage? {
        var out = base
        let colors: [FishKeypoints.Kind: RGB] = [
            .nose: RGB(r: 0, g: 1, b: 0), .tailFork: RGB(r: 0, g: 0.5, b: 1), .dorsalTop: RGB(r: 1, g: 0.5, b: 0),
            .bellyBottom: RGB(r: 1, g: 1, b: 0), .eye: RGB(r: 1, g: 0.3, b: 0.7),
        ]
        for kind in FishKeypoints.Kind.allCases {
            let p = kp[kind]
            for dy in -5...5 {
                for dx in -5...5 where dx * dx + dy * dy <= 25 {
                    out.setColor(x: Int(p.x) + dx, y: Int(p.y) + dy, colors[kind] ?? .white)
                }
            }
        }
        return out.makeCGImage()
    }
}
