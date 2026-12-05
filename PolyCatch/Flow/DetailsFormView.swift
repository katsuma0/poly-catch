import SwiftUI
import CoreLocation
import PolyCatchCore

/// Species, length, and the story behind the fish.
struct DetailsFormView: View {
    @ObservedObject var draft: CatchDraft
    @ObservedObject var location: LocationFetcher
    let buildTitle: String
    let onBuild: () -> Void

    var body: some View {
        Form {
            Section {
                Picker(Copy.species, selection: $draft.species) {
                    ForEach(Species.allCases) { species in
                        Text(species.displayName).tag(species)
                    }
                }
                Text(draft.species.tagline)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }

            Section {
                HStack {
                    Text(Copy.lengthInches)
                    Spacer()
                    TextField("18.5", text: $draft.lengthInchesText)
                        .keyboardType(.decimalPad)
                        .multilineTextAlignment(.trailing)
                        .frame(maxWidth: 120)
                }
                Text(draft.lengthWasMeasured ? Copy.lengthMeasured : Copy.lengthManual)
                    .font(.footnote)
                    .foregroundStyle(.secondary)

                if let meters = draft.lengthMeters {
                    HStack {
                        Text(Copy.weightEstimate)
                        Spacer()
                        Text(UnitMath.poundsOunces(fromKilograms:
                            WeightEstimator.estimatedKilograms(species: draft.species, lengthMeters: meters)))
                            .font(Theme.body())
                            .foregroundStyle(Theme.accent)
                    }
                    Text(Copy.weightDisclaimer)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }

            Section {
                DatePicker(Copy.date, selection: $draft.caughtAt)
                HStack {
                    Text(Copy.location)
                    Spacer()
                    if let fix = location.location {
                        Text(String(format: "%.4f, %.4f", fix.coordinate.latitude, fix.coordinate.longitude))
                            .font(.footnote.monospacedDigit())
                            .foregroundStyle(.secondary)
                    } else {
                        Text(Copy.locationNone)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }
            }

            Section {
                TextField(Copy.lure, text: $draft.lure, prompt: Text(Copy.lurePlaceholder))
                TextField(Copy.weather, text: $draft.weather, prompt: Text(Copy.weatherPlaceholder))
                TextField(Copy.notes, text: $draft.notes, prompt: Text(Copy.notesPlaceholder), axis: .vertical)
                    .lineLimit(3...6)
            } header: {
                Text("\(Copy.lure), \(Copy.weather.lowercased()), \(Copy.notes.lowercased())")
            }

            Section {
                Button(buildTitle, action: onBuild)
                    .buttonStyle(ChunkyButtonStyle())
                    .disabled(draft.lengthMeters == nil)
                    .listRowBackground(Color.clear)
            }
        }
        .scrollContentBackground(.hidden)
        .background(Theme.background)
        .onAppear { location.request() }
    }
}
