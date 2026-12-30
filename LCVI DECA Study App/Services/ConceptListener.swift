//
//  ConceptListener.swift
//  LCVI DECA Study App
//
//  Reads concept pages aloud with the voices already on the phone, so nothing
//  is downloaded or sent. It carries on with the screen locked, and answers
//  the lock screen's own controls and a headset's buttons.
//

import AVFoundation
import Combine
import Foundation
import MediaPlayer

enum ListenPace: String, CaseIterable, Identifiable {
    case slower, normal, faster

    var id: String { rawValue }
    var title: String { rawValue.capitalized }

    /// `AVSpeechUtterance` rates are not a multiple of anything: 0.5 is the
    /// system's normal reading speed.
    var rate: Float {
        switch self {
        case .slower: return 0.44
        case .normal: return 0.5
        case .faster: return 0.55
        }
    }
}

/// One stretch of a page, spoken in one go.
struct SpokenPart: Equatable {
    let title: String
    /// As written, for the screen.
    let text: String
    /// As read.
    let spoken: String
}

extension Concept {
    /// The page in the order it is read. A diagram is read through the summary
    /// VoiceOver uses.
    var spokenParts: [SpokenPart] {
        var parts = [SpokenPart(title: "What it is", text: definition,
                                spoken: "\(term). \(SpokenText.prose(definition))"),
                     SpokenPart(title: "How it works", text: explanation,
                                spoken: SpokenText.prose(explanation))]
        if let diagram {
            parts.append(SpokenPart(title: "The picture", text: diagram.summary,
                                    spoken: SpokenText.prose(diagram.summary)))
        }
        if let formula {
            parts.append(SpokenPart(title: "Formula", text: formula, spoken: SpokenText.formula(formula)))
        }
        parts.append(SpokenPart(title: "Example", text: example,
                                spoken: "Here is an example. \(SpokenText.prose(example))"))
        return parts
    }

    /// About how long it takes to hear at the normal pace, at 165 words a
    /// minute and a short rest after each part.
    var listenSeconds: Double {
        let parts = spokenParts
        let words = parts.reduce(0) { $0 + $1.spoken.split(separator: " ").count }
        return Double(words) / 165 * 60 + Double(parts.count) * ConceptListener.rest
    }
}

@MainActor
final class ConceptListener: NSObject, ObservableObject {
    static let rest: TimeInterval = 0.45

    @Published private(set) var concepts: [Concept] = []
    @Published private(set) var index = 0
    @Published private(set) var part = 0
    @Published private(set) var isPlaying = false
    /// Every concept has been heard.
    @Published private(set) var isFinished = false

    /// Called when a concept has been heard to the end.
    var onHeard: ((Concept) -> Void)?

    var pace: ListenPace = .normal {
        didSet { if pace != oldValue, isPlaying { speak() } }
    }

    var concept: Concept? { concepts.indices.contains(index) ? concepts[index] : nil }
    var parts: [SpokenPart] { concept?.spokenParts ?? [] }

    private let synthesizer = AVSpeechSynthesizer()
    /// The words being spoken now. A finish reported for anything else belongs
    /// to a part that was skipped.
    private var current: ObjectIdentifier?
    private var isOpen = false
    private var observers: [NSObjectProtocol] = []
    private var commands: [(MPRemoteCommand, Any)] = []

    override init() {
        super.init()
        synthesizer.delegate = self
    }

    // MARK: - Controls

    func open(_ concepts: [Concept], pace: ListenPace) {
        guard !concepts.isEmpty else { return }
        self.concepts = concepts
        self.pace = pace
        index = 0
        part = 0
        isFinished = false
        beginSession()
        play()
    }

    func play() {
        guard !concepts.isEmpty else { return }
        if isFinished { index = 0; part = 0; isFinished = false }
        isPlaying = true
        if synthesizer.isPaused { synthesizer.continueSpeaking() } else { speak() }
        updateNowPlaying()
    }

    func pause() {
        guard isPlaying else { return }
        isPlaying = false
        // At the end of a word where there is one, or at once.
        if !synthesizer.pauseSpeaking(at: .word) { synthesizer.pauseSpeaking(at: .immediate) }
        updateNowPlaying()
    }

    func toggle() { isPlaying ? pause() : play() }

    func next() {
        guard index + 1 < concepts.count else { return }
        go(to: index + 1)
    }

    /// Back to the start of this concept, or to the one before from its start.
    func previous() { go(to: part > 0 || index == 0 ? index : index - 1) }

    func go(to index: Int, part: Int = 0) {
        guard concepts.indices.contains(index) else { return }
        self.index = index
        self.part = min(part, max(0, parts.count - 1))
        isFinished = false
        if isPlaying {
            speak()
        } else {
            // Paused on other words: drop them, so play starts here.
            current = nil
            synthesizer.stopSpeaking(at: .immediate)
        }
        updateNowPlaying()
    }

    /// Stops, and gives the phone's sound back to whatever had it.
    func close() {
        isPlaying = false
        current = nil
        synthesizer.stopSpeaking(at: .immediate)
        endSession()
    }

    // MARK: - Speaking

    private func speak() {
        guard parts.indices.contains(part) else { return }
        current = nil
        if synthesizer.isSpeaking || synthesizer.isPaused { synthesizer.stopSpeaking(at: .immediate) }
        let words = AVSpeechUtterance(string: parts[part].spoken)
        words.rate = pace.rate
        words.voice = Self.voice
        words.postUtteranceDelay = Self.rest
        current = ObjectIdentifier(words)
        synthesizer.speak(words)
    }

    private func finished(_ id: ObjectIdentifier) {
        guard id == current else { return }
        current = nil
        if part + 1 < parts.count {
            part += 1
            speak()
            return
        }
        if let concept { onHeard?(concept) }
        if index + 1 < concepts.count {
            index += 1
            part = 0
            speak()
        } else {
            isPlaying = false
            isFinished = true
        }
        updateNowPlaying()
    }

    /// A better voice the student has added in iOS Settings, or the phone's
    /// own English voice. The novelty voices carry ordinary quality, so asking
    /// for better than that leaves them out.
    static let voice: AVSpeechSynthesisVoice? = {
        let english = AVSpeechSynthesisVoice.speechVoices().filter { $0.language.hasPrefix("en") }
        let better = english.filter { $0.quality != .default }
            .sorted { $0.quality.rawValue > $1.quality.rawValue }
        for language in ["en-CA", "en-US"] {
            if let voice = better.first(where: { $0.language == language }) { return voice }
        }
        return AVSpeechSynthesisVoice(language: "en-CA") ?? AVSpeechSynthesisVoice(language: "en-US")
    }()

    // MARK: - The phone's sound

    private func beginSession() {
        guard !isOpen else { return }
        isOpen = true
        SoundEffects.beginListening()

        let center = NotificationCenter.default
        observers = [
            center.addObserver(forName: AVAudioSession.interruptionNotification, object: nil, queue: .main) { [weak self] note in
                let raw = note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt
                guard raw == AVAudioSession.InterruptionType.began.rawValue else { return }
                MainActor.assumeIsolated { self?.pause() }
            },
            // Headphones pulled out: stop, rather than read to the room.
            center.addObserver(forName: AVAudioSession.routeChangeNotification, object: nil, queue: .main) { [weak self] note in
                let raw = note.userInfo?[AVAudioSessionRouteChangeReasonKey] as? UInt
                guard raw == AVAudioSession.RouteChangeReason.oldDeviceUnavailable.rawValue else { return }
                MainActor.assumeIsolated { self?.pause() }
            }
        ]

        let remote = MPRemoteCommandCenter.shared()
        add(remote.playCommand) { $0.play() }
        add(remote.pauseCommand) { $0.pause() }
        add(remote.togglePlayPauseCommand) { $0.toggle() }
        add(remote.nextTrackCommand) { $0.next() }
        add(remote.previousTrackCommand) { $0.previous() }
    }

    private func add(_ command: MPRemoteCommand, _ action: @escaping @MainActor @Sendable (ConceptListener) -> Void) {
        command.isEnabled = true
        let target = command.addTarget { @Sendable [weak self] _ in
            // Nothing says which thread a headset button arrives on.
            Task { @MainActor [weak self] in
                if let self { action(self) }
            }
            return .success
        }
        commands.append((command, target))
    }

    private func endSession() {
        guard isOpen else { return }
        isOpen = false
        observers.forEach(NotificationCenter.default.removeObserver)
        observers = []
        commands.forEach { $0.0.removeTarget($0.1) }
        commands = []
        MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
        SoundEffects.endListening()
    }

    private func updateNowPlaying() {
        guard isOpen, let concept else { return }
        MPNowPlayingInfoCenter.default().nowPlayingInfo = [
            MPMediaItemPropertyTitle: concept.term,
            MPMediaItemPropertyArtist: "Glass",
            MPMediaItemPropertyAlbumTitle: "Concept \(index + 1) of \(concepts.count)",
            MPNowPlayingInfoPropertyPlaybackRate: isPlaying ? 1.0 : 0.0
        ]
    }
}

extension ConceptListener: AVSpeechSynthesizerDelegate {
    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        let id = ObjectIdentifier(utterance)
        Task { @MainActor in self.finished(id) }
    }
}
