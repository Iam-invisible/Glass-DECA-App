//
//  SpeechReader.swift
//  LCVI DECA Study App
//
//  Turns a recording into words on the phone, when the student asks for it.
//
//  `requiresOnDeviceRecognition` is the promise in the privacy notice: without
//  it iOS may send the sound to Apple. A phone that cannot do it by itself is
//  never offered this at all, so there is no path here without that flag.
//

import Combine
import Speech

@MainActor
final class SpeechReader: ObservableObject {
    static let shared = SpeechReader()

    /// The recording being read. One at a time.
    @Published private(set) var reading: UUID?
    /// The last one that could not be read.
    @Published private(set) var failed: UUID?
    @Published private(set) var isRefused = false

    private var recognizer: SFSpeechRecognizer?
    private var task: SFSpeechRecognitionTask?
    private var assembler = TranscriptAssembler()
    private var lastHeard = Date()

    private init() {}

    /// Whether this phone can do it without the internet.
    var isAvailable: Bool {
        if recognizer == nil { recognizer = Self.onDevice() }
        return recognizer != nil
    }

    /// iOS has not asked the student yet.
    var needsToAsk: Bool { SFSpeechRecognizer.authorizationStatus() == .notDetermined }

    /// The student's own English first, then the others most likely to be on
    /// the phone. Glass is in English, whatever the phone is set to.
    private static func onDevice() -> SFSpeechRecognizer? {
        let own = Locale.current.identifier
        let names = (own.hasPrefix("en") ? [own] : []) + ["en_CA", "en_US", "en_GB"]
        return names.lazy
            .compactMap { SFSpeechRecognizer(locale: Locale(identifier: $0)) }
            .first(where: \.supportsOnDeviceRecognition)
    }

    func read(_ recording: Recording, store: RecordingStore) {
        guard reading == nil else { return }
        reading = recording.id
        failed = nil
        SFSpeechRecognizer.requestAuthorization { @Sendable status in
            Task { @MainActor in
                self.isRefused = status != .authorized
                guard status == .authorized else { self.reading = nil; return }
                self.begin(recording, store: store)
            }
        }
    }

    private func begin(_ recording: Recording, store: RecordingStore) {
        guard isAvailable, let recognizer, recognizer.supportsOnDeviceRecognition else { return end(failing: recording.id) }
        let request = SFSpeechURLRecognitionRequest(url: store.url(for: recording.id))
        request.requiresOnDeviceRecognition = true
        // Each result on the way, because the last one may hold only what was
        // said since the last pause.
        request.shouldReportPartialResults = true
        request.taskHint = .dictation
        request.addsPunctuation = true
        assembler = TranscriptAssembler()
        lastHeard = Date()

        // The recognizer calls back on the main queue, its default.
        task = recognizer.recognitionTask(with: request) { @Sendable result, error in
            let text = result?.bestTranscription.formattedString
            let endsStretch = result?.speechRecognitionMetadata != nil
            let isFinal = result?.isFinal ?? false
            let code = (error as NSError?)?.code
            MainActor.assumeIsolated {
                self.take(text, endsStretch: endsStretch, isFinal: isFinal, errorCode: code,
                          recording: recording, store: store)
            }
        }
        watch(recording.id)
    }

    private func take(_ text: String?, endsStretch: Bool, isFinal: Bool, errorCode: Int?,
                      recording: Recording, store: RecordingStore) {
        guard reading == recording.id else { return }
        lastHeard = Date()
        if let text { assembler.add(text, endsStretch: endsStretch) }
        // 1110 is "no speech", which also comes after a talk that ends quietly.
        guard isFinal || errorCode != nil else { return }
        let heard = assembler.text
        guard !heard.isEmpty, errorCode == nil || errorCode == 1110 else { return end(failing: recording.id) }
        store.attach(SpeechReport(text: heard, seconds: recording.seconds), to: recording.id)
        end(failing: nil)
        Haptics.success()
    }

    /// Gives up when nothing has come back for a minute.
    private func watch(_ id: UUID) {
        Task { @MainActor [weak self] in
            while let self, self.reading == id {
                if Date().timeIntervalSince(self.lastHeard) > 60 { return self.end(failing: id) }
                try? await Task.sleep(nanoseconds: 5_000_000_000)
            }
        }
    }

    private func end(failing id: UUID?) {
        reading = nil
        failed = id
        task?.cancel()
        task = nil
    }
}
