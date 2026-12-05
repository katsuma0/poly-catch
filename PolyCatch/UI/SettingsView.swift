import SwiftUI
import PolyCatchCore

struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @AppStorage("settings.sound") private var sound = true
    @AppStorage("settings.haptics") private var haptics = true
    @AppStorage("hint.maskTap") private var maskHintSeen = false
    @AppStorage("hint.dotDrag") private var dragHintSeen = false
    @State private var hintsReset = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Toggle(isOn: $sound) {
                        Label(Copy.settingsSound, systemImage: "speaker.wave.2.fill")
                    }
                    .onChange(of: sound) { if sound { SoundFX.coin.play() } }
                    Toggle(isOn: $haptics) {
                        Label(Copy.settingsHaptics, systemImage: "hand.tap.fill")
                    }
                    .onChange(of: haptics) { Haptics.thud() }
                }
                Section {
                    Button {
                        maskHintSeen = false
                        dragHintSeen = false
                        Haptics.success()
                        withAnimation { hintsReset = true }
                    } label: {
                        Label(Copy.settingsHints, systemImage: "lightbulb.fill")
                    }
                    if hintsReset {
                        Text(Copy.settingsHintsDone)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(WaterBackground(bubbles: false))
            .tint(Theme.accent)
            .navigationTitle(Copy.settingsTitle)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(Copy.done) { dismiss() }
                }
            }
        }
        .preferredColorScheme(.dark)
    }
}
