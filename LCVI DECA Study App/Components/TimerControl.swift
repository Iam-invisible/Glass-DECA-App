//
//  TimerControl.swift
//  LCVI DECA Study App
//
//  DECA-style preparation and presentation timers.
//

import Combine
import SwiftUI

@MainActor
final class CountdownTimer: ObservableObject {
    @Published private(set) var remaining: TimeInterval
    @Published private(set) var isRunning = false
    @Published private(set) var isFinished = false

    private(set) var total: TimeInterval
    private var ticker: AnyCancellable?
    private var firedMarks: Set<Int> = []
    /// When the countdown reaches zero, while it runs. `remaining` is read off
    /// the wall clock rather than counted down a tick at a time: a timer does
    /// not fire while the app is in the background and a busy main thread
    /// delivers ticks late, and both used to add prep time the drill does not
    /// give on the day.
    private var endDate: Date?

    /// Seconds at which a haptic warning fires.
    var warningMarks: [Int] = [60, 30, 10]

    var onFinish: (() -> Void)?

    init(minutes: Int) {
        self.total = TimeInterval(minutes * 60)
        self.remaining = TimeInterval(minutes * 60)
    }

    var progress: Double {
        total <= 0 ? 0 : max(0, min(1, remaining / total))
    }

    var isCritical: Bool { remaining <= 30 && remaining > 0 }
    var isWarning: Bool { remaining <= 60 && remaining > 30 }

    var display: String {
        let clamped = max(0, Int(remaining.rounded()))
        return String(format: "%d:%02d", clamped / 60, clamped % 60)
    }

    var elapsed: TimeInterval { max(0, total - remaining) }

    func setMinutes(_ minutes: Int) {
        stop()
        total = TimeInterval(minutes * 60)
        remaining = total
        isFinished = false
        firedMarks.removeAll()
    }

    func start() {
        guard !isRunning, remaining > 0 else { return }
        isRunning = true
        isFinished = false
        endDate = Date().addingTimeInterval(remaining)
        Haptics.tap()
        ticker = Timer.publish(every: 0.1, on: .main, in: .common)
            .autoconnect()
            .sink { [weak self] _ in self?.tick() }
    }

    func pause() {
        guard isRunning else { return }
        Haptics.tap()
        // Bring `remaining` up to the clock before freezing it. If the time
        // ran out while the app was away, this finishes the countdown.
        tick()
        stop()
    }

    func toggle() {
        isRunning ? pause() : start()
    }

    func reset() {
        stop()
        remaining = total
        isFinished = false
        firedMarks.removeAll()
        Haptics.select()
    }

    private func stop() {
        isRunning = false
        endDate = nil
        ticker?.cancel()
        ticker = nil
    }

    private func tick() {
        guard let endDate else { return }
        remaining = max(0, endDate.timeIntervalSinceNow)
        let whole = Int(remaining.rounded())

        if warningMarks.contains(whole), !firedMarks.contains(whole) {
            firedMarks.insert(whole)
            Haptics.warning()
        }

        if remaining <= 0 {
            stop()
            isFinished = true
            Haptics.sessionComplete()
            onFinish?()
        }
    }

    deinit {
        ticker?.cancel()
    }
}

struct TimerControl: View {
    @ObservedObject var timer: CountdownTimer
    var title: String
    var tint: Color = Palette.meterLit

    private var activeTint: Color {
        if timer.isFinished { return Palette.danger }
        if timer.isCritical { return Palette.danger }
        if timer.isWarning { return Palette.emphasis }
        return tint
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline) {
                Text(title)
                    .font(.appSectionTitle)
                    .foregroundStyle(Palette.textPrimary)
                Spacer(minLength: 8)
                Text(timer.isFinished ? "Time's up" : (timer.isRunning ? "Running" : "Paused"))
                    .font(.appFootnote)
                    .foregroundStyle(Palette.textSecondary)
            }

            Text(timer.display)
                .font(.numeric(64, weight: .regular))
                .foregroundStyle(timer.isCritical || timer.isFinished ? Palette.danger : Palette.textPrimary)
                .monospacedDigit()
                .contentTransition(.identity)
                .lineLimit(1)
                .minimumScaleFactor(0.6)

            TickRow(progress: timer.progress, lit: activeTint, unlit: Palette.strokeStrong, height: 20)
                .decorative()

            HStack(spacing: 8) {
                PrimaryButton(title: timer.isRunning ? "Pause" : (timer.remaining < timer.total ? "Resume" : "Start"),
                              systemImage: timer.isRunning ? "pause.fill" : "play.fill",
                              isEnabled: timer.remaining > 0,
                              minHeight: 54) {
                    timer.toggle()
                }
                Button {
                    Haptics.tap()
                    timer.reset()
                } label: {
                    Image(systemName: "arrow.counterclockwise")
                        .font(.system(size: 17, weight: .medium))
                        .frame(width: 54, height: 54)
                        .foregroundStyle(Palette.textPrimary)
                        .background(Circle().fill(Palette.cardSunken))
                }
                .buttonStyle(PressableButtonStyle(haptic: false))
                .accessibilityLabel("Reset timer")
            }
            .padding(.top, 18)
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("\(title) timer")
        .accessibilityValue("\(timer.display) remaining")
    }
}

/// A compact elapsed-time / countdown label for exam headers.
struct TimerPill: View {
    let text: String
    var isWarning: Bool = false

    var body: some View {
        HStack(spacing: 5) {
            Image(systemName: "clock")
                .font(.system(size: 11, weight: .bold))
            Text(text)
                .font(.appCaptionBold)
                .monospacedDigit()
        }
        .foregroundStyle(isWarning ? Palette.danger : Palette.textSecondary)
        .padding(.horizontal, 9)
        .padding(.vertical, 5)
        .background(Capsule().fill(isWarning ? Palette.dangerSoft : Palette.cardSunken))
        .accessibilityLabel("Time remaining \(text)")
    }
}
