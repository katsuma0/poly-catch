import SwiftUI
import SwiftData
import SceneKit
import PolyCatchCore

/// Your catches, alive again. Tap a fish to say hi, feed them once a day.
struct AquariumView: View {
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \CatchRecord.caughtAt, order: .reverse) private var records: [CatchRecord]
    @AppStorage("tank.lastFed") private var lastFed: Double = 0
    @State private var aquarium: Aquarium?
    @State private var selectedID: UUID?
    @State private var munches = 0
    @State private var lastMunchSound = Date.distantPast
    @State private var showHint = true

    static let capacity = 16

    private var fedToday: Bool {
        lastFed > 0 && Calendar.current.isDateInToday(Date(timeIntervalSince1970: lastFed))
    }

    private var selected: CatchRecord? {
        guard let selectedID else { return nil }
        return records.first { $0.id == selectedID }
    }

    var body: some View {
        ZStack {
            Theme.deepWater.ignoresSafeArea()
            if let aquarium {
                TankSceneView(aquarium: aquarium) { id in
                    if id != nil {
                        Haptics.tap()
                        SoundFX.pop.play(volume: 0.5)
                    }
                    withAnimation(.spring(response: 0.4, dampingFraction: 0.75)) {
                        selectedID = id
                        showHint = false
                    }
                    if let id { aquarium.poke(id) }
                }
                .ignoresSafeArea()
                .transition(.opacity)
            }

            VStack(spacing: 10) {
                topBar
                if records.isEmpty {
                    Spacer()
                    Mascot(size: 130)
                    Text(Copy.tankEmpty)
                        .font(Theme.body())
                        .multilineTextAlignment(.center)
                        .padding()
                        .background(RoundedRectangle(cornerRadius: 16).fill(.black.opacity(0.45)))
                        .padding(.horizontal, 30)
                }
                Spacer()
                if let selected {
                    FishCard(record: selected) {
                        withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) { selectedID = nil }
                    }
                    .padding(.horizontal)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                } else if showHint && !records.isEmpty {
                    CoachBubble(text: Copy.tankTapHint)
                        .transition(.opacity)
                }
                if !records.isEmpty {
                    feedButton
                        .padding(.horizontal, 24)
                        .padding(.bottom, 8)
                }
            }
        }
        .preferredColorScheme(.dark)
        .task {
            guard aquarium == nil else { return }
            let fish = records.prefix(Self.capacity).compactMap { r in r.mesh.map { (id: r.id, mesh: $0) } }
            let tank = Aquarium(fish: fish)
            tank.onEat = { munch() }
            withAnimation(.easeOut(duration: 0.6)) { aquarium = tank }
        }
    }

    private var topBar: some View {
        HStack {
            Button {
                Haptics.tap()
                dismiss()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 16, weight: .black))
                    .frame(width: 40, height: 40)
                    .background(Circle().fill(.black.opacity(0.45)))
            }
            .buttonStyle(SquishyButtonStyle())
            Spacer()
            VStack(spacing: 2) {
                Text(Copy.tankTitle).gameTitle(22)
                Text(Copy.tankCount(aquarium?.swimmers.count ?? 0))
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.white.opacity(0.75))
            }
            Spacer()
            HungerChip(fed: fedToday)
                .frame(width: 40, alignment: .trailing)
        }
        .padding(.horizontal)
        .padding(.top, 6)
    }

    private var feedButton: some View {
        Button {
            Haptics.thud()
            SoundFX.whoosh.play(volume: 0.5)
            aquarium?.feed()
            if !fedToday {
                lastFed = Date().timeIntervalSince1970
                Haptics.success()
                SoundFX.coin.play(volume: 0.6)
            }
        } label: {
            HStack {
                Image(systemName: "takeoutbag.and.cup.and.straw.fill")
                Text(Copy.tankFeed)
                if munches > 0 {
                    Text("x\(munches)")
                        .contentTransition(.numericText(value: Double(munches)))
                        .foregroundStyle(.black.opacity(0.6))
                }
            }
        }
        .buttonStyle(ChunkyButtonStyle())
    }

    private func munch() {
        withAnimation(.spring(response: 0.3, dampingFraction: 0.6)) { munches += 1 }
        Haptics.soft()
        if Date().timeIntervalSince(lastMunchSound) > 0.15 {
            lastMunchSound = Date()
            SoundFX.tick.play(volume: 0.5)
        }
    }
}

/// Little bowl icon that wobbles when the fish are hungry.
struct HungerChip: View {
    let fed: Bool
    @State private var wobble = false

    var body: some View {
        Image(systemName: fed ? "checkmark.seal.fill" : "exclamationmark.bubble.fill")
            .font(.system(size: 20, weight: .bold))
            .foregroundStyle(fed ? Color.green : Theme.accent)
            .rotationEffect(.degrees(fed ? 0 : (wobble ? 12 : -12)))
            .animation(fed ? .default : .easeInOut(duration: 0.35).repeatForever(autoreverses: true), value: wobble)
            .onAppear { wobble = true }
            .accessibilityLabel(fed ? Copy.tankFed : Copy.tankHungry)
    }
}

/// Stats card for the fish you tapped.
struct FishCard: View {
    let record: CatchRecord
    let onClose: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            if let data = record.thumbnailData, let image = UIImage(data: data) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 70, height: 70)
                    .background(Circle().fill(record.rarity.color.opacity(0.25)))
            }
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(record.species.displayName).gameTitle(18)
                    RarityBadge(rarity: record.rarity, compact: true)
                }
                Text("\(Units.length(record.lengthMeters))  \u{2022}  \(Units.weight(record.estimatedWeightKg))")
                    .font(.system(size: 14, weight: .bold, design: .rounded))
                    .foregroundStyle(record.rarity.color)
                Text(record.caughtAt.formatted(date: .abbreviated, time: .omitted))
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Button(action: onClose) {
                Image(systemName: "xmark.circle.fill").font(.title2)
                    .foregroundStyle(.white.opacity(0.6))
            }
        }
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(.ultraThinMaterial)
                .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(record.rarity.gradient, lineWidth: 2))
        )
    }
}

/// SceneKit view that drives the tank and reports taps.
struct TankSceneView: UIViewRepresentable {
    let aquarium: Aquarium
    let onTap: (UUID?) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(onTap: onTap) }

    func makeUIView(context: Context) -> SCNView {
        let view = SCNView(frame: .zero)
        view.scene = aquarium.scene
        view.delegate = aquarium
        view.pointOfView = aquarium.scene.rootNode.childNode(withName: "camera", recursively: false)
        view.isPlaying = true
        view.rendersContinuously = true
        view.preferredFramesPerSecond = 60
        view.antialiasingMode = .multisampling4X
        view.backgroundColor = .clear
        view.allowsCameraControl = true
        view.cameraControlConfiguration.allowsTranslation = false
        view.defaultCameraController.maximumVerticalAngle = 25
        view.defaultCameraController.minimumVerticalAngle = -15
        let tap = UITapGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.tapped(_:)))
        view.addGestureRecognizer(tap)
        return view
    }

    func updateUIView(_ uiView: SCNView, context: Context) {
        context.coordinator.onTap = onTap
    }

    final class Coordinator: NSObject {
        var onTap: (UUID?) -> Void

        init(onTap: @escaping (UUID?) -> Void) { self.onTap = onTap }

        @objc func tapped(_ gesture: UITapGestureRecognizer) {
            guard let view = gesture.view as? SCNView else { return }
            let point = gesture.location(in: view)
            let hits = view.hitTest(point, options: [.searchMode: SCNHitTestSearchMode.all.rawValue])
            let id = hits.lazy.compactMap { Aquarium.swimmerID(for: $0.node) }.first
            onTap(id)
        }
    }
}
