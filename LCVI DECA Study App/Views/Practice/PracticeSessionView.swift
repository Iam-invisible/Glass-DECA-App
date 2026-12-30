//
//  PracticeSessionView.swift
//  LCVI DECA Study App
//
//  The question screen used by daily practice, review, mistakes, custom
//  practice and Exam Cram.
//

import SwiftUI
import UIKit

/// The cover a session is shown in. It stays put while a retry of the missed
/// questions takes the place of the session before it, so the celebration and
/// bunny layers are claimed once and the coins of both land together.
struct PracticeSessionView: View {
    @State private var payload: SessionPayload
    /// Coins earned by the sessions already finished in this cover.
    @State private var carried = 0
    @Environment(\.glassReduceMotion) private var reduceMotion

    init(payload: SessionPayload) { _payload = State(initialValue: payload) }

    var body: some View {
        ZStack {
            Palette.canvas.ignoresSafeArea()
            PracticeSessionFlow(payload: payload, carriedCoins: carried) { missed, earned in
                carried += earned
                let retry = BuiltSession(mode: .mockRetry, cluster: payload.session.cluster,
                                         questions: missed.map { $0.canonical() }.shuffled(),
                                         composition: ["\(missed.count) missed just now"])
                withAnimation(reduceMotion ? nil : Motion.gentle) {
                    payload = SessionPayload(session: retry, title: "Second try")
                }
            }
            .id(payload.id)
            .transition(.opacity)
        }
        .celebrationLayer(isFullScreen: true)
        .bunnyLayer(isFullScreen: true)
        .interactiveDismissDisabled(true)
    }
}

private struct PracticeSessionFlow: View {
    let payload: SessionPayload
    let carriedCoins: Int
    /// Starts the missed questions again, with what this session earned.
    let onRetry: ([QuestionData], Int) -> Void

    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss
    @Environment(\.glassReduceMotion) private var reduceMotion

    @StateObject private var runner: PracticeRunner
    @State private var showingExitConfirm = false
    @State private var bookmarkedIDs: Set<UUID> = []
    /// One calculator for the session, so the last answer, memory and
    /// history carry from question to question.
    @StateObject private var calculator = CalculatorModel()
    @State private var showingCalculator = false
    /// Deals the next question's card off the pile.
    @StateObject private var dealer = CardDealer()
    /// Every option's reason, the indicator and the report link, under one
    /// button once an answer is marked.
    @State private var showingDetail = false
    /// The height the question flow has, to size the calculator for it.
    @State private var flowHeight: CGFloat = 0
    /// The concept page a tapped word in the stem opened.
    @State private var openConcept: Concept?
    /// Where VoiceOver goes once an answer is marked. See `focusResult`.
    @AccessibilityFocusState private var resultFocused: Bool

    init(payload: SessionPayload, carriedCoins: Int, onRetry: @escaping ([QuestionData], Int) -> Void) {
        self.payload = payload
        self.carriedCoins = carriedCoins
        self.onRetry = onRetry
        _runner = StateObject(wrappedValue: PracticeRunner(session: payload.session,
                                                           timeLimit: payload.timeLimitSeconds))
    }

    var body: some View {
        ZStack {
            Palette.canvas.ignoresSafeArea()

            if runner.finished {
                SessionSummaryView(runner: runner, title: payload.title, carriedCoins: carriedCoins,
                                   onRetry: { onRetry(runner.missedQuestions, runner.coinsEarned) }) { dismiss() }
                    .transition(reduceMotion ? .opacity
                                : .asymmetric(insertion: .move(edge: .bottom).combined(with: .opacity),
                                              removal: .opacity))
            } else {
                questionFlow
            }
        }
        .statusInk(overBlue: true)
        .onAppear {
            bookmarkedIDs = Set(payload.session.questions.filter(\.isBookmarked).map(\.id))
            runner.start(store: store)
        }
        .onDisappear {
            if store.settings.crossOutHintsLeft > 0 { store.settings.crossOutHintsLeft -= 1 }
        }
        .sheet(item: $openConcept) { concept in
            ConceptSheet(concept: concept) {
                // Close the page first, then open the calculator under the
                // question, so the two never stack.
                openConcept = nil
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                    if !showingCalculator { toggleCalculator() }
                }
            }
            .environmentObject(store)
        }
        .confirmationDialog("End this session?",
                            isPresented: $showingExitConfirm,
                            titleVisibility: .visible) {
            Button("End session", role: .destructive) {
                runner.abandon(store: store)
                dismiss()
            }
            Button("Keep practising", role: .cancel) { }
        } message: {
            Text("Your answers so far are already saved.")
        }
    }

    // MARK: - Question flow

    private var questionFlow: some View {
        VStack(spacing: 0) {
            header

            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: 8) {
                        if let question = runner.current {
                            questionText(question)
                                .dealt(by: dealer)
                                .id("question")
                            choices(for: question)
                            if runner.index == 0, !runner.revealed { CrossOutHint() }

                            if runner.revealed {
                                moreArea(for: question)
                                    .dealtRow(4, by: dealer)
                                    .id("feedback")
                                    // It has already faded with the answers.
                                    .transition(.asymmetric(insertion: .opacity, removal: .identity))
                            }
                        }
                        Color.clear.frame(height: 14)
                    }
                    .padding(.horizontal, 12)
                    .questionBlue()
                }
                .onChange(of: runner.revealed) { revealed in
                    guard revealed else { return }
                    focusResult()
                }
                // The written coaching and the full explanation open in the
                // page, under the answers, so bring them into view.
                .onChange(of: showingDetail) { showing in
                    guard showing else { return }
                    withAnimation(reduceMotion ? nil : Motion.gentle) {
                        proxy.scrollTo("feedback", anchor: .top)
                    }
                }
                .onChange(of: runner.index) { _ in
                    showingDetail = false
                    // The last question may have been read a long way down.
                    proxy.scrollTo("question", anchor: .top)
                }
            }

            if showingCalculator {
                CalculatorPanel(model: calculator,
                                keyHeight: CalculatorLayout.keyHeight(for: flowHeight)) {
                    toggleCalculator()
                }
                .padding(.horizontal, 10)
                .padding(.bottom, 8)
                .transition(reduceMotion ? .opacity
                            : .move(edge: .bottom).combined(with: .opacity))
            }

            // The calculator takes the footer's place while it is open: with
            // both, a current Pro kept about 230pt for the question and a
            // chart did not fit. Closing it brings the footer straight back.
            if !showingCalculator {
                if runner.revealed, let question = runner.current {
                    resultPanel(for: question)
                        .transition(reduceMotion ? .opacity
                                    : .move(edge: .bottom).combined(with: .opacity))
                } else {
                    footer
                }
            }
        }
        .background(
            GeometryReader { geo in
                Color.clear
                    .onAppear { flowHeight = geo.size.height }
                    .onChange(of: geo.size.height) { flowHeight = $0 }
            }
        )
    }

    private func toggleCalculator() {
        withAnimation(reduceMotion ? nil : Motion.snappy) {
            showingCalculator.toggle()
        }
    }

    // MARK: - Header

    /// Close, how far along, and the calculator.
    private var header: some View {
        HStack(spacing: 16) {
            RoundButton(symbol: "xmark", label: "Close session",
                        ink: .white, fill: .white.opacity(0.16)) {
                if runner.log.isEmpty {
                    dismiss()
                } else {
                    showingExitConfirm = true
                }
            }

            SegmentBar(total: runner.questions.count,
                       done: runner.index + (runner.revealed ? 1 : 0),
                       current: runner.revealed ? nil : runner.index)
                .animation(reduceMotion ? nil : Motion.snappy, value: progressFraction)
                .accessibilityElement()
                .accessibilityLabel("Question \(min(runner.index + 1, runner.questions.count)) of \(runner.questions.count)")

            if runner.timeLimit != nil {
                TimerPill(text: runner.timeDisplay, isWarning: runner.isTimeCritical)
            }

            // On every question, not only the ones tagged `calculation`:
            // offering it selectively would tell the student which need maths.
            RoundButton(symbol: "x.squareroot",
                        label: showingCalculator ? "Hide calculator" : "Calculator",
                        ink: showingCalculator ? Palette.heroInk : .white,
                        fill: showingCalculator ? .white : .white.opacity(0.16)) {
                toggleCalculator()
            }
        }
        .padding(.horizontal, 18)
        .padding(.top, 6)
        .padding(.bottom, 10)
        .questionBar()
        .zIndex(1)
        .accessibilityElement(children: .contain)
    }

    private var progressFraction: Double {
        guard !runner.questions.isEmpty else { return 0 }
        let answered = Double(runner.index) + (runner.revealed ? 1 : 0)
        return min(1, answered / Double(runner.questions.count))
    }

    // MARK: - Question content

    private func toggleBookmark(_ question: QuestionData) {
        Haptics.select()
        let shouldBookmark = !bookmarkedIDs.contains(question.id)
        if store.bank.setBookmarked(shouldBookmark, questionID: question.id) {
            withAnimation(Motion.quick) {
                if shouldBookmark {
                    bookmarkedIDs.insert(question.id)
                } else {
                    bookmarkedIDs.remove(question.id)
                }
            }
            store.refresh()
        }
    }

    /// The stem, and under it the chart it reads from, if any.
    private func questionText(_ question: QuestionData) -> some View {
        VStack(spacing: 8) {
            StemCard {
                VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    if let topic = question.tags.first {
                        BlueChip(text: topic.prefix(1).uppercased() + topic.dropFirst(),
                                 ink: Palette.textPrimary, fill: Palette.cardSunken)
                    }
                    Spacer(minLength: 0)
                    Text("\(runner.index + 1) of \(runner.questions.count)")
                        .font(.appFootnote)
                        .monospacedDigit()
                        .foregroundStyle(Palette.textSecondary)
                }
                // Key words open a concept page. A word the question is testing
                // links only once it is answered (`ConceptLink.tested`).
                LinkedQuestionText(text: question.text,
                                   links: ConceptLibrary.links(for: question.id),
                                   revealed: runner.revealed) { concept in
                    openConcept = concept
                }
                }
            }
            if let figure = QuestionFigure.forQuestion(question.id) {
                QuestionFigureView(figure: figure)
                    .frame(maxWidth: .infinity)
                    .appCard()
            }
        }
    }

    private func choices(for question: QuestionData) -> some View {
        VStack(spacing: runner.revealed ? 5 : 8) {
            ForEach(Array(question.choices.enumerated()), id: \.offset) { index, text in
                AnswerChoiceButton(letter: AnswerLetter(rawValue: index)?.label ?? "?",
                                   text: text,
                                   state: state(for: index, question: question),
                                   isLocked: runner.revealed,
                                   isCrossedOut: runner.crossedOut.contains(index),
                                   onCrossOut: { crossOut(index) }) {
                    runner.select(index)
                }
                .dealtRow(index, by: dealer)
            }
        }
    }

    private func crossOut(_ index: Int) {
        runner.toggleCrossOut(index)
        withAnimation(Motion.quick) { store.settings.crossOutHintsLeft = 0 }
    }

    /// The next question, dealt in, or the summary.
    private func goOn() {
        guard !dealer.isSwapping else { return }
        guard !runner.isLastQuestion else { return runner.advance(store: store) }
        let animated = !reduceMotion && !UIAccessibility.isVoiceOverRunning
        dealer.turn(forward: true, animated: animated) { runner.advance(store: store) }
    }

    private func state(for index: Int, question: QuestionData) -> AnswerChoiceState {
        guard runner.revealed else {
            return runner.selected == index ? .selected : .neutral
        }
        if index == question.correctIndex { return .correct }
        if index == runner.selected { return .wrong }
        return .dimmed
    }

    // MARK: - Feedback

    /// Right or wrong, why, and the way on. At the largest text sizes the
    /// reason goes in the page above, where it can be scrolled.
    private func resultPanel(for question: QuestionData) -> some View {
        // Read here, so the panel keeps its own answer while it leaves.
        let right = runner.selected == question.correctIndex
        let why = shownReason(for: question)
        return AXGate { isAX in
            FootPanel {
                VStack(alignment: .leading, spacing: 14) {
                    AdaptiveStack(horizontalSpacing: 10, verticalSpacing: 6) {
                        Text(right ? "Correct" : "Not quite")
                            .font(.appTitle)
                            .tracking(-0.5)
                            .foregroundStyle(right ? Palette.successInk : Palette.dangerInk)
                        if !isAX { Spacer(minLength: 0) }
                        if !right {
                            BlueChip(text: "Saved to mistakes", ink: Palette.textPrimary, fill: Palette.cardSunken)
                        } else if runner.isGuess {
                            BlueChip(text: "Back tomorrow", ink: Palette.textPrimary, fill: Palette.cardSunken)
                        } else if runner.rightInARow >= 3 {
                            BlueChip(text: "\(runner.rightInARow) in a row", ink: Palette.successInk, fill: Palette.successSoft)
                                .popIn(delay: 0.22)
                        }
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(spokenResult(for: question))
                    .accessibilityFocused($resultFocused)

                    if !isAX {
                        reasonText(why).accessibilityHidden(true)
                    }

                    HStack(spacing: 6) {
                        if store.ai.isUsable, !runner.isLoadingAI, runner.aiExplanation == nil, !runner.aiFailed {
                            quietButton("Explain", symbol: store.ai.explainsFromBank ? "lightbulb" : "sparkles",
                                        label: store.ai.explainsFromBank ? "Explain" : "Explain with AI") {
                                runner.requestAIExplanation(store: store, question: question,
                                                            selectedIndex: runner.selected ?? -1)
                            }
                        }
                        quietButton(showingDetail ? "Show less" : "Every answer", symbol: "text.alignleft") {
                            withAnimation(reduceMotion ? nil : Motion.gentle) { showingDetail.toggle() }
                        }
                        Spacer(minLength: 0)
                        RoundButton(symbol: bookmarkedIDs.contains(question.id) ? "bookmark.fill" : "bookmark",
                                    label: bookmarkedIDs.contains(question.id) ? "Remove bookmark" : "Bookmark",
                                    fill: Palette.cardSunken) {
                            toggleBookmark(question)
                        }
                    }

                    PrimaryButton(title: runner.isLastQuestion ? "Finish" : "Next") {
                        goOn()
                    }
                }
            }
        }
    }

    private func reasonText(_ why: String) -> some View {
        Text(why)
            .font(.appCallout)
            .foregroundStyle(Palette.textPrimary)
            .lineSpacing(3)
            .fixedSize(horizontal: false, vertical: true)
    }

    private func quietButton(_ title: String, symbol: String, label: String? = nil,
                             action: @escaping () -> Void) -> some View {
        Button {
            Haptics.tap()
            action()
        } label: {
            HStack(spacing: 6) {
                Image(systemName: symbol).font(.system(size: 14, weight: .medium))
                Text(title).font(.appFootnote.weight(.medium)).axLineLimit(1).axScale(0.8)
            }
            .foregroundStyle(Palette.textPrimary)
            .padding(.horizontal, 14)
            .frame(minHeight: 46)
            .background(Capsule(style: .continuous).fill(Palette.cardSunken))
        }
        .buttonStyle(PressableButtonStyle(haptic: false))
        .accessibilityLabel(label ?? title)
    }

    /// What a marked question adds to the page: the coach's answer, and every
    /// choice explained once it is asked for.
    private func moreArea(for question: QuestionData) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            AXGate { isAX in
                if isAX { reasonText(shownReason(for: question)).padding(.horizontal, 8) }
            }
            aiSection(for: question)
            if showingDetail {
                explanationCard(for: question)
                    .transition(.opacity)
            }
        }
        .padding(.top, 8)
    }

    /// The panel's title already says "Correct".
    private func shownReason(for question: QuestionData) -> String {
        let why = reason(for: question)
        return why.hasPrefix("Correct. ") ? String(why.dropFirst(9)) : why
    }

    /// The picked answer's own rationale names the specific mistake, so it
    /// comes before the question's general explanation.
    private func reason(for question: QuestionData) -> String {
        if let selected = runner.selected, let why = question.rationale(for: selected) { return why }
        if !question.explanation.isEmpty { return question.explanation }
        return "This question has no written explanation yet. You can add one from the Question bank in Settings."
    }

    private func spokenResult(for question: QuestionData) -> String {
        if runner.selected == question.correctIndex {
            let why = reason(for: question)
            let run = !runner.isGuess && runner.rightInARow >= 3 ? " \(runner.rightInARow) in a row." : ""
            return (why.hasPrefix("Correct") ? why : "Correct. \(why)") + run
        }
        let letter = AnswerLetter(rawValue: question.correctIndex)?.label ?? ""
        return "Not quite. Answer \(letter) is correct. \(reason(for: question)) Saved to your Mistake Notebook."
    }

    /// VoiceOver was on Submit, and the result appears further up the screen
    /// where nothing would read it; the ring switch can silence the sound
    /// too. Moving focus to the banner reads "Correct", or the right answer
    /// and where the miss was saved. The delay lets the banner mount first.
    private func focusResult() {
        guard UIAccessibility.isVoiceOverRunning else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
            resultFocused = true
        }
    }

    private func explanationCard(for question: QuestionData) -> some View {
        PageSection(title: "Every answer") {
            ChoiceRationaleList(question: question, selectedIndex: runner.selected)

            if !question.explanation.isEmpty {
                RowLine()
                Text(question.explanation)
                    .font(.appCallout)
                    .lineSpacing(3)
                    .foregroundStyle(Palette.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.vertical, 14)
            }

            if !question.performanceIndicators.isEmpty {
                RowLine()
                VStack(alignment: .leading, spacing: 5) {
                    Text(question.performanceIndicators.count == 1 ? "Performance indicator" : "Performance indicators")
                        .font(.appFootnote.weight(.medium))
                        .foregroundStyle(Palette.textSecondary)
                    ForEach(question.performanceIndicators, id: \.self) { code in
                        Text("\(code): \(SeedIndicators.text(forCode: code) ?? "Indicator")")
                            .font(.appFootnote)
                            .foregroundStyle(Palette.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .padding(.vertical, 14)
            }

            RowLine()
            ContentReportButton(report: .question(question))
                .padding(.vertical, 6)
        }
    }

    @ViewBuilder
    private func aiSection(for question: QuestionData) -> some View {
        if store.ai.isUsable {
            if runner.isLoadingAI || runner.aiExplanation != nil {
                // The button stays, busy, through the wait, and the answer flows
                // out of it. See `AIAnswerReveal`.
                AIAnswerReveal(isReady: runner.aiExplanation != nil) {
                    VStack(alignment: .leading, spacing: 12) {
                        Label(store.ai.explainsFromBank ? "Explanation" : "AI coaching · on device",
                              systemImage: store.ai.explainsFromBank ? "lightbulb" : "sparkles")
                            .font(.appCaptionBold)
                            .foregroundStyle(Palette.accent)
                        AIProse(runner.aiExplanation ?? "", isTitled: true)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .appCard()
                } waiting: {
                    AIBusyButton(title: store.ai.explainsFromBank ? "Explain" : "Explain with AI")
                }
                .aiRevealSpace()
            } else if runner.aiFailed, !store.ai.explainsFromBank {
                Text("AI coaching couldn't run for this question. The written explanation above still applies.")
                    .font(.appFootnote)
                    .foregroundStyle(Palette.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 8)
            }
        }
    }

    // MARK: - Footer

    private var footer: some View {
        FootBar {
            HStack(spacing: 8) {
                // A second try is asked again tomorrow anyway.
                if !runner.mode.isRetry { guessButton }
                PrimaryButton(title: "Check", isEnabled: runner.selected != nil) {
                    runner.submit(store: store)
                }
            }
        }
    }

    /// Optional, and one tap: a guess that lands is asked again tomorrow
    /// instead of counting as known.
    private var guessButton: some View {
        Button { runner.toggleGuess() } label: {
            HStack(spacing: 7) {
                Image(systemName: "questionmark")
                    .font(.system(size: 15, weight: .semibold))
                    .bump(on: runner.isGuess, peak: 1.4) { _, on in on }
                AXGate { isAX in
                    if !isAX { Text("I guessed").font(.appCallout.weight(.medium)).lineLimit(1).fixedSize() }
                }
            }
            .foregroundStyle(runner.isGuess ? Palette.practiseInk : Palette.textPrimary)
            .padding(.horizontal, 18)
            .frame(minHeight: 58)
            .background(Capsule(style: .continuous).fill(runner.isGuess ? Palette.practiseSoft : Palette.card))
        }
        .buttonStyle(PressableButtonStyle(haptic: false))
        .accessibilityLabel("I guessed")
        .accessibilityHint("If you're right, this question comes back tomorrow")
        .accessibilityAddTraits(runner.isGuess ? .isSelected : [])
    }
}

// MARK: - Summary

struct SessionSummaryView: View {
    @ObservedObject var runner: PracticeRunner
    var title: String?
    /// Coins from the session this one retried, which land with its own.
    var carriedCoins = 0
    let onRetry: () -> Void
    var onDone: () -> Void

    @EnvironmentObject private var store: AppStore
    @Environment(\.glassReduceMotion) private var reduceMotion
    /// How many answers have been counted out, in the order they were given.
    @State private var counted = 0

    /// The right answers among those counted so far, so the figure climbs as
    /// each block lights.
    private var countedRight: Int { runner.log.prefix(counted).filter(\.isCorrect).count }

    var body: some View {
        ScrollView {
            VStack(spacing: Metrics.tileGap) {
                hero

                if !topicRows.isEmpty {
                    PageSection(title: "By topic") {
                        ForEach(Array(topicRows.enumerated()), id: \.element.name) { index, topic in
                            if index > 0 { RowLine() }
                            HStack(spacing: 10) {
                                Text(topic.name.prefix(1).uppercased() + topic.name.dropFirst())
                                    .font(.appBodyMedium)
                                    .foregroundStyle(Palette.textPrimary)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                if topic.missed {
                                    BlueChip(text: "Practise", ink: Palette.practiseInk, fill: Palette.practiseSoft)
                                } else {
                                    BlueChip(text: "Right", ink: Palette.successInk, fill: Palette.successSoft)
                                }
                            }
                            .padding(.vertical, 10)
                            .frame(minHeight: 56)
                            .accessibilityElement(children: .combine)
                        }
                    }
                    .padding(.horizontal, Metrics.tileGap)
                    .appearIn(2)
                }

                if runner.luckyGuesses > 0 {
                    let count = runner.luckyGuesses
                    PageNote("You said \(count == 1 ? "one of your right answers was a guess, so it comes" : "\(count) of your right answers were guesses, so they come") back tomorrow.")
                        .padding(.horizontal, Metrics.tileGap)
                }

                if runner.mode.isRetry, runner.correctCount > 0 {
                    PageNote("The ones you got right come back tomorrow, to check that they stuck.")
                        .padding(.horizontal, Metrics.tileGap)
                }

                if let action = nextStepAction {
                    PageSection {
                        PlainRowButton(row: PlainRow(title: action.title, value: "",
                                                     detail: nextStepMessage, symbol: action.symbol) {
                            finish(collect: false)
                            action.perform(store)
                        })
                    }
                    .padding(.horizontal, Metrics.tileGap)
                    .appearIn(3)
                }
            }
            .padding(.bottom, 16)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            FootBar {
                if let retryTitle {
                    AdaptiveStack(horizontalSpacing: 8, verticalSpacing: 8) {
                        AXGate { isAX in
                            SecondaryButton(title: "Done") { finish() }
                                .frame(width: isAX ? nil : 96)
                        }
                        PrimaryButton(title: retryTitle, minHeight: 54, action: onRetry)
                    }
                } else {
                    PrimaryButton(title: "Done") { finish() }
                }
            }
        }
        .onAppear(perform: begin)
        .task { await countUp() }
    }

    private var retryTitle: String? {
        switch runner.missedQuestions.count {
        case 0:         return nil
        case 1:         return "Try the one you missed"
        case let count: return "Try the \(count) you missed"
        }
    }

    // MARK: The score

    private var hero: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 8) {
                    HeroLabel(title ?? "Set finished")
                    TwoTone.hero("\(countedRight)", "/\(runner.log.count)")
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel("\(runner.correctCount) of \(runner.log.count) correct")
                }
                Spacer(minLength: 12)
                RoundButton(symbol: "xmark", label: "Close", ink: .white, fill: .white.opacity(0.16)) { finish() }
            }
            .padding(.top, 8)
            .accessibilityElement(children: .contain)

            outcomes.padding(.top, 16)

            FlowRow(spacing: 6) {
                if runner.coinsEarned > 0 {
                    BlueChip(text: "+\(runner.coinsEarned) \(coinWord)", isCoins: true)
                        .accessibilityLabel("Earned \(runner.coinsEarned) \(coinWord). \(earnedDetail).")
                }
                if store.dashboard.streak.current > 0 {
                    BlueChip(text: "\(store.dashboard.streak.current)-day streak", symbol: "flame.fill")
                }
                BlueChip(text: formatted(runner.elapsed), symbol: "clock")
            }
            .padding(.top, 18)

            if let missed = runner.log.first(where: { !$0.isCorrect }) {
                missedCard(missed)
                    .padding(.horizontal, -10)
                    .padding(.top, 24)
            }
        }
        .padding(.horizontal, 24)
        .blueHero(bottom: 18)
        .appearIn(0)
    }

    /// One block an answer, in the order they were given: filled when it was
    /// right, an outline when it was not.
    private var outcomes: some View {
        HStack(spacing: runner.log.count > 14 ? 2 : 4) {
            ForEach(Array(runner.log.enumerated()), id: \.offset) { index, entry in
                Capsule()
                    .fill(entry.isCorrect ? .white : .white.opacity(0.1))
                    .overlay {
                        if !entry.isCorrect { Capsule().strokeBorder(.white.opacity(0.7), lineWidth: 1.5) }
                    }
                    .frame(height: 10)
                    .scaleEffect(x: index < counted ? 1 : 0.6, y: index < counted ? 1 : 0.2)
                    .opacity(index < counted ? 1 : 0.2)
                    .animation(reduceMotion ? nil : Motion.pop, value: counted)
            }
        }
        // The figure above says it.
        .accessibilityHidden(true)
    }

    private func missedCard(_ entry: PracticeRunner.AnswerLog) -> some View {
        let q = entry.question
        let more = runner.missedQuestions.count - 1
        return Deck(behind: [], edges: min(3, more), action: {
            finish(collect: false)
            store.openMistakeNotebook()
        }) {
            VStack(alignment: .leading, spacing: 12) {
                AdaptiveStack(horizontalSpacing: 8, verticalSpacing: 6) {
                    BlueChip(text: "Missed", ink: Palette.dangerInk, fill: Palette.dangerSoft)
                    if more > 0 {
                        Text("and \(more) more")
                            .font(.appFootnote).foregroundStyle(Palette.textSecondary)
                    }
                }
                Text(q.text)
                    .font(.appHeadline)
                    .foregroundStyle(Palette.textPrimary)
                    .lineSpacing(2)
                    .axLineLimit(3)
                    .multilineTextAlignment(.leading)
                if q.choices.indices.contains(q.correctIndex) {
                    Text("Answer: \(q.choices[q.correctIndex])")
                        .font(.appCallout)
                        .foregroundStyle(Palette.successInk)
                        .axLineLimit(2)
                        .multilineTextAlignment(.leading)
                }
            }
        }
        .accessibilityHint("Opens your Mistake Notebook")
    }

    private var topicRows: [(name: String, missed: Bool)] {
        let missed = runner.weakTags.prefix(3).map { (name: $0, missed: true) }
        let right = runner.improvedTags.prefix(max(0, 5 - missed.count)).map { (name: $0, missed: false) }
        return missed + right
    }

    private func begin() {
        // The coins are held back from the wallet's *display* the moment this
        // screen appears, so the balance behind the cover cannot quietly land
        // on its new figure while the student is reading a summary. They are
        // released by `CoinCollectHost` once this cover is gone.
        if runner.coinsEarned + carriedCoins > 0 {
            store.coinsAwaitingCollection = runner.coinsEarned + carriedCoins
        }

        // The whole screen has been replaced under VoiceOver's focus. Saying
        // so starts it at the top, so the score and the coins are read in
        // order rather than never.
        if UIAccessibility.isVoiceOverRunning {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
                UIAccessibility.post(notification: .screenChanged, argument: nil)
            }
        }

    }

    /// Lights the blocks one at a time, with a light tap for each right one.
    private func countUp() async {
        let total = runner.log.count
        guard !reduceMotion, counted < total else {
            counted = total
            return
        }
        // Once the page has arrived. A long set takes no longer than a short one.
        let step = min(0.11, 1.1 / Double(total))
        try? await Task.sleep(nanoseconds: 380_000_000)
        while counted < total, !Task.isCancelled {
            if runner.log[counted].isCorrect, total <= 20 { Haptics.impact(.light, intensity: 0.4) }
            counted += 1
            try? await Task.sleep(nanoseconds: UInt64(step * 1_000_000_000))
        }
        counted = total
    }

    /// Starts coin collection on dismissal. Skip it when immediately routing
    /// somewhere that covers the wallet.
    private func finish(collect: Bool = true) {
        if !collect { store.coinsAwaitingCollection = 0 }
        onDone()
    }

    /// "Coins", as the Shop and the wallet say; one wrong answer pays one.
    private var coinWord: String { runner.coinsEarned == 1 ? "coin" : "coins" }

    private var earnedDetail: String {
        runner.coinsFromBonuses > 0
            ? "\(runner.coinsFromAnswers) from answers, \(runner.coinsFromBonuses) from bonuses"
            : "\(CoinRate.correctAnswer) for each correct answer, \(CoinRate.answer) for each wrong one"
    }

    private struct NextStepAction {
        let title: String
        let symbol: String
        let perform: (AppStore) -> Void
    }

    /// The one-tap version of `nextStepMessage`, when the advice has a
    /// destination in the app. Routing happens through the store's navigation
    /// intents, so this works no matter which tab presented the session.
    private var nextStepAction: NextStepAction? {
        if runner.log.isEmpty { return nil }
        if runner.accuracy >= 0.9, !runner.mode.isRetry {
            return NextStepAction(title: "Set up a cluster exam", symbol: "doc.text") {
                $0.openMockExams()
            }
        }
        if !runner.missedQuestions.isEmpty {
            return NextStepAction(title: "Open Mistake notebook", symbol: "book.closed") {
                $0.openMistakeNotebook()
            }
        }
        return nil
    }

    private var nextStepMessage: String {
        if runner.log.isEmpty { return "Start a daily practice session and answer at least one question." }
        if runner.accuracy >= 0.9 {
            return "Try a timed cluster exam next. It will test the same material with a time limit."
        }
        if !runner.weakTags.isEmpty {
            return "Run a topic session on \(runner.weakTags.prefix(2).joined(separator: " and ")), then review your Mistake Notebook."
        }
        return "Review your Mistake notebook, then complete tomorrow's daily practice."
    }

    private func formatted(_ interval: TimeInterval) -> String {
        let seconds = max(0, Int(interval.rounded()))
        if seconds < 60 { return "\(seconds)s" }
        return "\(seconds / 60)m \(seconds % 60)s"
    }
}

/// Simple wrapping tag list (no iOS 16+ Layout requirement).
struct FlowTags: View {
    let items: [String]
    var tint: Color = Palette.accent

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            ForEach(rows(), id: \.self) { row in
                HStack(spacing: 6) {
                    ForEach(row, id: \.self) { item in
                        TagPill(text: item, color: tint, soft: tint.opacity(0.13))
                    }
                    Spacer(minLength: 0)
                }
            }
        }
    }

    /// Groups tags two-per-row, which reads well at every Dynamic Type size.
    private func rows() -> [[String]] {
        stride(from: 0, to: items.count, by: 2).map {
            Array(items[$0..<min($0 + 2, items.count)])
        }
    }
}
