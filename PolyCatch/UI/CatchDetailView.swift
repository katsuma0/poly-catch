import SwiftUI
import SwiftData
import PolyCatchCore
import ExportStage

/// One trophy, up close.
struct CatchDetailView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    let record: CatchRecord
    @State private var confirmingDelete = false
    @State private var arURL: URL?
    @State private var mesh: FishMesh?

    var body: some View {
        ZStack {
            Theme.background
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    if let mesh {
                        TrophyViewer(mesh: mesh)
                            .frame(height: 340)
                        Button(Copy.viewInAR) { openAR(mesh) }
                            .buttonStyle(ChunkyButtonStyle())
                    } else {
                        Text(Copy.noModel)
                            .font(Theme.body())
                            .foregroundStyle(.secondary)
                    }
                    statsCard
                    if !record.lure.isEmpty || !record.weather.isEmpty || !record.notes.isEmpty {
                        notesCard
                    }
                    Button(Copy.deleteCatch, role: .destructive) { confirmingDelete = true }
                        .buttonStyle(ChunkyButtonStyle(color: .red.opacity(0.7)))
                }
                .padding()
            }
        }
        .navigationTitle(record.species.displayName)
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { if mesh == nil { mesh = record.mesh } }
        .fullScreenCover(isPresented: Binding(get: { arURL != nil }, set: { if !$0 { arURL = nil } })) {
            if let arURL {
                ARQuickLookView(url: arURL) { self.arURL = nil }
                    .ignoresSafeArea()
            }
        }
        .confirmationDialog(Copy.deleteConfirm, isPresented: $confirmingDelete, titleVisibility: .visible) {
            Button(Copy.deleteCatch, role: .destructive) {
                context.delete(record)
                dismiss()
            }
        }
    }

    private func openAR(_ mesh: FishMesh) {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("PolyCatch-\(record.id.uuidString).usdz")
        do {
            try USDZExporter.export(fish: mesh, to: url, withPedestal: true)
            arURL = url
        } catch {
            arURL = nil
        }
    }

    private var statsCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                stat(Copy.lengthLabel, UnitMath.inchesString(fromMeters: record.lengthMeters))
                Spacer()
                stat(Copy.weightLabel, UnitMath.poundsOunces(fromKilograms: record.estimatedWeightKg))
            }
            Text(record.lengthSource == "lidar" ? Copy.lengthMeasured : Copy.lengthManual)
                .font(.footnote)
                .foregroundStyle(.secondary)
            Text(Copy.weightDisclaimer)
                .font(.footnote)
                .foregroundStyle(.secondary)
            Divider()
            HStack {
                Text(record.caughtAt.formatted(date: .abbreviated, time: .shortened))
                Spacer()
                if let lat = record.latitude, let lon = record.longitude {
                    Text(String(format: "%.4f, %.4f", lat, lon))
                        .monospacedDigit()
                }
            }
            .font(.footnote)
            .foregroundStyle(.secondary)
        }
        .padding()
        .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Theme.card))
    }

    private var notesCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            if !record.lure.isEmpty { labeled(Copy.lure, record.lure) }
            if !record.weather.isEmpty { labeled(Copy.weather, record.weather) }
            if !record.notes.isEmpty { labeled(Copy.notes, record.notes) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Theme.card))
    }

    private func stat(_ title: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.caption).foregroundStyle(.secondary)
            Text(value).font(Theme.title(26)).foregroundStyle(Theme.accent)
        }
    }

    private func labeled(_ title: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.caption).foregroundStyle(.secondary)
            Text(value).font(Theme.body())
        }
    }
}
