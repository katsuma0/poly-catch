import SwiftUI
import SwiftData
import PolyCatchCore
import CaptureStage
import TrophyPipeline
import ExportStage

/// Walks you from photo to trophy.
struct NewCatchFlowView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @AppStorage("lastSpecies") private var lastSpeciesRaw = Species.largemouthBass.rawValue
    @StateObject private var draft: CatchDraft
    @StateObject private var location = LocationFetcher()
    @State private var step: Step = .capture
    @State private var showReleaseNote = false
    @State private var buildFailed = false

    enum Step {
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
        Group {
            switch step {
            case .capture:
                CaptureView(onCapture: { result in
                    draft.accept(result)
                    showReleaseNote = true
                    step = .mask
                }, onCancel: { dismiss() })
            case .mask:
                stepContainer(title: Copy.maskTitle) {
                    MaskEditorView(draft: draft) { step = .keypoints }
                }
            case .keypoints:
                stepContainer(title: Copy.keypointTitle) {
                    KeypointEditorView(draft: draft) {
                        draft.measureLengthIfPossible()
                        step = .details
                    }
                }
            case .details:
                stepContainer(title: Copy.detailsTitle) {
                    DetailsFormView(draft: draft, location: location, buildTitle: Copy.buildTrophy) {
                        step = .building
                    }
                }
            case .building:
                BuildingView(failed: buildFailed) {
                    buildFailed = false
                    step = .keypoints
                }
                .task { await build() }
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

    private func stepContainer<Content: View>(title: String, @ViewBuilder content: () -> Content) -> some View {
        NavigationStack {
            content()
                .navigationTitle(title)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button(Copy.cancel) { dismiss() }
                    }
                }
        }
    }

    private func build() async {
        guard let result = await draft.buildTrophy() else {
            buildFailed = true
            return
        }
        save(mesh: result.mesh)
    }

    private func save(mesh: FishMesh) {
        guard let meters = draft.lengthMeters else { return }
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
        dismiss()
    }
}
