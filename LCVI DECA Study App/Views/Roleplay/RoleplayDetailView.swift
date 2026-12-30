//
//  RoleplayDetailView.swift
//  LCVI DECA Study App
//
//  Briefing → prep timer → presentation timer → the judge's questions → rubric.
//

import CoreData
import SwiftUI

struct RoleplayDetailView: View {
    let prompt: RoleplayPromptData

    @EnvironmentObject private var store: AppStore
    @Environment(\.glassReduceMotion) private var reduceMotion

    enum Phase: Int { case briefing, prep, present, questions, review }
    enum PrepMode: String, CaseIterable, Identifiable {
        case structured
        case free

        var id: String { rawValue }

        var title: String {
            switch self {
            case .structured: return "Structured"
            case .free:       return "Free"
            }
        }
    }

    @State private var phase: Phase = .briefing
    @State private var prepMode: PrepMode = .structured
    @State private var notes = ""
    @State private var structuredGreeting = ""
    @State private var structuredProblem = ""
    @State private var structuredRecommendation = ""
    @State private var structuredEvidence = ""
    @State private var structuredRisks = ""
    @State private var structuredClose = ""
    @State private var transcript = ""
    @State private var scores: [RubricCategory: Int] = [:]
    @State private var aiFeedback: RoleplayAIFeedback?
    @State private var aiTips: String?
    // Tips and judge feedback wait and fail separately. Sharing one flag drew
    // the judge's button busy while tips were being written, skipped the
    // feedback request, and blamed feedback for a tips failure.
    @State private var isLoadingTips = false
    @State private var tipsFailed = false
    @State private var isLoadingFeedback = false
    @State private var feedbackFailed = false
    @State private var saved = false
    @State private var covered: Set<String> = []
    @State private var pastAttempts: [CDRoleplayResponse] = []

    /// Picked the first time the judge's step opens, then kept.
    @State private var questions: [JudgeQuestion] = []
    @State private var questionIndex = 0
    /// Typed answers, by question.
    @State private var answers: [String: String] = [:]

    @StateObject private var prepTimer: CountdownTimer
    @StateObject private var presentTimer: CountdownTimer
    @StateObject private var recorder = VoiceRecorder()
    /// What the phone heard in this practice's recording, once checked.
    @State private var spoken = ""

    init(prompt: RoleplayPromptData) {
        self.prompt = prompt
        _prepTimer = StateObject(wrappedValue: CountdownTimer(minutes: prompt.prepMinutes))
        _presentTimer = StateObject(wrappedValue: CountdownTimer(minutes: prompt.presentMinutes))
    }

    var body: some View {
        ScrollView {
            VStack(spacing: Metrics.stackSpacing) {
                phasePicker
                    .padding(.horizontal, 6)

                switch phase {
                case .briefing: briefing
                case .prep:     prepSection
                case .present:  presentSection
                case .questions:
                    JudgeQuestionStep(questions: questions,
                                      index: $questionIndex,
                                      answers: $answers,
                                      secondsLeft: presentTimer.remaining,
                                      recorder: recorder,
                                      subject: Recording.roleplay(prompt.id),
                                      title: prompt.title,
                                      onFinish: finish)
                case .review:   reviewSection
                }
            }
            .padding(.horizontal, Metrics.tileGap)
            .padding(.top, 14)
            .padding(.bottom, 28)
        }
        .appCanvas()
        .bluePage(prompt.title)
        .animation(reduceMotion ? nil : Motion.snappy, value: phase)
        .onAppear {
            pastAttempts = store.roleplayResponses(promptID: prompt.id)
            if scores.isEmpty {
                RubricCategory.allCases.forEach { scores[$0] = 3 }
            }
            store.ai.prewarm(loadingCoach: false)
        }
        // Leaving the step or the screen keeps what was recorded so far.
        // The judge's questions carry on the same recording, as they do on
        // the day.
        .onChange(of: phase) {
            // Feedback is the next thing asked for.
            if $0 == .present { store.ai.prewarm() }
            if $0 == .questions || $0 == .review { presentTimer.pause() }
            if $0 == .questions, questions.isEmpty { questions = JudgeQuestions.pick(for: prompt, avoiding: askedBefore) }
            if $0 != .present && $0 != .questions { recorder.finish() }
        }
        .onDisappear { recorder.finish() }
        // The store's changes do not reach this screen by themselves (§8.11).
        .onReceive(store.recordings.$all) { all in
            spoken = all.first { $0.id == recorder.latest?.id }?.report?.text ?? ""
        }
    }

    // MARK: Phase picker

    private var phasePicker: some View {
        AppSegmentedPicker("Step", selection: $phase,
                           options: [Phase.briefing, .prep, .present, .questions, .review]) { label(for: $0) }
    }

    private func label(for phase: Phase) -> String {
        switch phase {
        case .briefing: return "Brief"
        case .prep:     return "Prep"
        case .present:  return "Present"
        case .questions: return "Judge"
        case .review:   return "Review"
        }
    }

    // MARK: Briefing

    private var briefing: some View {
        VStack(spacing: Metrics.tileGap) {
            VStack(alignment: .leading, spacing: 16) {
                AdaptiveStack(horizontalSpacing: 6, verticalSpacing: 6) {
                    pageChip("\(prompt.prepMinutes) min prep")
                    pageChip("\(prompt.presentMinutes) min present")
                    pageChip(prompt.difficulty.title)
                    AXGate { if !$0 { Spacer(minLength: 0) } }
                }
                Text(prompt.situation)
                    .font(.appBody)
                    .lineSpacing(4)
                    .foregroundStyle(Palette.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                roleLine("Your role", prompt.userRole)
                roleLine("The judge", prompt.judgeRole)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .appCard(padding: 20)

            if !prompt.performanceIndicators.isEmpty { coverThese }

            if store.ai.isUsable {
                aiTipsCard
            }

            PrimaryButton(title: "Start preparation", systemImage: "play.fill") {
                withAnimation(Motion.snappy) { phase = .prep }
                prepTimer.start()
            }

            if !pastAttempts.isEmpty {
                pastAttemptsCard
            }

            RecordingsOf(recordings: store.recordings, subject: Recording.roleplay(prompt.id))

            ContentReportButton(report: .roleplay(prompt))
                .padding(.horizontal, 12)
                .padding(.top, 4)
        }
    }

    private var aiTipsCard: some View {
        VStack(alignment: .leading, spacing: 9) {
            if isLoadingTips || aiTips != nil {
                AIAnswerReveal(isReady: aiTips != nil) {
                    VStack(alignment: .leading, spacing: 12) {
                        // The label names the result. Above the button it was
                        // saying the button's own words back to it.
                        Label("Preparation tips · on device", systemImage: "sparkles")
                            .font(.appCaptionBold)
                            .foregroundStyle(Palette.accent)
                        AIProse(aiTips ?? "", isTitled: true)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                } waiting: {
                    AIBusyButton(title: "Get roleplay tips")
                }
                .aiRevealSpace()
            } else {
                AIActionButton(title: "Get roleplay tips",
                               hint: "Written on your device from this scenario") {
                    isLoadingTips = true
                    tipsFailed = false
                    Task { @MainActor in
                        aiTips = await store.ai.roleplayTips(prompt: prompt) { aiTips = $0 }
                        isLoadingTips = false
                        if aiTips == nil { tipsFailed = true }
                        if aiTips != nil { Haptics.tap() }
                    }
                }
            }

            if tipsFailed && aiTips == nil {
                Text("AI tips couldn't run right now. The briefing above still has everything you need.")
                    .font(.appFootnote)
                    .foregroundStyle(Palette.textTertiary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .appCard()
    }

    private var pastAttemptsCard: some View {
        PageSection(title: "Your past attempts") {
            ForEach(Array(pastAttempts.prefix(3).enumerated()), id: \.element.objectID) { index, attempt in
                if index > 0 { RowLine() }
                HStack {
                    Text((attempt.date ?? Date()).formatted(date: .abbreviated, time: .shortened))
                        .font(.appCallout)
                        .foregroundStyle(Palette.textPrimary)
                    Spacer(minLength: 8)
                    if attempt.averageScore > 0 {
                        TwoTone(value: String(format: "%.1f", attempt.averageScore), unit: "/5", size: 22)
                    }
                }
                .frame(minHeight: 56)
            }
        }
    }

    private func pageChip(_ text: String) -> some View {
        BlueChip(text: text, ink: Palette.textPrimary, fill: Palette.cardSunken)
    }

    private func roleLine(_ title: String, _ text: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.appFootnote.weight(.medium))
                .foregroundStyle(Palette.textSecondary)
            Text(text)
                .font(.appCallout)
                .foregroundStyle(Palette.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
    }

    /// The indicators a judge scores, ticked off by the student as they plan
    /// and present. The ticks are theirs alone and are not saved.
    private var coverThese: some View {
        let codes = prompt.performanceIndicators
        let left = codes.filter { !covered.contains($0) }.count
        return PageSection(title: "Cover these", note: left == 0 ? "All covered" : "\(left) left") {
            ForEach(Array(codes.enumerated()), id: \.element) { index, code in
                let on = covered.contains(code)
                if index > 0 { RowLine() }
                Button {
                    Haptics.select()
                    withAnimation(reduceMotion ? nil : Motion.quick) {
                        if on { covered.remove(code) } else { covered.insert(code) }
                    }
                } label: {
                    HStack(spacing: 14) {
                        Image(systemName: "checkmark")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(on ? Palette.card : .clear)
                            .frame(width: 30, height: 30)
                            .background(Circle().fill(on ? Palette.meterLit : Palette.cardSunken))
                            .decorative()
                        Text(SeedIndicators.text(forCode: code) ?? code)
                            .font(.appCallout.weight(.medium))
                            .foregroundStyle(on ? Palette.textSecondary : Palette.textPrimary)
                            .multilineTextAlignment(.leading)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .padding(.vertical, 12)
                    .frame(minHeight: 60)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
    }

    // MARK: Prep

    private var prepSection: some View {
        VStack(spacing: Metrics.tileGap) {
            TimerControl(timer: prepTimer, title: "Preparation")
                .appCard(padding: 20)

            PageSection(title: "Prep notes") {
                VStack(alignment: .leading, spacing: 14) {
                AppSegmentedPicker("Prep style", selection: $prepMode,
                                   options: PrepMode.allCases) { $0.title }

                if prepMode == .structured {
                    structuredPrepFields
                } else {
                    freePrepEditor
                }
                }
                .padding(.vertical, 12)
            }

            if !prompt.performanceIndicators.isEmpty { coverThese }

            PrimaryButton(title: "Start presentation", systemImage: "person.wave.2.fill") {
                prepTimer.pause()
                withAnimation(Motion.snappy) { phase = .present }
                presentTimer.start()
            }
        }
    }

    private var freePrepEditor: some View {
        TextEditor(text: $notes)
            .font(.appCallout)
            .frame(minHeight: 170)
            .scrollContentBackground(.hidden)
            .background(Palette.cardSunken)
            .clipShape(RoundedRectangle(cornerRadius: Metrics.controlRadius, style: .continuous))
            .overlay(alignment: .topLeading) {
                if notes.isEmpty {
                    Text("Jot your structure: greeting, the problem, your recommendation, the indicators you'll hit, and your close.")
                        .font(.appCallout)
                        .foregroundStyle(Palette.textTertiary)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 10)
                        .allowsHitTesting(false)
                }
            }
            .accessibilityLabel("Preparation notes")
    }

    private var structuredPrepFields: some View {
        VStack(spacing: 10) {
            prepField(title: "Opening",
                      placeholder: "Greet the judge and name your role.",
                      text: $structuredGreeting)
            prepField(title: "Problem",
                      placeholder: "What business issue needs to be solved?",
                      text: $structuredProblem)
            prepField(title: "Recommendation",
                      placeholder: "What should the business do?",
                      text: $structuredRecommendation)
            prepField(title: "Evidence",
                      placeholder: "Use the indicators, data, costs or customer impact.",
                      text: $structuredEvidence)
            prepField(title: "Risks",
                      placeholder: "Name a tradeoff and how you would reduce it.",
                      text: $structuredRisks)
            prepField(title: "Close",
                      placeholder: "End with next steps and how success will be measured.",
                      text: $structuredClose)
        }
    }

    private func prepField(title: String,
                           placeholder: String,
                           text: Binding<String>) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.appCallout.weight(.medium))
                .foregroundStyle(Palette.textPrimary)
            ZStack(alignment: .topLeading) {
                RoundedRectangle(cornerRadius: Metrics.controlRadius, style: .continuous)
                    .fill(Palette.cardSunken)
                TextEditor(text: text)
                    .font(.appCallout)
                    .frame(minHeight: 76)
                    .scrollContentBackground(.hidden)
                    .background(Color.clear)
                    .padding(.horizontal, -4)
                if text.wrappedValue.isEmpty {
                    Text(placeholder)
                        .font(.appCallout)
                        .foregroundStyle(Palette.textTertiary)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 10)
                        .allowsHitTesting(false)
                }
            }
        }
    }

    /// Whether a failed judge request was probably the model running out of
    /// room rather than a passing fault. A retry cannot fix that one, so the
    /// failure says to shorten the text instead of only offering to retry.
    private var transcriptTooLongForAI: Bool {
        let reading = store.ai.availability == .localCoachAvailable
            ? InputLimits.localCoachReading : InputLimits.appleModelReading
        return response.count + prepNotesText.count > reading
    }

    private var prepNotesText: String {
        if prepMode == .free {
            return notes.trimmingCharacters(in: .whitespacesAndNewlines)
        }

        let rows = [
            ("Opening", structuredGreeting),
            ("Problem", structuredProblem),
            ("Recommendation", structuredRecommendation),
            ("Evidence", structuredEvidence),
            ("Risks", structuredRisks),
            ("Close", structuredClose)
        ]
        return rows
            .map { title, value in
                let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
                return trimmed.isEmpty ? nil : "\(title): \(trimmed)"
            }
            .compactMap { $0 }
            .joined(separator: "\n\n")
    }

    // MARK: Present

    private var presentSection: some View {
        VStack(spacing: Metrics.tileGap) {
            TimerControl(timer: presentTimer, title: "Presentation")
                .appCard(padding: 20)

            RecorderCard(recorder: recorder, subject: Recording.roleplay(prompt.id), title: prompt.title) {
                if !presentTimer.isRunning { presentTimer.start() }
            }

            PageSection(title: "Type what you would say") {
                VStack(alignment: .leading, spacing: 12) {
                    Text(store.ai.isUsable
                         ? "Your typed answer stays on this device and is used to generate rubric feedback."
                         : "You can type instead of recording, or as well, to compare with the rubric on the next step.")
                        .font(.appFootnote)
                        .foregroundStyle(Palette.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                    TextEditor(text: $transcript)
                        .font(.appCallout)
                        .frame(minHeight: 200)
                        .scrollContentBackground(.hidden)
                        .padding(6)
                        .background(Palette.cardSunken)
                        .clipShape(RoundedRectangle(cornerRadius: Metrics.controlRadius, style: .continuous))
                        .accessibilityLabel("Presentation transcript")
                }
                .padding(.bottom, 14)
            }

            if !prompt.performanceIndicators.isEmpty { coverThese }

            if !prepNotesText.isEmpty {
                PageSection(title: "Your prep notes") {
                    Text(prepNotesText)
                        .font(.appCallout)
                        .foregroundStyle(Palette.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.bottom, 14)
                }
            }

            PrimaryButton(title: "Take the judge's questions", systemImage: "questionmark.bubble.fill") {
                withAnimation(Motion.snappy) { phase = .questions }
            }
        }
    }

    // MARK: The judge

    /// The questions put to the student so far, for the review.
    private var asked: [JudgeQuestion] { Array(questions.prefix(questionIndex + 1)) }

    /// The ones they typed an answer to last time, so another go is not the
    /// same two questions.
    private var askedBefore: Set<String> {
        guard let last = pastAttempts.first?.transcript else { return [] }
        let all = prompt.performanceIndicators.compactMap { JudgeQuestions.byCode[$0]?.question }
            + JudgeQuestions.general + JudgeQuestions.selling
        return Set(all.map(\.id).filter(last.contains))
    }

    /// What was typed for the presentation, then each answer under the
    /// question it was for. Saved and read by the AI feedback as one text.
    private var typedResponse: String { withReplies(to: transcript) }

    private func withReplies(to presentation: String) -> String {
        let talk = presentation.trimmingCharacters(in: .whitespacesAndNewlines)
        let replies = asked.compactMap { question -> String? in
            let answer = (answers[question.id] ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            return answer.isEmpty ? nil : "The judge asked: \(question.text)\nAnswer: \(answer)"
        }
        return ([talk] + replies).filter { !$0.isEmpty }.joined(separator: "\n\n")
    }

    /// What the AI feedback reads. What the phone heard stands in for a
    /// presentation that was not typed.
    private var response: String {
        let typedTalk = !transcript.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        return withReplies(to: typedTalk ? transcript : spoken)
    }

    private func finish() {
        withAnimation(Motion.snappy) { phase = .review }
        // Not on the judge's answers alone when there is a recording the
        // student has yet to have checked.
        if store.ai.isUsable && !transcript.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { requestAIFeedback() }
    }

    // MARK: Review

    private var reviewSection: some View {
        VStack(spacing: Metrics.tileGap) {
            RecordingsOf(recordings: store.recordings, subject: Recording.roleplay(prompt.id), title: "Listen back")

            if store.ai.isUsable {
                if isLoadingFeedback || aiFeedback != nil {
                    // The waiting state is a card and the report is not, so the
                    // card is the thing that dissolves: it fades over the gather
                    // while the liquid takes the same space. The origin steps in
                    // by the card's own padding, because the dot field was
                    // inside it and the report is not.
                    AIAnswerReveal(isReady: aiFeedback != nil,
                                   origin: LiquidBurst.inCard(),
                                   edge: .cards) {
                        if let feedback = aiFeedback { judgeFeedback(feedback) }
                    } waiting: {
                        // The card it was asked from, with its button busy, so
                        // the feedback flows out of the button.
                        AIBusyButton(title: "Generate judge feedback")
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .appCard()
                    }
                    .aiRevealSpace()
                } else {
                    aiFeedbackCard
                }
            } else {
                InfoBanner(systemImage: "checklist",
                           title: "Self-assessment rubric",
                           message: "AI feedback isn't available on this device, so score yourself against the rubric below.")
            }

            if !questions.isEmpty { JudgeAskedCard(questions: asked, answers: answers) }

            rubricCard

            PrimaryButton(title: saved ? "Saved" : "Save this practice",
                          systemImage: saved ? "checkmark.circle.fill" : "square.and.arrow.down",
                          tint: saved ? Palette.success : Palette.textPrimary,
                          isEnabled: !saved) {
                save()
            }

            if saved {
                InfoBanner(systemImage: "chart.bar.fill",
                           title: "Counted toward your indicators",
                           message: "This practice was added to \(prompt.performanceIndicators.count) performance indicator\(prompt.performanceIndicators.count == 1 ? "" : "s") in You, Indicators.",
                           tint: Palette.success)
            }
        }
    }

    private var aiFeedbackCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            // No loading branch: `reviewSection` only reaches this card when
            // nothing is loading and there is no feedback, because the wait and
            // the answer are both inside `AIAnswerReveal` now.
            if response.isEmpty {
                Text((recorder.latest?.seconds ?? 0) >= SpeechReport.shortest && SpeechReader.shared.isAvailable
                     ? "Tap Check how you spoke above, and the AI can read what your phone heard. You can also type your presentation on the Present step."
                     : "Type your presentation on the Present step to get rubric feedback.")
                    .font(.appFootnote)
                    .foregroundStyle(Palette.textSecondary)
            } else if feedbackFailed {
                VStack(alignment: .leading, spacing: 8) {
                    Text(transcriptTooLongForAI
                         ? "AI feedback couldn't run. Your presentation and notes may be too long for the on-device model to read at once. Shorten them and try again, or use the rubric below to score yourself."
                         : "AI feedback couldn't run this time. Use the rubric below to score yourself.")
                        .font(.appFootnote)
                        .foregroundStyle(Palette.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                    AIActionButton(title: "Try again",
                                   systemImage: "arrow.counterclockwise") {
                        feedbackFailed = false
                        requestAIFeedback()
                    }
                }
            } else {
                AIActionButton(title: "Generate judge feedback",
                               hint: "Reviews your response on your device") {
                    requestAIFeedback()
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .appCard()
    }


    /// Feedback label, result cards, and the available action. The label stays
    /// outside the cards so it does not create an empty fourth panel.
    private func judgeFeedback(_ feedback: RoleplayAIFeedback) -> some View {
        VStack(alignment: .leading, spacing: Metrics.headerGap) {
            Label("Judge feedback · on device", systemImage: "sparkles")
                .font(.appCaptionBold)
                .foregroundStyle(Palette.accent)

            VStack(spacing: Metrics.tileGap) {
                CoachingReport.roleplay(wentWell: feedback.wentWell,
                                        couldImprove: feedback.couldImprove,
                                        missingConcepts: feedback.missingConcepts,
                                        strongerPhrasing: feedback.strongerPhrasing,
                                        suggestedStructure: feedback.suggestedStructure,
                                        sampleAnswer: feedback.sampleAnswer)

                if !feedback.estimatedScores.isEmpty {
                    AIActionButton(title: "Apply the AI score estimate",
                                   systemImage: "wand.and.stars",
                                   hint: "Fills the rubric below with the estimated scores") {
                        Haptics.success()
                        withAnimation(Motion.snappy) { scores = feedback.estimatedScores }
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var rubricCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline) {
                Text("Judge rubric")
                    .font(.appSectionTitle)
                    .foregroundStyle(Palette.textPrimary)
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: 8)
                TwoTone(value: String(format: "%.1f", averageScore), unit: "/5", size: 26)
            }
            .padding(.bottom, 4)

            ForEach(Array(RubricCategory.allCases.enumerated()), id: \.element) { index, category in
                let score = scores[category] ?? 3
                if index > 0 { RowLine() }
                VStack(alignment: .leading, spacing: 10) {
                    Text(category.title)
                        .font(.appCallout.weight(.medium))
                        .foregroundStyle(Palette.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                    HStack(spacing: 6) {
                        ForEach(1...5, id: \.self) { value in
                            Button {
                                Haptics.select()
                                withAnimation(Motion.quick) { scores[category] = value }
                            } label: {
                                Text("\(value)")
                                    .font(.appCallout.weight(.medium))
                                    .foregroundStyle(score >= value ? Palette.markFillInk : Palette.textPrimary)
                                    .frame(maxWidth: .infinity)
                                    .relaxedFrame(height: 44)
                                    .background(Capsule(style: .continuous)
                                        .fill(score >= value ? Palette.markFill : Palette.cardSunken))
                            }
                            .buttonStyle(PressableButtonStyle(haptic: false))
                            .accessibilityLabel("\(category.title): \(value) out of 5")
                            .accessibilityAddTraits(score == value ? [.isSelected, .isButton] : .isButton)
                        }
                    }
                }
                .padding(.vertical, 14)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .appCard()
    }

    private var averageScore: Double {
        let values = RubricCategory.allCases.compactMap { scores[$0] }
        guard !values.isEmpty else { return 0 }
        return Double(values.reduce(0, +)) / Double(values.count)
    }

    // MARK: Actions

    private func requestAIFeedback() {
        guard store.ai.isUsable, !isLoadingFeedback else { return }
        isLoadingFeedback = true
        feedbackFailed = false
        Task { @MainActor in
            let result = await store.ai.analyzeRoleplay(prompt: prompt,
                                                        response: response,
                                                        notes: prepNotesText) { partial in
                if aiFeedback == nil {
                    withAnimation(Motion.reveal) { aiFeedback = partial }
                } else {
                    aiFeedback = partial
                }
            }
            isLoadingFeedback = false
            if let result {
                withAnimation(aiFeedback == nil ? Motion.reveal : nil) { aiFeedback = result }
                Haptics.success()
            } else {
                aiFeedback = nil
                feedbackFailed = true
            }
        }
    }

    private func save() {
        // Never half a report: it is still being written while it loads.
        let feedbackText = (isLoadingFeedback ? nil : aiFeedback).map { fb in
            [fb.wentWell, fb.couldImprove, fb.missingConcepts, fb.sampleAnswer]
                .filter { !$0.isEmpty }
                .joined(separator: "\n\n")
        }
        store.saveRoleplayResponse(prompt: prompt,
                                   notes: prepNotesText,
                                   transcript: typedResponse,
                                   scores: scores,
                                   aiFeedback: feedbackText,
                                   prepSeconds: prepTimer.elapsed,
                                   presentSeconds: presentTimer.elapsed)
        Haptics.success()
        withAnimation(Motion.snappy) { saved = true }
        pastAttempts = store.roleplayResponses(promptID: prompt.id)
    }
}
