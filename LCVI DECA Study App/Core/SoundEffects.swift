//
//  SoundEffects.swift
//  LCVI DECA Study App
//
//  Bundled feedback tones played through an ambient audio session, so other
//  audio continues and the ring/silent switch remains effective.
//
//  The files come from Scripts/make_sound_packs.py, which also sets how loud
//  each one is, so nothing is turned up or down here.
//

import AVFoundation
import Foundation

@MainActor
enum SoundEffects {

    enum Effect: CaseIterable {
        case correct
        case wrong
        case celebration
        case intro

        var fileName: String {
            switch self {
            case .correct:     return "answer-correct"
            case .wrong:       return "answer-wrong"
            case .celebration: return "badge-celebration"
            case .intro:       return "app-intro"
            }
        }

        /// How many times over the sound was played for the app. Someone
        /// tapping the same two notes never hits them quite the same way, and
        /// hearing one recording repeat is what makes a tone sound like a
        /// machine. The badge and the intro are too far apart to need it.
        var takes: Int {
            switch self {
            case .correct:             return 4
            case .wrong:               return 3
            case .celebration, .intro: return 1
            }
        }
    }

    /// Toggled from Settings, alongside haptics.
    static var enabled: Bool = true

    /// Selected sound-pack suffix. Missing pack files fall back to base tones.
    static var pack: String = "sound.default" {
        didSet {
            guard pack != oldValue else { return }
            players.removeAll()
        }
    }

    private static func urls(for effect: Effect, pack id: String) -> [URL] {
        var names = [effect.fileName]
        if id != "sound.default" {
            names.insert("\(effect.fileName)-\(id.replacingOccurrences(of: "sound.", with: ""))", at: 0)
        }
        for name in names {
            let files = effect.takes == 1 ? [name] : (1...effect.takes).map { "\(name)-\($0)" }
            let found = files.compactMap { Bundle.main.url(forResource: $0, withExtension: "m4a") }
            if !found.isEmpty { return found }
        }
        return []
    }

    private static var players: [Effect: [AVAudioPlayer]] = [:]
    private static var lastTake: [Effect: Int] = [:]
    private static var sessionConfigured = false

    /// Loads and primes every take so the first correct answer isn't late.
    static func prepare() {
        configureSession()
        for effect in Effect.allCases where players[effect] == nil {
            players[effect] = urls(for: effect, pack: pack).compactMap { url in
                let player = try? AVAudioPlayer(contentsOf: url)
                player?.prepareToPlay()
                return player
            }
        }
    }

    static func correct() { play(.correct) }
    static func wrong() { play(.wrong) }
    static func celebration() { play(.celebration) }
    static func intro() { play(.intro) }

    /// Fades a cue out. Cutting a ringing note dead makes a click, so even the
    /// quickest stop takes a moment.
    static func stop(_ effect: Effect, fadeDuration: TimeInterval = 0.3) {
        for player in players[effect] ?? [] where player.isPlaying {
            fadeOut(player, over: fadeDuration)
        }
    }

    /// Previews one of a pack's cues without changing the active pack or its
    /// cached players.
    static func preview(pack id: String, effect: Effect = .correct) {
        guard enabled else { return }
        configureSession()
        let files = urls(for: effect, pack: id)
        let fresh = files.filter { $0 != previewPlayer?.url }
        guard let url = (fresh.isEmpty ? files : fresh).randomElement(),
              let player = try? AVAudioPlayer(contentsOf: url) else { return }
        if let previewPlayer, previewPlayer.isPlaying { fadeOut(previewPlayer, over: 0.2) }
        previewPlayer = player
        player.play()
    }

    private static var previewPlayer: AVAudioPlayer?

    static func play(_ effect: Effect) {
        guard enabled else { return }
        prepare()
        guard let takes = players[effect], !takes.isEmpty else { return }

        // Never the take just heard. Its last notes fade under the new one, as
        // they would on an instrument; answers can come quickly in Exam Cram.
        let last = lastTake[effect]
        let index = takes.indices.filter { $0 != last }.randomElement() ?? 0
        lastTake[effect] = index
        for (i, player) in takes.enumerated() where i != index && player.isPlaying {
            fadeOut(player, over: 0.25)
        }

        let player = takes[index]
        fades[ObjectIdentifier(player)] = nil
        player.volume = 1
        player.currentTime = 0
        player.play()
    }

    /// The fade each player is in, so one that is played again part way
    /// through is not stopped by the fade it has already left.
    private static var fades: [ObjectIdentifier: UUID] = [:]

    private static func fadeOut(_ player: AVAudioPlayer, over duration: TimeInterval) {
        let key = ObjectIdentifier(player)
        let fade = UUID()
        fades[key] = fade
        player.setVolume(0, fadeDuration: duration)
        DispatchQueue.main.asyncAfter(deadline: .now() + duration) {
            guard fades[key] == fade else { return }
            fades[key] = nil
            player.stop()
            player.currentTime = 0
            player.volume = 1
            player.prepareToPlay()
        }
    }

    // MARK: - Borrowing the session

    /// Concepts are read aloud over the silent switch and with the screen
    /// locked, which the app's own quiet session does not allow.
    static func beginListening() {
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, mode: .spokenAudio)
        try? session.setActive(true)
    }

    /// The microphone, with the timer's buzz still allowed: iOS silences
    /// haptics while recording unless it is asked not to.
    static func beginRecording() {
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.record, mode: .default)
        try? session.setAllowHapticsAndSystemSoundsDuringRecording(true)
        try? session.setActive(true)
    }

    /// Hands sound back to whatever was playing, then to the app's tones.
    static func endListening() {
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        sessionConfigured = false
        configureSession()
    }

    private static func configureSession() {
        guard !sessionConfigured else { return }
        sessionConfigured = true
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.ambient, mode: .default, options: [.mixWithOthers])
        try? session.setActive(true)
    }
}
