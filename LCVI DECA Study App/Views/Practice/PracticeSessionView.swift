//
//  PracticeSessionView.swift
//  LCVI DECA Study App
//
//  The question screen used by daily practice, review, mistakes, custom
//  practice and Exam Cram.
//

import SwiftUI

struct PracticeSessionView: View {
    let payload: SessionPayload

    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @StateObject private var runner: PracticeRunner
    @State private var showingExitConfirm = false
    @State private var bookmarkedIDs: Set<UUID> = []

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
                    VStack(alignment: .leading, spacing: 16) {
                        if let question = runner.current {
                            questionMetaRow(for: question)
                            questionText(question)
                            choices(for: question)

                            if runner.revealed {
                                feedbackArea(for: question)
                                    .id("feedback")
                            }
                        }
                        Color.clear.frame(height: 26)
                    }
                    .padding(.horizontal, Metrics.gutter)
                    .padding(.top, 14)
                    .padding(.bottom, 12)
                }
                .onChange(of: runner.revealed) { revealed in
                    guard revealed, !reduceMotion else { return }
                    withAnimation(Motion.gentle) { proxy.scrollTo("feedback", anchor: .top) }
                }
            }

            footer
        }
    }

    // MARK: - Header

    /// Floating, not a bar.
    ///
    /// It used to sit on a `Palette.card` strip with a hairline under it, which
    /// is the one piece of chrome in the app that still looked like a toolbar.
    /// On this theme every surface floats on the ground, so the close button is
    /// a disc, the counts are a pill, and the track runs between them with
    /// nothing behind it.
    private var header: some View {
        HStack(spacing: 12) {
            Button {
                Haptics.tap()
                if runner.log.isEmpty {
                    dismiss()
                } else {
                    showingExitConfirm = true
                }
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(Palette.textPrimary)
                    .frame(width: 42, height: 42)
                    .background(Circle().fill(Palette.cardSunken))
            }
            .buttonStyle(PressableButtonStyle(scale: 0.92, haptic: false))
            .accessibilityLabel("Close session")

            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(Palette.cardSunken)
                    Capsule()
                        .fill(Palette.accent)
                        .frame(width: max(10, geo.size.width * progressFraction))
                        .animation(reduceMotion ? nil : Motion.snappy, value: progressFraction)
                }
            }
            .frame(height: 8)

            Text("\(min(runner.index + 1, runner.questions.count))/\(runner.questions.count)")
                .font(.numeric(13, weight: .semibold))
                .foregroundStyle(Palette.textPrimary)
                .padding(.horizontal, 13)
                .frame(height: 42)
                .background(Capsule().fill(Palette.cardSunken))

            if runner.timeLimit != nil {
                TimerPill(text: runner.timeDisplay, isWarning: runner.isTimeCritical)
            }
        }
        .padding(.horizontal, Metrics.gutter)
        .padding(.top, 8)
        .padding(.bottom, 14)
        .accessibilityElement(children: .contain)
    }

    private var progressFraction: Double {
        guard !runner.questions.isEmpty else { return 0 }
        let answered = Double(runner.index) + (runner.revealed ? 1 : 0)
        return min(1, answered / Double(runner.questions.count))
    }

    // MARK: - Question content

    private func questionMetaRow(for question: QuestionData) -> some View {
        HStack(spacing: 10) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    TagPill(text: payload.title ?? question.cluster.shortName,
                            color: question.cluster.tint,
                            soft: question.cluster.tint.opacity(0.13),
                            icon: question.cluster.symbol)
                    TagPill(text: question.difficulty.title,
                            color: question.difficulty.color,
                            soft: question.difficulty.color.opacity(0.13))
                    ForEach(question.tags.prefix(2), id: \.self) { tag in
                        TagPill(text: tag, color: Palette.textSecondary, soft: Palette.cardSunken)
                    }
                    ForEach(question.performanceIndicators.prefix(2), id: \.self) { code in
                        TagPill(text: code, color: Palette.emphasis, soft: Palette.emphasisSoft, icon: "target")
                    }
                }
                .padding(.vertical, 1)
            }

            Button {
                toggleBookmark(question)
            } label: {
                Image(systemName: bookmarkedIDs.contains(question.id) ? "bookmark.fill" : "bookmark")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(bookmarkedIDs.contains(question.id) ? Palette.emphasis : Palette.textTertiary)
                    .frame(width: 36, height: 36)
                    .background(Circle().fill(bookmarkedIDs.contains(question.id) ? Palette.emphasisSoft : Palette.cardSunken))
            }
            .buttonStyle(PressableButtonStyle(scale: 0.94, haptic: false))
            .accessibilityLabel(bookmarkedIDs.contains(question.id) ? "Remove bookmark" : "Bookmark question")
        }
    }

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

    /// On a card, with room around it.
    ///
    /// Still set in the sans, deliberately. Every heading in this theme is the
    /// display serif and this is the one place that rule is broken: a
    /// high-contrast serif at 20pt is a worse read for a paragraph somebody is
    /// working through under time pressure, and the question is the one piece
    /// of text in the app that has to be read rather than recognised.
    private func questionText(_ question: QuestionData) -> some View {
        Text(question.text)
            .font(.appQuestion)
            .foregroundStyle(Palette.textPrimary)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(20)
            .background(
                RoundedRectangle(cornerRadius: 28, style: .continuous)
                    .fill(Palette.card)
            )
            .metalRim(cornerRadius: 28, strength: 0.16)
            .accessibilityAddTraits(.isHeader)
    }

    private func choices(for question: QuestionData) -> some View {
        VStack(spacing: 9) {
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

    private func feedbackArea(for question: QuestionData) -> some View {
        let isCorrect = runner.selected == question.correctIndex
        return VStack(alignment: .leading, spacing: 12) {
            AnimatedFeedbackBanner(
                isCorrect: isCorrect,
                title: isCorrect ? "Correct" : "Not quite",
                message: isCorrect
                    ? nil
                    : "Answer \(AnswerLetter(rawValue: question.correctIndex)?.label ?? "") is correct. Saved to your Mistake Notebook."
            )

            explanationCard(for: question)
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
            } else if !store.ai.isUsable {
                VStack(alignment: .leading, spacing: 6) {
                    Label("No explanation saved", systemImage: "text.alignleft")
                        .font(.appCaptionBold)
                        .foregroundStyle(Palette.textSecondary)
                    Text("This question doesn't have a written explanation yet. Review \(topicHint(for: question)) and add an explanation from the Question Bank Manager.")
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
                    Label("Performance indicator", systemImage: "target")
                        .font(.appCaptionBold)
                        .foregroundStyle(Palette.emphasis)
                    ForEach(question.performanceIndicators, id: \.self) { code in
                        Text("\(code) — \(SeedIndicators.text(forCode: code) ?? "Indicator")")
                            .font(.appFootnote)
                            .foregroundStyle(Palette.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }

            aiSection(for: question)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .appCard()
    }

    @ViewBuilder
    private func aiSection(for question: QuestionData) -> some View {
        if store.ai.isUsable {
            Divider().overlay(Palette.stroke)

            if let explanation = runner.aiExplanation {
                VStack(alignment: .leading, spacing: 6) {
                    Label("AI coaching · on device", systemImage: "sparkles")
                        .font(.appCaptionBold)
                        .foregroundStyle(Palette.accent)
                    Text(explanation)
                        .font(.appCallout)
                        .foregroundStyle(Palette.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .transition(.opacity.combined(with: .move(edge: .top)))
            } else if runner.isLoadingAI {
                HStack(spacing: 8) {
                    ProgressView().controlSize(.small)
                    Text("Thinking on device…")
                        .font(.appFootnote)
                        .foregroundStyle(Palette.textSecondary)
                }
                .accessibilityLabel("Generating AI explanation on device")
            } else if runner.aiFailed {
                Text("AI coaching couldn't run for this question. The written explanation above still applies.")
                    .font(.appFootnote)
                    .foregroundStyle(Palette.textTertiary)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                Button {
                    Haptics.tap()
                    runner.requestAIExplanation(store: store,
                                                question: question,
                                                selectedIndex: runner.selected ?? -1)
                } label: {
                    Label("Explain with AI", systemImage: "sparkles")
                        .font(.appFootnote.weight(.semibold))
                        .foregroundStyle(Palette.accent)
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func topicHint(for question: QuestionData) -> String {
        if let tag = question.tags.first { return tag }
        return question.cluster.shortName.lowercased()
    }

    // MARK: - Footer

    /// Floats, with the same clearance as the app's tab bar. The divider and
    /// the card strip it sat on are gone for the same reason the header's are.
    private var footer: some View {
        Group {
            if runner.revealed {
                PrimaryButton(title: runner.isLastQuestion ? "Finish session" : "Continue",
                              systemImage: runner.isLastQuestion ? "flag.checkered" : "arrow.right",
                              tint: runner.selected == runner.current?.correctIndex
                                    ? Palette.success : Palette.accent) {
                    runner.advance(store: store)
                }
            } else {
                PrimaryButton(title: "Submit answer",
                              isEnabled: runner.selected != nil) {
                    runner.submit(store: store)
                }
            }
        }
        .padding(.horizontal, Metrics.gutter)
        .padding(.bottom, 19)
    }
}

// MARK: - Summary

struct SessionSummaryView: View {
    @ObservedObject var runner: PracticeRunner
    var title: String?
    var onDone: () -> Void

    @EnvironmentObject private var store: AppStore
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var animatedAccuracy: Double = 0

    /// The balance the pill is showing right now, which starts at what the
    /// student had before this session and climbs as the coins land. The real
    /// balance was banked answer by answer and is already correct — this is
    /// only the number on screen catching up with it.
    @State private var walletShown = 0
    @State private var walletBump: CGFloat = 1
    @State private var flightAnchors: [CoinFlightRole: CGRect] = [:]
    /// The path, frozen at the moment the flight starts.
    ///
    /// The source anchor lives inside the `ScrollView`, so it keeps publishing
    /// a new frame as the student scrolls. Reading it live meant a scroll
    /// halfway through the flight moved the launch point under the coins and
    /// they visibly jumped. Snapshotting is also what makes the flight safe
    /// when the card scrolls off — the coins still come from where it was,
    /// which is where the student saw it.
    @State private var flightPath: (from: CGRect, to: CGRect)?

    private var openingBalance: Int { store.settings.coins - runner.coinsEarned }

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

                // The suggestion used to be prose only — "try a mock exam",
                // "review your Mistake Notebook" — leaving the student to
                // find the way themselves. Now the advice is a button: it
                // dismisses this cover, and the app routes there.
                if let action = nextStepAction {
                    PrimaryButton(title: action.title,
                                  systemImage: action.symbol,
                                  isProminent: false) {
                        onDone()
                        action.perform(store)
                    }
                    .appearIn(7)
                }

                PrimaryButton(title: "Done", systemImage: "checkmark") { onDone() }
                    .appearIn(8)
            }
            .padding(.horizontal, Metrics.gutter)
            .padding(.top, 8)
            .padding(.bottom, 30)
        }
        // A `safeAreaInset` rather than a `ZStack`, so the scroll content is
        // inset by the bar instead of starting underneath it. Safe here because
        // there is no `NavigationStack` in this cover to swallow it (§8.5).
        .safeAreaInset(edge: .top) { walletBar }
        .coordinateSpace(name: CoinFlight.space)
        .onCoinFlightAnchors { flightAnchors = $0 }
        .overlay { flightLayer }
        .onAppear(perform: begin)
    }

    private func begin() {
        walletShown = openingBalance

        guard !reduceMotion else {
            animatedAccuracy = runner.accuracy
            walletShown = store.settings.coins
            return
        }

        withAnimation(.easeOut(duration: 0.9)) { animatedAccuracy = runner.accuracy }
        guard runner.coinsEarned > 0 else { return }

        // After the appear stagger and the accuracy count, so the coins are not
        // competing with the ring for the same second of attention.
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.05) {
            guard let source = flightAnchors[.source],
                  let target = flightAnchors[.target] else {
                // No anchors means the layout never resolved. Land the balance
                // rather than leaving the pill showing a stale number forever.
                walletShown = store.settings.coins
                return
            }
            flightPath = (source, target)
        }
    }

    // MARK: The wallet

    private var walletBar: some View {
        HStack {
            Spacer(minLength: 0)
            CreditsPill(credits: walletShown)
                .scaleEffect(walletBump)
                .coinFlightAnchor(.target)
        }
        .padding(.horizontal, Metrics.gutter)
        .padding(.top, 4)
        .padding(.bottom, 10)
    }

    /// What the session paid, and which part of it is repeatable.
    private var earnedCard: some View {
        HStack(spacing: 14) {
            CoinToken(size: 34)
            VStack(alignment: .leading, spacing: 2) {
                Text("+\(runner.coinsEarned) credits")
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
        .coinFlightAnchor(.source)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Earned \(runner.coinsEarned) credits. \(earnedDetail).")
    }

    private var earnedDetail: String {
        runner.coinsFromBonuses > 0
            ? "\(runner.coinsFromAnswers) from answers, \(runner.coinsFromBonuses) from bonuses"
            : "\(CoinRate.correctAnswer) for each correct answer, \(CoinRate.answer) for each try"
    }

    @ViewBuilder
    private var flightLayer: some View {
        if let path = flightPath {
            CoinFlightLayer(amount: runner.coinsEarned,
                            from: path.from,
                            to: path.to,
                            onLand: land,
                            onFinish: { flightPath = nil })
        }
    }

    private func land(_ delivered: Int) {
        walletShown = openingBalance + delivered
        // `Motion.bubble` is legal on this by the area rule — a 13pt figure in
        // a 28pt disc, not a panel (§5).
        withAnimation(Motion.bubble) { walletBump = 1.12 }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
            withAnimation(Motion.bubble) { walletBump = 1 }
        }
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
        case 0.6..<0.85: return Palette.accent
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
            Label(title, systemImage: symbol)
                .font(.appCaptionBold)
                .foregroundStyle(tint)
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
            return NextStepAction(title: "Set up a mock exam", symbol: "doc.text") {
                $0.openMockExams()
            }
        }
        if !runner.missedQuestions.isEmpty {
            return NextStepAction(title: "Open Mistake Notebook", symbol: "book.closed") {
                $0.openMistakeNotebook()
            }
        }
        return nil
    }

    private var nextStepMessage: String {
        if runner.log.isEmpty { return "Start a daily practice session to build your streak." }
        if runner.accuracy >= 0.9 {
            return "Strong session. Try a timed mock exam to test yourself under pressure."
        }
        if !runner.weakTags.isEmpty {
            return "Run a topic session on \(runner.weakTags.prefix(2).joined(separator: " and ")), then review your Mistake Notebook."
        }
        return "Review your Mistake Notebook, then come back tomorrow to keep the streak alive."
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
