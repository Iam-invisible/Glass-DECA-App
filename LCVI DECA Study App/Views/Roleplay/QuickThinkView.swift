//
//  QuickThinkView.swift
//  LCVI DECA Study App
//
//  Fast roleplay response drill: scenario, short timer, typed answer, feedback.
//

import SwiftUI

struct QuickThinkView: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss
    @Environment(\.glassReduceMotion) private var reduceMotion
    @FocusState private var editorFocused: Bool

    @State private var scenario: QuickThinkScenario?
    @State private var response = ""
    @State private var feedback: QuickThinkFeedback?
    @State private var usedAI = false
    @State private var isThinking = false
    /// True while finished feedback waits for the matrix's wave to reach the
    /// core, so the submit button keeps its dots through the hold.
    @State private var holdingFeedback = false
    @State private var useTimer = true
    @State private var started = false
    @State private var startedAt = Date()

    @StateObject private var timer = CountdownTimer(minutes: 2)

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: Metrics.stackSpacing) {
                    if let scenario {
                        scenarioCard(scenario)

                        if feedback != nil || isThinking || holdingFeedback {
                            // The compose block is the waiting state: it stays
                            // on screen, busy button and all, until the wave is
                            // back at the core and the feedback bursts out of
                            // it. See `AIAnswerReveal`.
                            AIAnswerReveal(isReady: feedback != nil,
                                           origin: LiquidBurst.underButton,
                                           edge: .cards,
                                           onHold: { holdingFeedback = $0 }) {
                                feedbackView
                            } waiting: {
                                composeBlock(scenario)
                            }
                            .aiRevealSpace()
                        } else {
                            composeBlock(scenario)
                        }
                    } else {
                        EmptyStateView(systemImage: "brain.head.profile",
                                       title: "No scenarios yet",
                                       message: "Quick Think scenarios for your cluster will appear here.")
                            .appCard()
                    }
                }
                .padding(.horizontal, Metrics.gutter)
                .padding(.top, 10)
                .padding(.bottom, 28)
            }
            .appCanvas()
            .navigationTitle("Quick Think")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { finishAndClose() }
                }
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        Haptics.tap()
                        newScenario()
                    } label: {
                        Image(systemName: "shuffle")
                    }
                    .accessibilityLabel("New scenario")
                    // Feedback belongs to the scenario it was asked about, so
                    // the scenario cannot change while it is being written.
                    .disabled(isThinking || holdingFeedback)
                }
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Done") { editorFocused = false }
                }
            }
        }
        .celebrationLayer(isFullScreen: true)
        .bunnyLayer(isFullScreen: true)
        .onAppear {
            if scenario == nil { newScenario() }
        }
    }

    // MARK: Scenario

    private func scenarioCard(_ scenario: QuickThinkScenario) -> some View {
        VStack(alignment: .leading, spacing: 11) {
            HStack(spacing: 6) {
                TagPill(text: scenario.cluster.shortName,
                        color: scenario.cluster.tint,
                        soft: scenario.cluster.tint.opacity(0.13),
                        icon: scenario.cluster.symbol)
                TagPill(text: scenario.focus, color: Palette.emphasis, soft: Palette.emphasisSoft)
                Spacer(minLength: 0)
            }
            Text(scenario.prompt)
                .font(.appBodyMedium)
                .foregroundStyle(Palette.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            Divider().overlay(Palette.stroke)
            ContentReportButton(report: .quickThink(scenario))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .appCard(padding: 17)
        .accessibilityElement(children: .contain)
    }

    // MARK: Timer

    private var timerCard: some View {
        HStack(spacing: 14) {
            ZStack {
                ProgressRing(progress: timer.progress,
                             lineWidth: 6,
                             tint: timer.isCritical ? Palette.danger : Palette.accent,
                             animated: false)
                    .frame(width: 52, height: 52)
                Text(timer.display)
                    .font(.numeric(14))
                    .foregroundStyle(Palette.textPrimary)
                    .monospacedDigit()
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(timer.isRunning ? "Answer while the clock runs" : "Two minutes to answer")
                    .font(.appFootnote.weight(.medium))
                    .foregroundStyle(Palette.textPrimary)
                Text("The timer is a guide, not a hard stop.")
                    .font(.appCaption)
                    .foregroundStyle(Palette.textTertiary)
            }

            Spacer(minLength: 0)

            Button {
                timer.toggle()
            } label: {
                Image(systemName: timer.isRunning ? "pause.fill" : "play.fill")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(Palette.canvas)
                    .frame(width: 38, height: 38)
                    .background(Circle().fill(timer.isRunning ? Palette.emphasis : Palette.accent))
                    .hitTarget()
            }
            .buttonStyle(PressableButtonStyle(haptic: false))
            .accessibilityLabel(timer.isRunning ? "Pause timer" : "Start timer")
        }
        .appCard(padding: 13)
    }

    // MARK: Editor

    private var editor: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack {
                Label("Your answer", systemImage: "text.cursor")
                    .font(.appCaptionBold)
                    .foregroundStyle(Palette.textSecondary)
                Spacer()
                Toggle("Timer", isOn: $useTimer)
                    .font(.appCaption)
                    .tint(Palette.accent)
                    .fixedSize()
                    .onChange(of: useTimer) { on in
                        if !on { timer.pause() }
                    }
            }

            TextEditor(text: $response)
                .font(.appCallout)
                .frame(minHeight: 190)
                .scrollContentBackground(.hidden)
                .background(Palette.cardSunken)
                .cornerRadius(10)
                .focused($editorFocused)
                // Locked while the answer is being assessed, so the answer
                // shown beside the feedback is the one that was read.
                .disabled(isThinking || holdingFeedback)
                .overlay(alignment: .topLeading) {
                    if response.isEmpty {
                        Text("Say what you'd actually say to the judge. State your recommendation, then support it.")
                            .font(.appCallout)
                            .foregroundStyle(Palette.textTertiary)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 10)
                            .allowsHitTesting(false)
                    }
                }
                .onChange(of: response) { _ in
                    guard !started else { return }
                    started = true
                    startedAt = Date()
                    if useTimer { timer.start() }
                }
                .accessibilityLabel("Your Quick Think answer")

            Text("\(wordCount) word\(wordCount == 1 ? "" : "s")")
                .font(.appCaption)
                .foregroundStyle(Palette.textTertiary)
                .monospacedDigit()
        }
        .appCard()
    }

    private var wordCount: Int {
        response.split(whereSeparator: { $0.isWhitespace || $0.isNewline }).count
    }

    /// Timer, editor and submit button as one block, so the reveal can use the
    /// whole thing as its waiting state without the call site repeating it.
    private func composeBlock(_ scenario: QuickThinkScenario) -> some View {
        VStack(spacing: Metrics.stackSpacing) {
            if useTimer { timerCard }
            editor
            submitButton(scenario)
        }
    }

    private func submitButton(_ scenario: QuickThinkScenario) -> some View {
        VStack(spacing: 9) {
            PrimaryButton(title: isThinking || holdingFeedback ? "Analysing…" : "Get feedback",
                          systemImage: isThinking || holdingFeedback ? nil : "checkmark",
                          isEnabled: wordCount >= 5 && !isThinking && !holdingFeedback,
                          isBusy: isThinking || holdingFeedback) {
                submit(scenario)
            }
            // The feedback flows out of this button. See `AIAnswerReveal`.
            .aiRevealSource()
            if wordCount < 5 {
                Text("Write at least a sentence to get useful feedback.")
                    .font(.appCaption)
                    .foregroundStyle(Palette.textTertiary)
            }
            if !store.ai.isUsable {
                Text("AI coaching isn't available on this device. Glass will show a structured self-check instead.")
                    .font(.appCaption)
                    .foregroundStyle(Palette.textTertiary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    // MARK: Feedback

    @ViewBuilder
    private var feedbackView: some View {
        if let feedback {
            VStack(spacing: Metrics.stackSpacing) {
                // Bind the header to its report with `headerGap`.
                VStack(alignment: .leading, spacing: Metrics.headerGap) {
                HStack(spacing: 8) {
                    Image(systemName: usedAI ? "sparkles" : "checklist")
                        .foregroundStyle(Palette.accent)
                    Text(usedAI ? "On-device coaching" : "Self-check")
                        .font(.appCaptionBold)
                        .foregroundStyle(Palette.accent)
                    Spacer()
                    Text("\(wordCount) words")
                        .font(.appCaption)
                        .foregroundStyle(Palette.textTertiary)
                        .monospacedDigit()
                }

                // In self-check mode nothing has read the answer, so every
                // heading is phrased as something for the student to check
                // rather than a finding, and it is one group rather than
                // three, because there are no findings to sort into worked,
                // to-fix and next-time. See `CoachingReport.selfCheck`.
                if feedback.isSelfCheck {
                    Text("No AI coaching on this device, so nothing here is based on reading your answer. Use it as a checklist against what you wrote.")
                        .font(.appCaption)
                        .foregroundStyle(Palette.textTertiary)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)

                    CoachingReport.selfCheck([
                        ("Check this first", feedback.strongest),
                        ("Length", feedback.weakest),
                        ("Focus area for this prompt", feedback.conceptUsedWell),
                        ("Run this checklist", feedback.conceptMissing),
                        ("Phrasing that scores", feedback.moreProfessional),
                        ("Structure to aim for", feedback.strongerAnswer)
                    ])
                } else {
                    CoachingReport.quickThink(strongest: feedback.strongest,
                                              weakest: feedback.weakest,
                                              conceptUsedWell: feedback.conceptUsedWell,
                                              conceptMissing: feedback.conceptMissing,
                                              moreProfessional: feedback.moreProfessional,
                                              strongerAnswer: feedback.strongerAnswer)
                }
                }

                VStack(alignment: .leading, spacing: 7) {
                    Label("Your answer", systemImage: "text.quote")
                        .font(.appCaptionBold)
                        .foregroundStyle(Palette.textSecondary)
                    Text(response)
                        .font(.appFootnote)
                        .foregroundStyle(Palette.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .appCard()

                PrimaryButton(title: "Next scenario", systemImage: "arrow.right") {
                    newScenario()
                }
                SecondaryButton(title: "Done", systemImage: "checkmark") {
                    finishAndClose()
                }
            }
            .transition(reduceMotion ? .opacity : .move(edge: .bottom).combined(with: .opacity))
        }
    }


    // MARK: Actions

    private func newScenario() {
        var pool = SeedQuickThink.scenarios(for: store.settings.selectionCluster,
                                             eventCode: store.settings.event?.code)
        if pool.isEmpty { pool = SeedQuickThink.all }
        let next = pool.filter { $0.id != scenario?.id }.randomElement() ?? pool.first
        withAnimation(reduceMotion ? nil : Motion.snappy) {
            scenario = next
            response = ""
            feedback = nil
            usedAI = false
            started = false
        }
        timer.setMinutes(2)
        editorFocused = false
    }

    private func submit(_ scenario: QuickThinkScenario) {
        editorFocused = false
        timer.pause()
        let seconds = started ? Date().timeIntervalSince(startedAt) : 0

        guard store.ai.isUsable else {
            let manual = QuickThinkFeedback.manual(scenario: scenario, response: response)
            Haptics.success()
            withAnimation(Motion.reveal) {
                feedback = manual
                usedAI = false
            }
            _ = store.saveQuickThink(scenario: scenario, response: response,
                                 feedback: manual, seconds: seconds, usedAI: false)
            return
        }

        // Captured, so the record pairs this scenario with this answer even
        // if the screen has moved on by the time the model replies.
        let answer = response
        isThinking = true
        Task { @MainActor in
            let result = await store.ai.improveQuickThink(scenario: scenario, response: answer)
            isThinking = false
            let final = result ?? QuickThinkFeedback.manual(scenario: scenario, response: answer)
            // Shown only under the scenario it was asked about.
            if self.scenario?.id == scenario.id {
                Haptics.success()
                withAnimation(Motion.reveal) {
                    feedback = final
                    usedAI = result != nil
                }
            }
            _ = store.saveQuickThink(scenario: scenario, response: answer,
                                 feedback: final, seconds: seconds, usedAI: result != nil)
        }
    }

    private func finishAndClose() {
        timer.pause()
        dismiss()
    }
}
