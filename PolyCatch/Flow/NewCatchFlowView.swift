import SwiftUI
import SwiftData
import PolyCatchCore
import CaptureStage
import TrophyPipeline
import ExportStage

/// Walks you from photo to trophy, one "level" at a time.
struct NewCatchFlowView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Query private var existing: [CatchRecord]
    @AppStorage("lastSpecies") private var lastSpeciesRaw = Species.largemouthBass.rawValue
    @StateObject private var draft: CatchDraft
    @StateObject private var location = LocationFetcher()
    @State private var step: Step = .capture
    @State private var showReleaseNote = false
    @State private var buildFailed = false
    @State private var reveal: RevealInfo?

    enum Step: Int {
        case capture, mask, keypoints, details, building
    }

    /// - Parameter preloaded: skip the camera and start from this photo (used by the Test Tank).
    init(preloaded: CaptureResult? = nil, species: Species? = nil) {
        let last = UserDefaults.standard.string(forKey: "lastSpecies") ?? ""
        let draft = CatchDraft(species: species ?? Species(rawValue: last) ?? .largemouthBass)
        if let preloaded { draft.accept(preloaded) }
        _draft = StateObject(wrappedValue: draft)
        _step = State(initialValue: preloaded == nil ? .capture : .mask)
    }

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            // Drop the step screens once the reveal is up so the build screen's
            // tick loop (sound and haptics) stops under it.
            if reveal == nil {
                Group {
                    switch step {
                    case .capture:
                        CaptureView(onCapture: { result in
                            draft.accept(result)
                            showReleaseNote = true
                            go(.mask)
                        }, onCancel: { dismiss() })
                    case .mask:
                        stepContainer(title: Copy.maskTitle) {
                            MaskEditorView(draft: draft) { go(.keypoints) }
                        }
                    case .keypoints:
                        stepContainer(title: Copy.keypointTitle) {
                            KeypointEditorView(draft: draft) {
                                draft.measureLengthIfPossible()
                                go(.details)
                            }
                        }
                    case .details:
                        stepContainer(title: Copy.detailsTitle) {
                            DetailsFormView(draft: draft, location: location, buildTitle: Copy.buildTrophy) {
                                go(.building)
                            }
                        }
                    case .building:
                        BuildingView(failed: buildFailed) {
                            buildFailed = false
                            go(.keypoints)
                        }
                        .task { await build() }
                    }
                }
                .id(step)
                .transition(.asymmetric(
                    insertion: .move(edge: .trailing).combined(with: .opacity),
                    removal: .move(edge: .leading).combined(with: .opacity)
                ))
            }

            if let reveal {
                CatchRevealView(info: reveal) { dismiss() }
                    .transition(.opacity.combined(with: .scale(scale: 1.1)))
                    .zIndex(2)
            }
        }
        .preferredColorScheme(.dark)
        .overlay(alignment: .top) {
            if showReleaseNote {
                Text(Copy.captureRelease)
                    .font(Theme.body(15))
                    .padding(12)
                    .background(Capsule().fill(Theme.accent))
                    .padding(.top, 50)
                    .transition(.move(edge: .top).combined(with: .opacity))
                    .task {
                        try? await Task.sleep(nanoseconds: 2_500_000_000)
                        withAnimation { showReleaseNote = false }
                    }
            }
        }
    }

    private func go(_ next: Step) {
        Haptics.tap()
        SoundFX.whoosh.play(volume: 0.35)
        withAnimation(.spring(response: 0.45, dampingFraction: 0.85)) { step = next }
    }

    private func stepContainer<Content: View>(title: String, @ViewBuilder content: () -> Content) -> some View {
        NavigationStack {
            content()
                .navigationTitle(title)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button(Copy.cancel) { dismiss() }
                    }
                    ToolbarItem(placement: .principal) {
                        StepPips(current: step.rawValue, labels: Copy.stepLabels)
                    }
                }
        }
    }

    private func build() async {
        // Let the build animation breathe even when the math is instant.
        let started = Date()
        let result = await draft.buildTrophy()
        let remaining = 1.4 - Date().timeIntervalSince(started)
        if remaining > 0 {
            try? await Task.sleep(nanoseconds: UInt64(remaining * 1_000_000_000))
        }
        guard let result else {
            Haptics.warning()
            withAnimation { buildFailed = true }
            return
        }
        save(mesh: result.mesh)
    }

    private func save(mesh: FishMesh) {
        guard let meters = draft.lengthMeters else { return }
        let previous = existing.map(\.summary)
        let record = CatchRecord(
            caughtAt: draft.caughtAt,
            species: draft.species,
            lengthMeters: meters,
            lengthSource: draft.lengthWasMeasured ? "lidar" : "manual",
            latitude: location.location?.coordinate.latitude,
            longitude: location.location?.coordinate.longitude,
            lure: draft.lure,
            weather: draft.weather,
            notes: draft.notes,
            photoData: draft.photoJPEG(),
            meshData: try? mesh.encoded(),
            thumbnailData: TrophyScene.snapshot(fish: mesh, size: 400)?.pngData()
        )
        context.insert(record)
        lastSpeciesRaw = draft.species.rawValue

        let info = RevealInfo(mesh: mesh, catchSummary: record.summary, previous: previous)
        Haptics.success()
        withAnimation(.easeOut(duration: 0.35)) { reveal = info }
    }
}
