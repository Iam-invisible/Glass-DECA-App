//
//  VoiceRecorder.swift
//  LCVI DECA Study App
//
//  Records a practice, and plays one back. The microphone is asked for the
//  first time a student presses record, and is open only while they do.
//

import AVFoundation
import Combine
import UIKit

/// How the recording is going, apart from the recorder so that ten readings a
/// second redraw the card and not the whole screen.
@MainActor
final class RecordingMeter: ObservableObject {
    @Published fileprivate(set) var seconds: Double = 0
    /// Every reading so far, 0...1.
    @Published fileprivate(set) var levels: [Float] = []
}

@MainActor
final class VoiceRecorder: NSObject, ObservableObject {
    enum State: Equatable {
        case ready, recording
        /// The student has not allowed the microphone.
        case refused
        case failed
    }

    @Published private(set) var state: State = .ready
    /// The last recording made on this screen.
    @Published private(set) var latest: Recording?

    let meter = RecordingMeter()

    private var recorder: AVAudioRecorder?
    private var ticker: AnyCancellable?
    private var observers: [NSObjectProtocol] = []
    private var subject = ""
    private var title = ""
    private var id = UUID()
    private weak var store: RecordingStore?
    private var asking = false

    func start(subject: String, title: String, store: RecordingStore, onStart: @escaping () -> Void = {}) {
        guard state != .recording, !asking else { return }
        asking = true
        AVAudioSession.sharedInstance().requestRecordPermission { @Sendable allowed in
            Task { @MainActor in
                self.asking = false
                guard allowed else { self.state = .refused; return }
                self.begin(subject: subject, title: title, store: store)
                if self.state == .recording { onStart() }
            }
        }
    }

    private func begin(subject: String, title: String, store: RecordingStore) {
        guard let file = store.newFile() else { state = .failed; return }
        SoundEffects.beginRecording()
        // Speech, one channel: about 14 MB an hour.
        let settings: [String: Any] = [AVFormatIDKey: Int(kAudioFormatMPEG4AAC),
                                       AVSampleRateKey: 22_050,
                                       AVNumberOfChannelsKey: 1,
                                       AVEncoderBitRateKey: 32_000]
        guard let recorder = try? AVAudioRecorder(url: file.url, settings: settings),
              recorder.record(forDuration: Double(RecordingStore.longestMinutes * 60)) else {
            store.removeFile(file.id)
            SoundEffects.endListening()
            state = .failed
            return
        }
        recorder.isMeteringEnabled = true
        try? FileManager.default.setAttributes([.protectionKey: FileProtectionType.completeUnlessOpen],
                                               ofItemAtPath: file.url.path)
        self.recorder = recorder
        self.subject = subject
        self.title = title
        self.store = store
        id = file.id
        meter.seconds = 0
        meter.levels = []
        state = .recording
        // The screen locking part way through a talk would end the recording.
        UIApplication.shared.isIdleTimerDisabled = true
        Haptics.tap()

        ticker = Timer.publish(every: 0.1, on: .main, in: .common).autoconnect()
            .sink { [weak self] _ in self?.read() }
        let center = NotificationCenter.default
        for name in [AVAudioSession.interruptionNotification, UIApplication.didEnterBackgroundNotification] {
            observers.append(center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.finish() }
            })
        }
    }

    private func read() {
        guard let recorder else { return }
        // It stops by itself at the longest length.
        guard recorder.isRecording else { finish(); return }
        recorder.updateMeters()
        meter.seconds = recorder.currentTime
        meter.levels.append(Self.level(decibels: recorder.averagePower(forChannel: 0)))
    }

    /// Quiet speech is near -45 dB and loud speech near -10.
    static func level(decibels: Float) -> Float { min(1, max(0.04, (decibels + 50) / 42)) }

    /// Stops and keeps the recording. Anything under a second is a slip of the
    /// thumb and is thrown away.
    func finish() {
        guard state == .recording, let recorder else { return }
        let seconds = max(meter.seconds, recorder.currentTime)
        recorder.stop()
        close()
        state = .ready
        guard seconds >= 1 else { store?.removeFile(id); return }
        let recording = Recording(id: id, subject: subject, title: title, date: Date(),
                                  seconds: seconds, peaks: Self.peaks(meter.levels, count: 60))
        store?.add(recording)
        latest = recording
    }

    /// The student deleted it, or is starting again.
    func forgetLatest() { latest = nil }

    private func close() {
        recorder = nil
        ticker?.cancel()
        ticker = nil
        observers.forEach(NotificationCenter.default.removeObserver)
        observers = []
        UIApplication.shared.isIdleTimerDisabled = false
        SoundEffects.endListening()
    }

    /// The loudest reading in each of `count` equal stretches.
    static func peaks(_ levels: [Float], count: Int) -> [Float] {
        guard !levels.isEmpty else { return [] }
        return (0..<count).map { i in
            let from = i * levels.count / count
            let to = max(from + 1, (i + 1) * levels.count / count)
            return levels[from..<min(to, levels.count)].max() ?? 0
        }
    }
}

/// Plays one recording. Starting it stops any other.
@MainActor
final class RecordingPlayer: NSObject, ObservableObject {
    @Published private(set) var isPlaying = false
    @Published private(set) var progress: Double = 0
    @Published private(set) var isMissing = false

    private static weak var active: RecordingPlayer?
    private var player: AVAudioPlayer?
    private var ticker: AnyCancellable?

    func toggle(_ url: URL) { isPlaying ? pause() : play(url) }

    private func play(_ url: URL) {
        if Self.active !== self { Self.active?.pause() }
        if player == nil { player = try? AVAudioPlayer(contentsOf: url) }
        guard let player else { isMissing = true; return }
        SoundEffects.beginListening()
        if progress >= 1 { player.currentTime = 0 }
        guard player.play() else { isMissing = true; SoundEffects.endListening(); return }
        Self.active = self
        isPlaying = true
        ticker = Timer.publish(every: 0.1, on: .main, in: .common).autoconnect()
            .sink { [weak self] _ in self?.read() }
    }

    func pause() {
        guard isPlaying else { return }
        player?.pause()
        isPlaying = false
        ticker?.cancel()
        ticker = nil
        SoundEffects.endListening()
    }

    func seek(_ url: URL, to fraction: Double) {
        if player == nil { player = try? AVAudioPlayer(contentsOf: url) }
        guard let player else { isMissing = true; return }
        progress = min(1, max(0, fraction))
        player.currentTime = progress * player.duration
    }

    private func read() {
        guard let player else { return }
        if player.isPlaying {
            progress = player.duration > 0 ? player.currentTime / player.duration : 0
        } else {
            // It reached the end, or a phone call stopped it.
            let ended = player.currentTime == 0
            if ended { progress = 1 }
            pause()
        }
    }
}
