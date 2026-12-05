import SwiftUI
import PolyCatchCore

/// Character select, but for fish.
struct SpeciesPicker: View {
    @Binding var selection: Species

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 10) {
                ForEach(Species.allCases) { species in
                    let selected = species == selection
                    Button {
                        Haptics.tick()
                        SoundFX.pop.play(volume: 0.4)
                        withAnimation(.spring(response: 0.35, dampingFraction: 0.65)) { selection = species }
                    } label: {
                        VStack(spacing: 6) {
                            SpeciesGlyph(species: species)
                                .frame(width: 64, height: 34)
                            Text(species.displayName)
                                .font(.system(size: 12, weight: .heavy, design: .rounded))
                                .lineLimit(1)
                                .minimumScaleFactor(0.7)
                        }
                        .frame(width: 96, height: 84)
                        .background(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .fill(selected ? Theme.accent.opacity(0.3) : Color.white.opacity(0.06))
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .strokeBorder(selected ? Theme.accent : .clear, lineWidth: 2.5)
                        )
                        .scaleEffect(selected ? 1.06 : 0.96)
                    }
                    .buttonStyle(SquishyButtonStyle())
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 4)
        }
    }
}

/// Tiny low poly silhouette per species, drawn from its fallback color.
struct SpeciesGlyph: View {
    let species: Species

    var body: some View {
        Canvas { context, size in
            let w = size.width, h = size.height
            let depth: CGFloat
            switch species {
            case .largemouthBass: depth = 0.42
            case .northernPike: depth = 0.22
            case .walleye: depth = 0.3
            case .rainbowTrout: depth = 0.34
            }
            let c = species.fallbackColor
            let base = Color(red: c.r, green: c.g, blue: c.b)
            let mid = h / 2
            let top = CGPoint(x: w * 0.42, y: mid - h * depth)
            let bottom = CGPoint(x: w * 0.42, y: mid + h * depth * 0.85)
            let nose = CGPoint(x: 0, y: mid)
            let tailJoin = CGPoint(x: w * 0.8, y: mid)
            func tri(_ a: CGPoint, _ b: CGPoint, _ c: CGPoint, _ color: Color) {
                var p = Path()
                p.move(to: a); p.addLine(to: b); p.addLine(to: c); p.closeSubpath()
                context.fill(p, with: .color(color))
            }
            tri(nose, top, tailJoin, base)
            tri(nose, tailJoin, bottom, base.opacity(0.7))
            tri(tailJoin, CGPoint(x: w, y: mid - h * 0.4), CGPoint(x: w * 0.93, y: mid), base.opacity(0.85))
            tri(tailJoin, CGPoint(x: w * 0.93, y: mid), CGPoint(x: w, y: mid + h * 0.4), base.opacity(0.6))
            context.fill(Path(ellipseIn: CGRect(x: w * 0.1, y: mid - h * 0.12, width: 4, height: 4)), with: .color(.black))
        }
    }
}

/// Live rarity preview while you type the length: tier badge plus how far to the next one.
struct RarityMeter: View {
    let species: Species
    let lengthMeters: Double

    var body: some View {
        let rarity = Rarity.of(species: species, lengthMeters: lengthMeters)
        let progress = Rarity.progressToNext(species: species, lengthMeters: lengthMeters)
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                RarityBadge(rarity: rarity)
                    .id(rarity)
                    .transition(.scale.combined(with: .opacity))
                Spacer()
                if let next = Rarity(rawValue: rarity.rawValue + 1) {
                    Text(next.title)
                        .font(.caption.weight(.bold))
                        .foregroundStyle(next.color)
                }
            }
            XPBar(progress: progress, color: rarity.color, height: 10)
        }
        .animation(.spring(response: 0.4, dampingFraction: 0.6), value: rarity)
        .onChange(of: rarity) {
            Haptics.success()
            SoundFX.coin.play(volume: 0.5)
        }
    }
}
