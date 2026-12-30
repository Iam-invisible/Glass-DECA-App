//
//  SoundEffects.swift
//  LCVI DECA Study App
//
//  Bundled feedback tones played through an ambient audio session, so other
//  audio continues and the ring/silent switch remains effective.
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

        var fileExtension: String {
            switch self {
            case .wrong:                return "wav"
            case .correct, .celebration, .intro: return "m4a"
            }
        }

        /// The wrong-answer tone sits lower so it never feels like a reprimand.
        var volume: Float {
            switch self {
            // Full volume: measured A-weighted, this clip still sits below the
            // celebration jingle, so there's no headroom to give away.
            case .correct:     return 1.00
            case .wrong:       return 0.45
            case .celebration: return 0.60
            // Measured A-weighted, this reveal still sits under the celebration
            // jingle even at full scale.
            case .intro:       return 1.00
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

    private static func candidates(for effect: Effect) -> [String] {
        guard pack != "sound.default" else { return [effect.fileName] }
        let suffix = pack.replacingOccurrences(of: "sound.", with: "")
        return ["\(effect.fileName)-\(suffix)", effect.fileName]
    }

    private static var players: [Effect: AVAudioPlayer] = [:]
    private static var sessionConfigured = false

    /// Loads and primes both tones so the first correct answer isn't late.
    static func prepare() {
        configureSession()
        for effect in Effect.allCases where players[effect] == nil {
            let url = candidates(for: effect).lazy.compactMap {
                Bundle.main.url(forResource: $0, withExtension: effect.fileExtension)
                    ?? Bundle.main.url(forResource: $0, withExtension: "wav")
            }.first
            guard let url, let player = try? AVAudioPlayer(contentsOf: url) else { continue }
            player.volume = effect.volume
            player.prepareToPlay()
            players[effect] = player
        }
    }

    static func correct() { play(.correct) }
    static func wrong() { play(.wrong) }
    static func celebration() { play(.celebration) }
    static func intro() { play(.intro) }

    /// Stops a cue, optionally fading sustained audio to avoid a click.
    static func stop(_ effect: Effect, fadeDuration: TimeInterval = 0) {
        guard let player = players[effect] else { return }
        guard fadeDuration > 0, player.isPlaying else {
            player.stop()
            player.currentTime = 0
            player.volume = effect.volume
            return
        }
        player.setVolume(0, fadeDuration: fadeDuration)
        DispatchQueue.main.asyncAfter(deadline: .now() + fadeDuration) {
            player.stop()
            player.currentTime = 0
            player.volume = effect.volume
        }
    }

    /// Previews one of a pack's cues without changing the active pack or its
    /// cached players.
    static func preview(pack id: String, effect: Effect = .correct) {
        guard enabled else { return }
        configureSession()
        let names = id == "sound.default"
            ? [effect.fileName]
            : ["\(effect.fileName)-\(id.replacingOccurrences(of: "sound.", with: ""))",
               effect.fileName]
        let url = names.lazy.compactMap {
            Bundle.main.url(forResource: $0, withExtension: effect.fileExtension)
                ?? Bundle.main.url(forResource: $0, withExtension: "wav")
        }.first
        guard let url, let player = try? AVAudioPlayer(contentsOf: url) else { return }
        player.volume = effect.volume
        previewPlayer = player
        player.play()
    }

    private static var previewPlayer: AVAudioPlayer?

    static func play(_ effect: Effect) {
        guard enabled else { return }
        prepare()
        guard let player = players[effect] else { return }
        // Restart rather than overlap; answers can come quickly in Exam Cram.
        player.currentTime = 0
        player.play()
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
