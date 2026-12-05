import SwiftUI
import SwiftData
import PolyCatchCore

/// Walks you from photo to trophy.
struct NewCatchFlowView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @AppStorage("lastSpecies") private var lastSpeciesRaw = Species.largemouthBass.rawValue
    @StateObject private var draft: CatchDraft
    @StateObject private var location = LocationFetcher()

    init() {
        let last = UserDefaults.standard.string(forKey: "lastSpecies") ?? ""
        _draft = StateObject(wrappedValue: CatchDraft(species: Species(rawValue: last) ?? .largemouthBass))
    }

    var body: some View {
        NavigationStack {
            DetailsFormView(draft: draft, location: location, buildTitle: Copy.buildTrophy) {
                save()
            }
            .navigationTitle(Copy.detailsTitle)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(Copy.cancel) { dismiss() }
                }
            }
        }
        .preferredColorScheme(.dark)
    }

    private func save() {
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
            notes: draft.notes
        )
        context.insert(record)
        lastSpeciesRaw = draft.species.rawValue
        dismiss()
    }
}
