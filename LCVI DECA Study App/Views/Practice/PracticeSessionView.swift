//
//  PracticeSessionView.swift
//  LCVI DECA Study App
//
//  The question screen used by daily practice, review, mistakes, custom
//  practice and Exam Cram.
//

import SwiftUI
import UIKit

struct PracticeSessionView: View {
    let payload: SessionPayload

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
    /// Every option's reason, the indicator and the report link, under one
    /// button once an answer is marked.
    @State private var showingDetail = false
    /// The height the question flow has, to size the calculator for it.
    @State private var flowHeight: CGFloat = 0
    /// The concept page a tapped word in the stem opened.
    @State private var openConcept: Concept?
    /// Where VoiceOver goes once an answer is marked. See `focusResult`.
    @AccessibilityFocusState private var resultFocused: Bool

    init(payload: SessionPayload) {
        self.payload = payload
        _runner = StateObject(wrappedValue: PracticeRunner(session: payload.session,
                                                           timeLimit: payload.timeLimitSeconds))
    }

    var body: some View {
        ZStack {
            // Flat, and deliberately without `AmbientTexture`'s drifting pools:
            // this is the screen with four answer choices on it and nothing
            // behind it should move. The grain is static, so it still gets that.
            Palette.canvas.ignoresSafeArea()

            if runner.finished {
                SessionSummaryView(runner: runner, title: payload.title) { dismiss() }
                    .transition(reduceMotion ? .opacity
                                : .asymmetric(insertion: .move(edge: .bottom).combined(with: .opacity),
                                              removal: .opacity))
            } else {
                questionFlow
            }
        }
        .overlay(GrainOverlay())
        .onAppear {
            bookmarkedIDs = Set(payload.session.questions.filter(\.isBookmarked).map(\.id))
            runner.start(store: store)
        }
        .celebrationLayer(isFullScreen: true)
        .bunnyLayer(isFullScreen: true)
        .interactiveDismissDisabled(true)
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
                    VStack(alignment: .leading, spacing: 4) {
                        if let question = runner.current {
                            questionText(question)
                            choices(for: question)

                            if runner.revealed {
                                feedbackArea(for: question)
                                    .id("feedback")
                            }
                        }
                        Color.clear.frame(height: 26)
                    }
                    .padding(.horizontal, 12)
                    .padding(.top, 6)
                    .padding(.bottom, 12)
                }
                .onChange(of: runner.revealed) { revealed in
                    guard revealed else { return }
                    focusResult()
                    guard !reduceMotion else { return }
                    // No anchor: only as far as it takes to show the reason,
                    // so the question stays on screen above it.
                    withAnimation(Motion.gentle) { proxy.scrollTo("feedback") }
                }
                .onChange(of: runner.index) { _ in showingDetail = false }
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
                footer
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
            RoundButton(symbol: "xmark", label: "Close session") {
                if runner.log.isEmpty {
                    dismiss()
                } else {
                    showingExitConfirm = true
                }
            }

            TickRow(progress: progressFraction)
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
                        ink: showingCalculator ? Palette.canvas : Palette.textPrimary,
                        fill: showingCalculator ? Palette.textPrimary : Palette.cardRaised) {
                toggleCalculator()
            }
        }
        .padding(.horizontal, 12)
        .padding(.top, 8)
        .padding(.bottom, 10)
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

    /// The stem on cobalt, and under it the chart it reads from, if any. The
    /// chart has its own card because its colours are measured on one.
    private func questionText(_ question: QuestionData) -> some View {
        VStack(spacing: 4) {
            StemCard {
                // Key words open a concept page. A word the question is testing
                // links only once it is answered (`ConceptLink.tested`).
                LinkedQuestionText(text: question.text,
                                   links: ConceptLibrary.links(for: question.id),
                                   revealed: runner.revealed) { concept in
                    openConcept = concept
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
        VStack(spacing: 4) {
            ForEach(Array(question.choices.enumerated()), id: \.offset) { index, text in
                AnswerChoiceButton(letter: AnswerLetter(rawValue: index)?.label ?? "?",
                                   text: text,
                                   state: state(for: index, question: question),
                                   isLocked: runner.revealed) {
                    runner.select(index)
                }
            }
        }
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

    /// The reason for the answer the student picked, and two quiet buttons.
    /// Everything else a marked question has to say is behind the first one.
    private func feedbackArea(for question: QuestionData) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(reason(for: question))
                .font(.appBody)
                .foregroundStyle(Palette.textPrimary)
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 8)
                .accessibilityLabel(spokenResult(for: question))
                .accessibilityFocused($resultFocused)

            aiSection(for: question)

            AdaptiveStack(horizontalSpacing: 8, verticalSpacing: 8) {
                SecondaryButton(title: showingDetail ? "Show less" : "Every answer") {
                    withAnimation(reduceMotion ? nil : Motion.gentle) { showingDetail.toggle() }
                }
                SecondaryButton(title: bookmarkedIDs.contains(question.id) ? "Bookmarked" : "Bookmark",
                                systemImage: bookmarkedIDs.contains(question.id) ? "bookmark.fill" : "bookmark") {
                    toggleBookmark(question)
                }
            }

            if showingDetail {
                explanationCard(for: question)
                    .transition(.opacity)
            }
        }
        .padding(.top, 18)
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
            return why.hasPrefix("Correct") ? why : "Correct. \(why)"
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
        VStack(alignment: .leading, spacing: 12) {
            if !question.explanation.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    Label("Explanation", systemImage: "text.alignleft")
                        .font(.appCaptionBold)
                        .foregroundStyle(Palette.textSecondary)
                    Text(question.explanation)
                        .font(.appCallout)
                        .foregroundStyle(Palette.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            if question.hasChoiceRationales {
                Divider().overlay(Palette.stroke)
                ChoiceRationaleList(question: question, selectedIndex: runner.selected)
            }

            if !question.performanceIndicators.isEmpty {
                Divider().overlay(Palette.stroke)
                VStack(alignment: .leading, spacing: 5) {
                    // The glyph keeps `emphasis`; as 12pt text on a card it
                    // read 3.63:1 in dark mode (§8.62).
                    Label {
                        Text("Performance indicator").foregroundStyle(Palette.textSecondary)
                    } icon: {
                        Image(systemName: "target").foregroundStyle(Palette.emphasis)
                    }
                    .font(.appCaptionBold)
                    ForEach(question.performanceIndicators, id: \.self) { code in
                        Text("\(code): \(SeedIndicators.text(forCode: code) ?? "Indicator")")
                            .font(.appFootnote)
                            .foregroundStyle(Palette.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }

            Divider().overlay(Palette.stroke)
            ContentReportButton(report: .question(question))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .appCard()
    }

    @ViewBuilder
    private func aiSection(for question: QuestionData) -> some View {
        if store.ai.isUsable {
            if runner.isLoadingAI || runner.aiExplanation != nil {
                // The button stays, busy, through the wait, and the answer flows
                // out of it. See `AIAnswerReveal`.
                AIAnswerReveal(isReady: runner.aiExplanation != nil) {
                    VStack(alignment: .leading, spacing: 6) {
                        Label("AI coaching · on device", systemImage: "sparkles")
                            .font(.appCaptionBold)
                            .foregroundStyle(Palette.accent)
                        AIProse(runner.aiExplanation ?? "")
                    }
                } waiting: {
                    AIBusyButton(title: "Explain with AI")
                }
                .aiRevealSpace()
            } else if runner.aiFailed {
                Text("AI coaching couldn't run for this question. The written explanation above still applies.")
                    .font(.appFootnote)
                    .foregroundStyle(Palette.textTertiary)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                AIActionButton(title: "Explain with AI",
                               hint: "Explains this answer on your device") {
                    runner.requestAIExplanation(store: store,
                                                question: question,
                                                selectedIndex: runner.selected ?? -1)
                }
            }
        }
    }

    // MARK: - Footer

    /// Floats, with the same clearance as the app's tab bar. The divider and
    /// the card strip it sat on are gone for the same reason the header's are.
    ///
    /// One button whose title changes, not two swapped in an if/else: the
    /// swap destroyed the button VoiceOver was on the moment Submit was
    /// pressed, and focus fell wherever it fell.
    private var footer: some View {
        PrimaryButton(title: footerTitle,
                      isEnabled: runner.revealed || runner.selected != nil,
                      minHeight: 58) {
            footerAction()
        }
        .padding(.horizontal, 12)
        .padding(.bottom, 19)
    }

    private func footerAction() {
        if runner.revealed {
            runner.advance(store: store)
        } else {
            runner.submit(store: store)
        }
    }

    private var footerTitle: String {
        guard runner.revealed else { return "Submit" }
        return runner.isLastQuestion ? "Finish" : "Next"
    }
}

// MARK: - Summary

struct SessionSummaryView: View {
    /// Where the question screen's own content begins, measured down from the
    /// top of the safe area: an 8pt gap, the 42pt control row, 14pt under it,
    /// and the scroll view's own 14.
    ///
    /// The summary replaces that header with nothing, and it is the only full
    /// screen in the app with no chrome at the top — every root tab has a
    /// `ScreenHeader`, every pushed screen has a navigation bar, and this cover
    /// has the session header until the moment it finishes. At the 8pt it used
    /// to carry, a 130pt accuracy ring opened **70pt higher than anything the
    /// student had just been reading**, hard under the clock on a modern phone
    /// and 28pt from the top of an iPhone 8.
    private static let contentTop: CGFloat = 8 + 42 + 14 + 14

    @ObservedObject var runner: PracticeRunner
    var title: String?
    var onDone: () -> Void

    @EnvironmentObject private var store: AppStore
    @Environment(\.glassReduceMotion) private var reduceMotion
    @State private var animatedAccuracy: Double = 0

    var body: some View {
        ScrollView {
            VStack(spacing: Metrics.stackSpacing) {
                header.appearIn(0)
                stats.appearIn(1)

                if runner.coinsEarned > 0 { earnedCard.appearIn(2) }

                if !runner.improvedTags.isEmpty {
                    summaryCard(title: "Topics improved",
                                symbol: "arrow.up.right",
                                tint: Palette.success,
                                items: runner.improvedTags)
                        .appearIn(3)
                }

                if !runner.weakTags.isEmpty {
                    summaryCard(title: "Still needs work",
                                symbol: "exclamationmark.triangle",
                                tint: Palette.emphasis,
                                items: runner.weakTags)
                        .appearIn(4)
                }

                if !runner.missedQuestions.isEmpty {
                    missedList.appearIn(5)
                }

                nextStep.appearIn(6)

                // The suggestion used to be prose only; "try a mock exam",
                // "review your Mistake Notebook"; leaving the student to
                // find the way themselves. Now the advice is a button: it
                // dismisses this cover, and the app routes there.
                if let action = nextStepAction {
                    PrimaryButton(title: action.title,
                                  systemImage: action.symbol,
                                  isProminent: false) {
                        finish(collect: false)
                        action.perform(store)
                    }
                    .appearIn(7)
                }

                PrimaryButton(title: "Done", systemImage: "checkmark") { finish() }
                    .appearIn(8)
            }
            .padding(.horizontal, Metrics.gutter)
            .padding(.top, Self.contentTop)
            .padding(.bottom, 30)
        }
        .onAppear(perform: begin)
    }

    private func begin() {
        // The coins are held back from the wallet's *display* the moment this
        // screen appears, so the balance behind the cover cannot quietly land
        // on its new figure while the student is reading a summary. They are
        // released by `CoinCollectHost` once this cover is gone.
        if runner.coinsEarned > 0 {
            store.coinsAwaitingCollection = runner.coinsEarned
        }

        // The whole screen has been replaced under VoiceOver's focus. Saying
        // so starts it at the top, so the score and the coins are read in
        // order rather than never.
        if UIAccessibility.isVoiceOverRunning {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
                UIAccessibility.post(notification: .screenChanged, argument: nil)
            }
        }

        guard !reduceMotion else {
            animatedAccuracy = runner.accuracy
            return
        }
        withAnimation(.easeOut(duration: 0.9)) { animatedAccuracy = runner.accuracy }
    }

    /// Starts coin collection on dismissal. Skip it when immediately routing
    /// somewhere that covers the wallet.
    private func finish(collect: Bool = true) {
        if !collect { store.coinsAwaitingCollection = 0 }
        onDone()
    }

    /// What the session paid, and which part of it is repeatable.
    private var earnedCard: some View {
        HStack(spacing: 14) {
            CoinToken(size: 34)
            VStack(alignment: .leading, spacing: 2) {
                Text("+\(runner.coinsEarned) \(coinWord)")
                    .font(.appTileTitle)
                    .foregroundStyle(Palette.textPrimary)
                Text(earnedDetail)
                    .font(.appCaption)
                    .foregroundStyle(Palette.textSecondary)
            }
            Spacer(minLength: 0)
        }
        .padding(16)
        .frame(maxWidth: .infinity)
        .background(RoundedRectangle(cornerRadius: Metrics.cardRadius, style: .continuous)
            .fill(Palette.card))
        .metalRim(cornerRadius: Metrics.cardRadius, strength: 0.14)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Earned \(runner.coinsEarned) \(coinWord). \(earnedDetail).")
    }

    /// "Coins", as the Shop and the wallet say; one wrong answer pays one.
    private var coinWord: String { runner.coinsEarned == 1 ? "coin" : "coins" }

    private var earnedDetail: String {
        runner.coinsFromBonuses > 0
            ? "\(runner.coinsFromAnswers) from answers, \(runner.coinsFromBonuses) from bonuses"
            : "\(CoinRate.correctAnswer) for each correct answer, \(CoinRate.answer) for each wrong one"
    }


    private var header: some View {
        VStack(spacing: 12) {
            ZStack {
                ProgressRing(progress: runner.accuracy,
                             lineWidth: 12,
                             tint: accuracyTint)
                    .frame(width: 130, height: 130)
                VStack(spacing: 0) {
                    CountingNumber(value: animatedAccuracy * 100,
                                   font: .numeric(36),
                                   color: Palette.textPrimary) { "\(Int($0.rounded()))%" }
                    Text("accuracy")
                        .font(.appCaption)
                        .foregroundStyle(Palette.textSecondary)
                }
            }
            Text(title ?? "\(runner.mode.title) complete")
                .font(.appTitle)
                .foregroundStyle(Palette.textPrimary)
                .multilineTextAlignment(.center)
            Text("\(runner.correctCount) of \(runner.log.count) correct in \(formatted(runner.elapsed))")
                .font(.appCallout)
                .foregroundStyle(Palette.textSecondary)
        }
        .accessibilityElement(children: .combine)
    }

    private var accuracyTint: Color {
        switch runner.accuracy {
        case 0.85...:    return Palette.success
        case 0.6..<0.85: return Palette.markAccent
        default:         return Palette.emphasis
        }
    }

    private var stats: some View {
        HStack(spacing: 10) {
            StatCard(title: "Answered", value: "\(runner.log.count)", systemImage: "checkmark.circle")
            StatCard(title: "Correct", value: "\(runner.correctCount)",
                     systemImage: "hand.thumbsup", tint: Palette.success)
            StatCard(title: "Missed", value: "\(runner.log.count - runner.correctCount)",
                     systemImage: "arrow.uturn.left", tint: Palette.danger)
        }
    }

    private func summaryCard(title: String, symbol: String, tint: Color, items: [String]) -> some View {
        VStack(alignment: .leading, spacing: 9) {
            // The glyph carries the tint and the words take the ink:
            // `emphasis` as 12pt text on a card is 3.63:1 in dark mode.
            Label {
                Text(title).foregroundStyle(Palette.textPrimary)
            } icon: {
                Image(systemName: symbol).foregroundStyle(tint)
            }
            .font(.appCaptionBold)
            FlowTags(items: items, tint: tint)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .appCard()
    }

    private var missedList: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("Added to your Mistake Notebook", systemImage: "book.closed.fill")
                .font(.appCaptionBold)
                .foregroundStyle(Palette.danger)
            ForEach(runner.missedQuestions.prefix(4)) { question in
                Text("• \(question.text)")
                    .font(.appFootnote)
                    .foregroundStyle(Palette.textSecondary)
                    .lineLimit(3)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if runner.missedQuestions.count > 4 {
                Text("and \(runner.missedQuestions.count - 4) more")
                    .font(.appCaption)
                    .foregroundStyle(Palette.textTertiary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .appCard()
    }

    private var nextStep: some View {
        InfoBanner(systemImage: "arrow.right.circle",
                   title: "Suggested next session",
                   message: nextStepMessage,
                   tint: Palette.accent)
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
        if runner.accuracy >= 0.9 {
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
