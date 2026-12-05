import SwiftUI
import PolyCatchCore
import ExportStage

/// Fix a typo, change the species, or nudge the length after the fact.
/// If the length changes, the 3D trophy is rescaled to match.
struct EditCatchView: View {
    @Environment(\.dismiss) private var dismiss
    let record: CatchRecord
    let onSaved: () -> Void

    @State private var species: Species
    @State private var lengthText: String
    @State private var caughtAt: Date
    @State private var lure: String
    @State private var weather: String
    @State private var notes: String
    private let originalLengthText: String

    init(record: CatchRecord, onSaved: @escaping () -> Void) {
        self.record = record
        self.onSaved = onSaved
        let value = Units.metric ? record.lengthMeters * 100 : UnitMath.inches(fromMeters: record.lengthMeters)
        let text = String(format: "%.1f", value)
        _species = State(initialValue: record.species)
        _lengthText = State(initialValue: text)
        _caughtAt = State(initialValue: record.caughtAt)
        _lure = State(initialValue: record.lure)
        _weather = State(initialValue: record.weather)
        _notes = State(initialValue: record.notes)
        originalLengthText = text
    }

    private var lengthMeters: Double? {
        guard let value = Double(lengthText.replacingOccurrences(of: ",", with: ".")), value > 0 else { return nil }
        return Units.metric ? value / 100 : UnitMath.meters(fromInches: value)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    SpeciesPicker(selection: $species)
                        .listRowInsets(EdgeInsets(top: 8, leading: 0, bottom: 8, trailing: 0))
                } header: {
                    Text(Copy.species)
                }
                Section {
                    HStack {
                        Text(Units.metric ? Copy.lengthCentimeters : Copy.lengthInches)
                        Spacer()
                        TextField("18.5", text: $lengthText)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                            .frame(maxWidth: 120)
                    }
                    if let meters = lengthMeters {
                        RarityMeter(species: species, lengthMeters: meters)
                    }
                    DatePicker(Copy.date, selection: $caughtAt)
                }
                Section {
                    TextField(Copy.lure, text: $lure, prompt: Text(Copy.lurePlaceholder))
                    TextField(Copy.weather, text: $weather, prompt: Text(Copy.weatherPlaceholder))
                    TextField(Copy.notes, text: $notes, prompt: Text(Copy.notesPlaceholder), axis: .vertical)
                        .lineLimit(3...6)
                }
            }
            .scrollContentBackground(.hidden)
            .background(WaterBackground(bubbles: false))
            .navigationTitle(Copy.editTitle)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(Copy.cancel) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(Copy.save) { save() }
                        .disabled(lengthMeters == nil)
                        .fontWeight(.bold)
                }
            }
        }
        .preferredColorScheme(.dark)
    }

    private func save() {
        guard let newLength = lengthMeters else { return }
        let lengthChanged = lengthText != originalLengthText
        if lengthChanged {
            let ratio = Float(newLength / max(record.lengthMeters, 1e-6))
            if var mesh = record.mesh, abs(ratio - 1) > 1e-4 {
                mesh.positions = mesh.positions.map { $0 * ratio }
                record.meshData = try? mesh.encoded()
                record.thumbnailData = TrophyScene.snapshot(fish: mesh, size: 400)?.pngData()
            }
            record.lengthMeters = newLength
            record.lengthSource = "manual"
        }
        record.speciesRaw = species.rawValue
        record.estimatedWeightKg = WeightEstimator.estimatedKilograms(species: species, lengthMeters: record.lengthMeters)
        record.caughtAt = caughtAt
        record.lure = lure
        record.weather = weather
        record.notes = notes
        Haptics.success()
        SoundFX.coin.play(volume: 0.5)
        onSaved()
        dismiss()
    }
}
