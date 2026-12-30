//
//  RecordingCards.swift
//  LCVI DECA Study App
//
//  The record button beside a practice timer, and the player for listening
//  back.
//

import SwiftUI

// MARK: - Recording

struct RecorderCard: View {
    @ObservedObject var recorder: VoiceRecorder
    let subject: String
    let title: String
    /// Runs once the microphone is open, to start the clock with it.
    var onStart: () -> Void = {}

    @EnvironmentObject private var store: AppStore

    private var isOn: Bool { recorder.state == .recording }

    var body: some View {
        PageSection {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 14) {
                    Button {
                        if isOn {
                            Haptics.tap()
                            recorder.finish()
                        } else {
                            recorder.start(subject: subject, title: title,
                                           store: store.recordings, onStart: onStart)
                        }
                    } label: {
                        ZStack {
                            Circle().fill(isOn ? Palette.dangerSoft : Palette.cardSunken)
                            RoundedRectangle(cornerRadius: isOn ? 5 : 12, style: .continuous)
                                .fill(Palette.danger)
                                .frame(width: isOn ? 18 : 24, height: isOn ? 18 : 24)
                        }
                        .frame(width: 56, height: 56)
                    }
                    .buttonStyle(PressableButtonStyle(scale: 0.94, haptic: false))
                    .accessibilityLabel(isOn ? "Stop recording" : "Record yourself")

                    VStack(alignment: .leading, spacing: 3) {
                        Text(isOn ? "Recording" : recorder.latest == nil ? "Record yourself" : "Recorded")
                            .font(.appBodyMedium)
                            .foregroundStyle(Palette.textPrimary)
                        if isOn {
                            RecordingClock(meter: recorder.meter)
                        } else {
                            Text(recorder.latest.map { "\($0.length). You can listen when you finish." }
                                 ?? "Hear how you sound, then score yourself.")
                                .font(.appFootnote)
                                .foregroundStyle(Palette.textSecondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }

                if isOn { LiveWave(meter: recorder.meter) }

                switch recorder.state {
                case .refused:
                    VStack(alignment: .leading, spacing: 10) {
                        note("Glass cannot use the microphone. Allow it in iPhone Settings to record.")
                        PageNoteButton(title: "Open Settings") {
                            if let url = URL(string: UIApplication.openSettingsURLString) {
                                UIApplication.shared.open(url)
                            }
                        }
                    }
                case .failed:
                    note("The recording could not start. Another app may be using the microphone.")
                case .ready where recorder.latest == nil:
                    note("Recordings stay on this phone. Glass keeps your last \(RecordingStore.limit).")
                default:
                    EmptyView()
                }
            }
            .padding(.vertical, 14)
        }
    }

    private func note(_ text: String) -> some View {
        Text(text)
            .font(.appFootnote)
            .foregroundStyle(Palette.textSecondary)
            .fixedSize(horizontal: false, vertical: true)
    }
}

private struct RecordingClock: View {
    @ObservedObject var meter: RecordingMeter

    var body: some View {
        let whole = Int(meter.seconds)
        Text(String(format: "%d:%02d", whole / 60, whole % 60))
            .font(.appCallout)
            .monospacedDigit()
            .foregroundStyle(Palette.textSecondary)
            .accessibilityLabel("\(whole / 60) minutes \(whole % 60) seconds")
    }
}

/// The last few seconds of sound, newest on the right.
private struct LiveWave: View {
    @ObservedObject var meter: RecordingMeter

    var body: some View {
        let shown = Array(meter.levels.suffix(60))
        WaveBars(peaks: Array(repeating: 0, count: max(0, 60 - shown.count)) + shown,
                 progress: 1, lit: Palette.danger)
            .decorative()
    }
}

/// Loudness as a row of bars.
struct WaveBars: View {
    let peaks: [Float]
    /// How much of it is drawn lit, 0...1.
    var progress: Double = 1
    var lit: Color = Palette.meterLit
    var height: CGFloat = 40

    var body: some View {
        Canvas { context, size in
            guard peaks.count > 1 else { return }
            let step = size.width / CGFloat(peaks.count)
            let width = max(2, step * 0.55)
            for (i, peak) in peaks.enumerated() {
                let tall = max(3, CGFloat(peak) * size.height)
                let bar = CGRect(x: CGFloat(i) * step + (step - width) / 2, y: (size.height - tall) / 2,
                                 width: width, height: tall)
                let on = (Double(i) + 0.5) / Double(peaks.count) <= progress
                context.fill(Path(roundedRect: bar, cornerRadius: width / 2),
                             with: .color(on ? lit : Palette.strokeStrong))
            }
        }
        .frame(height: height)
    }
}

// MARK: - Playing

/// One recording, with a play button and a way to delete it.
struct RecordingRow: View {
    let recording: Recording
    var showsTitle = false

    @EnvironmentObject private var store: AppStore
    @StateObject private var player = RecordingPlayer()
    @State private var confirmingDelete = false

    private var url: URL { store.recordings.url(for: recording.id) }
    private var date: String { recording.date.formatted(date: .abbreviated, time: .shortened) }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 12) {
                Button {
                    Haptics.tap()
                    player.toggle(url)
                } label: {
                    Image(systemName: player.isPlaying ? "pause.fill" : "play.fill")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(Palette.canvas)
                        .frame(width: 48, height: 48)
                        .background(Circle().fill(Palette.textPrimary))
                }
                .buttonStyle(PressableButtonStyle(scale: 0.94, haptic: false))
                .accessibilityLabel("\(player.isPlaying ? "Pause" : "Play") recording of \(recording.title), \(date)")

                VStack(alignment: .leading, spacing: 3) {
                    Text(showsTitle ? recording.title : date)
                        .font(.appBodyMedium)
                        .foregroundStyle(Palette.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(showsTitle ? "\(date), \(recording.length)" : recording.length)
                        .font(.appFootnote)
                        .foregroundStyle(Palette.textSecondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                Button {
                    Haptics.tap()
                    confirmingDelete = true
                } label: {
                    Image(systemName: "trash")
                        .font(.system(size: 16, weight: .medium))
                        .foregroundStyle(Palette.textSecondary)
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(PressableButtonStyle(haptic: false))
                .accessibilityLabel("Delete recording of \(recording.title), \(date)")
            }

            wave

            if !player.isMissing { SpeechSection(recording: recording) }

            if player.isMissing {
                Text("This recording cannot be played. You can delete it.")
                    .font(.appFootnote)
                    .foregroundStyle(Palette.textSecondary)
            }
        }
        .padding(.vertical, 12)
        .onDisappear { player.pause() }
        .confirmationDialog("Delete this recording?", isPresented: $confirmingDelete, titleVisibility: .visible) {
            Button("Delete", role: .destructive) {
                player.pause()
                withAnimation(Motion.snappy) { store.recordings.delete(recording.id) }
            }
            Button("Cancel", role: .cancel) { }
        }
    }

    /// Tap a place in the sound to play from there.
    private var wave: some View {
        GeometryReader { geo in
            WaveBars(peaks: recording.peaks, progress: player.progress)
                .contentShape(Rectangle())
                .gesture(SpatialTapGesture().onEnded { tap in
                    Haptics.select()
                    player.seek(url, to: tap.location.x / max(1, geo.size.width))
                })
        }
        .frame(height: 40)
        .accessibilityElement()
        .accessibilityLabel("Position")
        .accessibilityValue("\(Int(player.progress * 100)) percent")
        .accessibilityAdjustableAction { direction in
            let step = direction == .increment ? 0.1 : -0.1
            player.seek(url, to: player.progress + step)
        }
    }
}

/// The recordings of one roleplay or presentation. Watches the store itself,
/// because `AppStore` does not pass its changes on (§8.11).
struct RecordingsOf: View {
    @ObservedObject var recordings: RecordingStore
    let subject: String
    var title = "Your recordings"

    var body: some View {
        let mine = recordings.recordings(of: subject)
        if !mine.isEmpty {
            PageSection(title: title) {
                ForEach(Array(mine.enumerated()), id: \.element.id) { index, recording in
                    if index > 0 { RowLine() }
                    RecordingRow(recording: recording)
                }
            }
        }
    }
}

// MARK: - All of them

struct RecordingsView: View {
    @ObservedObject var recordings: RecordingStore
    @State private var confirmingAll = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Metrics.tileGap) {
                if recordings.all.isEmpty {
                    EmptyStateView(systemImage: "mic",
                                   title: "No recordings",
                                   message: "Record yourself on the Present step of a roleplay and it will be here.")
                        .appCard()
                } else {
                    PageSection {
                        ForEach(Array(recordings.all.enumerated()), id: \.element.id) { index, recording in
                            if index > 0 { RowLine() }
                            RecordingRow(recording: recording, showsTitle: true)
                        }
                    }
                    PageNote("Glass keeps your last \(RecordingStore.limit) recordings. They stay on this phone and are not in a backup.")
                    SecondaryButton(title: "Delete all recordings") { confirmingAll = true }
                }
            }
            .padding(Metrics.tileGap)
            .padding(.bottom, 20)
        }
        .appCanvas()
        .bluePage("Recordings")
        .confirmationDialog("Delete all recordings?", isPresented: $confirmingAll, titleVisibility: .visible) {
            Button("Delete all", role: .destructive) {
                withAnimation(Motion.snappy) { recordings.deleteAll() }
                Haptics.warning()
            }
            Button("Cancel", role: .cancel) { }
        } message: {
            Text("This cannot be undone.")
        }
    }
}
