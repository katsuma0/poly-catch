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
    @State private var exports: ExportFiles?
    @State private var showPhoto = false
    @State private var appeared = false
    @State private var editing = false
    @State private var card: UIImage?

    var body: some View {
        ZStack {
            WaterBackground()
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    header
                        .popIn(appeared)
                    if let mesh {
                        ZStack {
                            if showPhoto, let data = record.photoData, let image = UIImage(data: data) {
                                Image(uiImage: image)
                                    .resizable()
                                    .scaledToFit()
                                    .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                                    .frame(height: 340)
                                    .transition(.asymmetric(insertion: .scale(scale: 0.8).combined(with: .opacity),
                                                            removal: .opacity))
                            } else {
                                TrophyViewer(mesh: mesh)
                                    .frame(height: 340)
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 20, style: .continuous)
                                            .strokeBorder(record.rarity.gradient, lineWidth: record.rarity == .common ? 0 : 2)
                                    )
                                    .shadow(color: record.rarity.color.opacity(0.4), radius: 16)
                                    .transition(.asymmetric(insertion: .scale(scale: 0.8).combined(with: .opacity),
                                                            removal: .opacity))
                            }
                        }
                        .overlay(alignment: .topTrailing) {
                            if record.photoData != nil {
                                Button {
                                    Haptics.tap()
                                    SoundFX.pop.play(volume: 0.4)
                                    withAnimation(.spring(response: 0.45, dampingFraction: 0.75)) { showPhoto.toggle() }
                                } label: {
                                    Image(systemName: showPhoto ? "cube.fill" : "photo.fill")
                                        .font(.system(size: 16, weight: .bold))
                                        .padding(10)
                                        .background(Circle().fill(.black.opacity(0.5)))
                                }
                                .padding(10)
                            }
                        }
                        .scaleEffect(appeared ? 1 : 0.85)
                        .opacity(appeared ? 1 : 0)
                        .animation(.spring(response: 0.6, dampingFraction: 0.7).delay(0.1), value: appeared)

                        Button {
                            Haptics.thud()
                            SoundFX.whoosh.play(volume: 0.5)
                            openAR(mesh)
                        } label: {
                            Label(Copy.viewInAR, systemImage: "arkit")
                        }
                        .buttonStyle(ChunkyButtonStyle())
                        if let card {
                            ShareLink(item: Image(uiImage: card),
                                      preview: SharePreview(record.species.displayName, image: Image(uiImage: card))) {
                                Label(Copy.shareCard, systemImage: "square.and.arrow.up")
                            }
                            .buttonStyle(ChunkyButtonStyle(color: Theme.blush))
                            .simultaneousGesture(TapGesture().onEnded { Haptics.tap() })
                        }
                        if let exports {
                            HStack(spacing: 12) {
                                ShareLink(item: exports.usdz) {
                                    Label(Copy.exportUSDZ, systemImage: "cube")
                                }
                                .buttonStyle(ChunkyButtonStyle(color: Theme.shallowWater))
                                ShareLink(item: exports.stl) {
                                    Label(Copy.exportSTL, systemImage: "printer")
                                }
                                .buttonStyle(ChunkyButtonStyle(color: Theme.shallowWater))
                            }
                        }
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
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button(Copy.editCatch) {
                    Haptics.tap()
                    editing = true
                }
            }
        }
        .sheet(isPresented: $editing) {
            EditCatchView(record: record) { refresh() }
        }
        .onAppear {
            if mesh == nil { mesh = record.mesh }
            appeared = true
        }
        .task {
            // Write export files after the screen is up so opening it stays snappy.
            guard exports == nil, let loaded = mesh ?? record.mesh else { return }
            try? await Task.sleep(nanoseconds: 300_000_000)
            withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) {
                exports = ExportFiles.make(for: record, mesh: loaded)
                card = ShareCard.render(record)
            }
        }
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

    /// Reload everything that depends on the record after an edit.
    private func refresh() {
        let loaded = record.mesh
        withAnimation(.spring(response: 0.45, dampingFraction: 0.8)) {
            mesh = loaded
            exports = loaded.flatMap { ExportFiles.make(for: record, mesh: $0) }
            card = ShareCard.render(record)
        }
    }

    private func openAR(_ mesh: FishMesh) {
        if let exports {
            arURL = exports.usdz
            return
        }
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("PolyCatch-\(record.id.uuidString).usdz")
        arURL = (try? USDZExporter.export(fish: mesh, to: url, withPedestal: true)) != nil ? url : nil
    }

    private var header: some View {
        HStack(alignment: .center, spacing: 10) {
            VStack(alignment: .leading, spacing: 4) {
                Text(record.species.displayName).gameTitle(28)
                Text(record.caughtAt.formatted(date: .abbreviated, time: .omitted))
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.secondary)
            }
            Spacer()
            RarityBadge(rarity: record.rarity)
        }
    }

    private var statsCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                stat(Copy.lengthLabel, Units.length(record.lengthMeters))
                Spacer()
                stat(Copy.weightLabel, Units.weight(record.estimatedWeightKg))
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

/// USDZ and STL files written to the temp folder, ready to share.
struct ExportFiles {
    let usdz: URL
    let stl: URL

    static func make(for record: CatchRecord, mesh: FishMesh) -> ExportFiles? {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("PolyCatchExports", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let stamp = record.caughtAt.formatted(.iso8601.year().month().day())
        let base = "\(record.species.rawValue)-\(stamp)-\(record.id.uuidString.prefix(6))"
        let usdz = dir.appendingPathComponent(base + ".usdz")
        let stl = dir.appendingPathComponent(base + ".stl")
        do {
            try USDZExporter.export(fish: mesh, to: usdz, withPedestal: true)
            try STLWriter.binary(STLWriter.trophy(mesh)).write(to: stl)
            return ExportFiles(usdz: usdz, stl: stl)
        } catch {
            return nil
        }
    }
}
