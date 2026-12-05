import AVFoundation

/// Little synthesized arcade sounds. Uses the ambient category so it
/// respects the silent switch and plays nice with your music.
enum SoundFX: String, CaseIterable {
    case pop, snip, unsnip, shutter, tick, coin, whoosh, stamp, levelup, fanfare

    static var isEnabled: Bool {
        UserDefaults.standard.object(forKey: "settings.sound") as? Bool ?? true
    }

    private static var players: [SoundFX: AVAudioPlayer] = [:]
    private static var configured = false

    func play(volume: Float = 0.7) {
        guard Self.isEnabled else { return }
        Self.configureSession()
        if let player = Self.players[self] {
            player.currentTime = 0
            player.volume = volume
            player.play()
            return
        }
        guard let url = Bundle.main.url(forResource: rawValue, withExtension: "wav"),
              let player = try? AVAudioPlayer(contentsOf: url) else { return }
        player.volume = volume
        player.prepareToPlay()
        Self.players[self] = player
        player.play()
    }

    /// Loads everything up front so the first tap isn't laggy.
    static func preload() {
        for sound in allCases {
            guard players[sound] == nil,
                  let url = Bundle.main.url(forResource: sound.rawValue, withExtension: "wav"),
                  let player = try? AVAudioPlayer(contentsOf: url) else { continue }
            player.prepareToPlay()
            players[sound] = player
        }
    }

    private static func configureSession() {
        guard !configured else { return }
        configured = true
        try? AVAudioSession.sharedInstance().setCategory(.ambient, options: [.mixWithOthers])
    }
}
