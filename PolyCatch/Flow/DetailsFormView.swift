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
                SpeciesPicker(selection: $draft.species)
                    .listRowInsets(EdgeInsets(top: 8, leading: 0, bottom: 8, trailing: 0))
                Text(draft.species.tagline)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .id(draft.species)
                    .transition(.opacity)
            } header: {
                Text(Copy.species)
            }

            if let meters = draft.lengthMeters {
                Section {
                    RarityMeter(species: draft.species, lengthMeters: meters)
                }
            }

            Section {
                HStack {
                    Text(Units.metric ? Copy.lengthCentimeters : Copy.lengthInches)
                    Spacer()
                    TextField(Units.metric ? "47.0" : "18.5", text: $draft.lengthInchesText)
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
                        Text(Units.weight(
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
