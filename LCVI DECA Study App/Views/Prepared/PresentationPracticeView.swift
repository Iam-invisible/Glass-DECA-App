//
//  PresentationPracticeView.swift
//  LCVI DECA Study App
//
//  Fifteen minutes on one clock, as it is with a judge: the talk, then their
//  questions in whatever time the talk left.
//

import SwiftUI

struct PresentationPracticeView: View {
    let guide: PreparedEvent

    @EnvironmentObject private var store: AppStore
    @Environment(\.glassReduceMotion) private var reduceMotion
    @StateObject private var recorder = VoiceRecorder()
    @StateObject private var timer = CountdownTimer(minutes: PreparedEvent.minutes)

    private enum Stage { case talk, questions, done }
    @State private var stage: Stage = .talk
    /// Minutes the student wants left for the judge.
    @State private var kept = 5
    @State private var questions: [PreparedEvent.Question] = []
    @State private var index = 0
    @State private var showsTip = false
    @State private var talkSeconds: TimeInterval = 0

    private var question: PreparedEvent.Question? {
        questions.indices.contains(index) ? questions[index] : nil
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Metrics.tileGap) {
                switch stage {
                case .talk:      talk
                case .questions: asking
                case .done:      summary
                }
            }
            .padding(Metrics.tileGap)
            .padding(.top, 6)
            .padding(.bottom, 12)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) { FootBar { foot } }
        .appCanvas()
        .bluePage("Practise presenting")
        .onAppear {
            if questions.isEmpty { questions = guide.questions.shuffled() }
            timer.warningMarks = [kept * 60, 60]
            timer.onFinish = { finish() }
        }
        .onDisappear {
            timer.pause()
            recorder.finish()
        }
        .onChange(of: kept) { timer.warningMarks = [$0 * 60, 60] }
    }

    @ViewBuilder
    private var clock: some View {
        TimerControl(timer: timer, title: stage == .talk ? "Your talk" : "Questions")
            .appCard(padding: 20)
        RecorderCard(recorder: recorder, subject: Recording.prepared(guide.kind), title: guide.name) {
            if !timer.isRunning { timer.start() }
        }
    }

    // MARK: Talk

    @ViewBuilder
    private var talk: some View {
        clock
        PageSection {
            AppStepper(value: $kept, in: 2...8) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Time for questions")
                        .font(.appBodyMedium)
                        .foregroundStyle(Palette.textPrimary)
                    Text("\(kept) minutes, so talk for \(PreparedEvent.minutes - kept)")
                        .font(.appFootnote)
                        .foregroundStyle(Palette.textSecondary)
                }
            }
            .padding(.vertical, 11)
            .frame(minHeight: 60)
        }
        PageNote("Your phone buzzes when it is time to stop talking.")
        PageSection(title: "Cover these") {
            ForEach(Array(guide.spokenSections.enumerated()), id: \.element.id) { index, section in
                if index > 0 { RowLine() }
                Text(section.title)
                    .font(.appCallout)
                    .foregroundStyle(Palette.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                    .padding(.vertical, 4)
            }
        }
    }

    // MARK: Questions

    @ViewBuilder
    private var asking: some View {
        if let question {
            VStack(alignment: .leading, spacing: 14) {
                Text("The judge asks")
                    .font(.appFootnote.weight(.medium))
                    .foregroundStyle(Palette.textSecondary)
                Text(question.text)
                    .font(.appStem)
                    .foregroundStyle(Palette.textPrimary)
                    .lineSpacing(4)
                    .fixedSize(horizontal: false, vertical: true)
                if showsTip {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("A good answer")
                            .font(.appFootnote.weight(.medium))
                            .foregroundStyle(Palette.textSecondary)
                        Text(question.tip)
                            .font(.appCallout)
                            .foregroundStyle(Palette.textPrimary)
                            .lineSpacing(3)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .accessibilityElement(children: .combine)
                    .transition(.opacity)
                } else {
                    PageNoteButton(title: "Show what a good answer does") {
                        withAnimation(reduceMotion ? nil : Motion.gentle) { showsTip = true }
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .appCard(padding: 20)
        }
        clock
        PageNote("Answer out loud before you look. These are practice questions written for Glass.")
    }

    // MARK: Done

    private var answered: Int { min(index + 1, questions.count) }

    @ViewBuilder
    private var summary: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("You talked for")
                .font(.appFootnote.weight(.medium))
                .foregroundStyle(Palette.textSecondary)
            TwoTone(value: String(format: "%d:%02d", Int(talkSeconds) / 60, Int(talkSeconds) % 60), size: 56)
            Text(talkNote)
                .font(.appCallout)
                .foregroundStyle(Palette.textPrimary)
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .appCard(padding: 20)

        RecordingsOf(recordings: store.recordings, subject: Recording.prepared(guide.kind), title: "Listen back")

        if talkSeconds < Double(PreparedEvent.minutes * 60) - 1 {
            PageSection(title: "The judge asked") {
                ForEach(Array(questions.prefix(answered).enumerated()), id: \.element.id) { index, question in
                    if index > 0 { RowLine() }
                    VStack(alignment: .leading, spacing: 4) {
                        Text(question.text)
                            .font(.appCallout.weight(.medium))
                            .foregroundStyle(Palette.textPrimary)
                        Text(question.tip)
                            .font(.appFootnote)
                            .foregroundStyle(Palette.textSecondary)
                    }
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.vertical, 12)
                    .accessibilityElement(children: .combine)
                }
            }
        }
    }

    private var talkNote: String {
        let target = Double((PreparedEvent.minutes - kept) * 60)
        let minutes = PreparedEvent.minutes - kept
        if talkSeconds >= Double(PreparedEvent.minutes * 60) - 1 {
            return "That used all \(PreparedEvent.minutes) minutes and left none for questions. Cut a section and try again."
        }
        if talkSeconds > target + 30 {
            return "You planned \(minutes) minutes. Find one section to shorten."
        }
        if talkSeconds < target - 90 {
            return "You planned \(minutes) minutes, so there is room to explain your strongest section."
        }
        return "That is close to the \(minutes) minutes you planned."
    }

    // MARK: Foot

    @ViewBuilder
    private var foot: some View {
        switch stage {
        case .talk:
            PrimaryButton(title: "Take questions", isEnabled: timer.elapsed > 0) {
                talkSeconds = timer.elapsed
                if !timer.isRunning { timer.start() }
                move(to: .questions)
            }
        case .questions:
            AdaptiveStack(horizontalSpacing: 8, verticalSpacing: 8) {
                AXGate { isAX in
                    SecondaryButton(title: "Finish") { finish() }
                        .frame(width: isAX ? nil : 110)
                }
                PrimaryButton(title: "Next question", isEnabled: index + 1 < questions.count, minHeight: 54) {
                    withAnimation(reduceMotion ? nil : Motion.snappy) {
                        showsTip = false
                        index += 1
                    }
                }
            }
        case .done:
            PrimaryButton(title: "Go again", systemImage: "arrow.counterclockwise") {
                // The ones not asked yet come first next time.
                questions = Array(questions.dropFirst(answered)).shuffled() + questions.prefix(answered).shuffled()
                index = 0
                showsTip = false
                timer.reset()
                move(to: .talk)
            }
        }
    }

    private func finish() {
        guard stage != .done else { return }
        if stage == .talk { talkSeconds = timer.elapsed }
        timer.pause()
        recorder.finish()
        move(to: .done)
    }

    private func move(to next: Stage) {
        Haptics.tap()
        withAnimation(reduceMotion ? nil : Motion.snappy) { stage = next }
    }
}

/// A quiet button inside a card.
struct PageNoteButton: View {
    let title: String
    let action: () -> Void

    var body: some View {
        Button {
            Haptics.tap()
            action()
        } label: {
            Text(title)
                .font(.appFootnote.weight(.semibold))
                .foregroundStyle(Palette.textPrimary)
                .frame(maxWidth: .infinity)
                .relaxedFrame(height: 46)
                .background(Capsule(style: .continuous).fill(Palette.cardSunken))
        }
        .buttonStyle(PressableButtonStyle(scale: 0.97, haptic: false))
    }
}
