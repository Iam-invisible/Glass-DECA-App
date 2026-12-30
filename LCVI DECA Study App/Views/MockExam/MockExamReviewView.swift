//
//  MockExamReviewView.swift
//  LCVI DECA Study App
//
//  Results: animated score, topic and indicator breakdowns, missed questions,
//  a suggested study plan and full question review.
//

import SwiftUI

struct MockExamReviewView: View {
    let attemptID: UUID
    var onDone: () -> Void

    @EnvironmentObject private var store: AppStore
    @Environment(\.glassReduceMotion) private var reduceMotion

    @State private var summary: MockExamSummary?
    @State private var outcomes: [MockQuestionOutcome] = []
    @State private var topics: [MockTopicAccuracy] = []
    @State private var indicatorRows: [MockTopicAccuracy] = []
    @State private var plan: [String] = []
    @State private var previousScore: Double?
    @State private var animatedScore: Double = 0
    @State private var showingAll = false
    @State private var pushAll = false
    @State private var retrySession: SessionPayload?

    private var missed: [MockQuestionOutcome] { outcomes.filter { !$0.isCorrect } }

    /// Only answered questions reach the notebook (`finishMockExam` skips a
    /// blank one), so the note says which of the missed ones it holds.
    private var notebookNote: String? {
        guard !missed.isEmpty else { return nil }
        let blank = missed.filter { $0.selectedIndex < 0 }.count
        if blank == 0 { return "Already saved to your Mistake Notebook" }
        if blank == missed.count { return "Unanswered questions are not saved to your Mistake Notebook" }
        return "Wrong answers are saved to your Mistake Notebook. Unanswered ones are not."
    }

    var body: some View {
        ScrollView {
            VStack(spacing: Metrics.tileGap) {
                if let summary {
                    hero(summary).appearIn(0)
                    Group {
                        topicSection.appearIn(1)
                        indicatorSection.appearIn(2)
                        missedSection.appearIn(3)
                        planSection.appearIn(4)
                        PlainList(rows: [PlainRow(title: "Review every question", value: "",
                                                  detail: "All \(outcomes.count) questions with your answer and the explanation.",
                                                  symbol: "list.bullet.rectangle") { pushAll = true }])
                            .appearIn(5)
                    }
                    .padding(.horizontal, Metrics.tileGap)
                }
            }
            .scrollOffsetProbe()
            .padding(.bottom, 16)
        }
        .reportsScrollOffset()
        .safeAreaInset(edge: .bottom, spacing: 0) {
            FootBar {
                if missed.isEmpty {
                    PrimaryButton(title: "Done") { onDone() }
                } else {
                    PrimaryButton(title: missed.count == 1 ? "Practise the one you missed"
                                  : "Practise the \(missed.count) you missed", action: retry)
                }
            }
        }
        .appCanvas()
        .pinnedBar(symbol: "xmark", label: "Done", onClose: onDone)
        .navigationDestination(isPresented: $pushAll) { FullExamReviewList(outcomes: outcomes) }
        .onAppear(perform: load)
        // No celebration or bunny layer here: this is the root of a
        // `NavigationStack`, which is told it has disappeared whenever a
        // screen is pushed over it, and that dropped the count of covers to
        // zero with this one still up. The cover in `MockExamsView` holds them.
        .fullScreenCover(item: $retrySession) { payload in
            PracticeSessionView(payload: payload).environmentObject(store)
        }
    }

    // MARK: Load

    private func load() {
        summary = store.mocks.summaries().first { $0.id == attemptID }
        outcomes = store.mocks.outcomes(for: attemptID)
        topics = store.mocks.topicAccuracy(for: outcomes)
        indicatorRows = store.mocks.indicatorAccuracy(for: outcomes)
        if let track = summary?.track {
            plan = store.mocks.suggestedPlan(for: outcomes, track: track)
            previousScore = store.mocks.previousScore(track: track, before: attemptID)
        }
        guard let summary else { return }
        if reduceMotion {
            animatedScore = summary.scorePercent
        } else {
            withAnimation(.easeOut(duration: 1.1)) { animatedScore = summary.scorePercent }
        }
    }

    private var improvement: Double? {
        guard let summary, let previousScore else { return nil }
        let delta = summary.scorePercent - previousScore
        return abs(delta) < 0.5 ? nil : delta
    }

    // MARK: Header

    private func hero(_ summary: MockExamSummary) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HeroLabel(summary.track.examName)
                .fixedSize(horizontal: false, vertical: true)
            CountingFigure(value: animatedScore, unit: "%", size: 96)
                .padding(.vertical, 2)
            AdaptiveStack(horizontalSpacing: 6, verticalSpacing: 6) {
                if let improvement {
                    BlueChip(text: "\(Int(abs(improvement).rounded())) points \(improvement > 0 ? "up" : "down")",
                             symbol: improvement > 0 ? "arrow.up" : "arrow.down")
                }
                BlueChip(text: "\(summary.correctCount) of \(summary.questionCount)", symbol: "checkmark")
                BlueChip(text: durationText(summary.durationSeconds), symbol: "clock")
            }
        }
        .padding(.horizontal, 24)
        .padding(.top, pinnedBarHeight)
        .blueHero(bottom: 28)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spoken(summary))
    }

    private func spoken(_ summary: MockExamSummary) -> String {
        var text = "\(summary.track.examName). Score \(Int(summary.scorePercent.rounded())) percent, \(summary.correctCount) of \(summary.questionCount) correct, in \(durationText(summary.durationSeconds))."
        if let improvement {
            text += " \(Int(abs(improvement).rounded())) points \(improvement > 0 ? "up" : "down") from your last one."
        }
        return text
    }

    private func retry() {
        let built = BuiltSession(mode: .mockRetry,
                                 cluster: summary.flatMap { $0.track.selectionCluster },
                                 questions: missed.map(\.question).shuffled(),
                                 composition: ["\(missed.count) missed on your last cluster exam"])
        retrySession = SessionPayload(session: built, title: "Retry missed")
    }

    // MARK: Breakdowns

    @ViewBuilder
    private var topicSection: some View {
        // One question on a topic says nothing about it, so those are left to
        // the indicators and the list of missed questions.
        let lost = topics.filter { $0.total > 1 && $0.correct < $0.total }
        if !lost.isEmpty {
            PageSection(title: "Where the marks went") {
                ForEach(Array(lost.prefix(6).enumerated()), id: \.element.id) { index, topic in
                    if index > 0 { RowLine() }
                    VStack(alignment: .leading, spacing: 9) {
                        HStack(alignment: .firstTextBaseline, spacing: 10) {
                            Text(topic.name.sentenceCased)
                                .font(.appBodyMedium)
                                .foregroundStyle(Palette.textPrimary)
                                .frame(maxWidth: .infinity, alignment: .leading)
                            Text("\(topic.correct)/\(topic.total)")
                                .font(.appCallout)
                                .monospacedDigit()
                                .foregroundStyle(Palette.textSecondary)
                        }
                        SegmentBar(total: topic.total, done: topic.correct,
                                   lit: Palette.markAccent, unlit: Palette.cardSunken, height: 10)
                    }
                    .padding(.vertical, 13)
                    .accessibilityElement(children: .combine)
                }
            }
        }
    }

    @ViewBuilder
    private var indicatorSection: some View {
        if !indicatorRows.isEmpty {
            PageSection(title: "By performance indicator") {
                VStack(spacing: 16) {
                    ForEach(indicatorRows.prefix(6)) { row in
                        PerformanceIndicatorBar(code: row.name,
                                                text: SeedIndicators.text(forCode: row.name) ?? "Performance indicator",
                                                value: row.accuracy,
                                                detail: "\(row.correct) of \(row.total) on this exam",
                                                tint: barTint(row.accuracy),
                                                valueLabel: "correct")
                    }
                }
                .padding(.vertical, 12)
            }
        }
    }

    private func barTint(_ value: Double) -> Color {
        switch value {
        case 0.85...:    return Palette.success
        case 0.6..<0.85: return Palette.markAccent
        default:         return Palette.danger
        }
    }

    // MARK: Missed

    @ViewBuilder
    private var missedSection: some View {
        VStack(alignment: .leading, spacing: Metrics.tileGap) {
            SectionHeader(title: "Missed questions", subtitle: notebookNote)
                .padding(.horizontal, 18)
                .padding(.top, 20)
                .padding(.bottom, 4)

            if missed.isEmpty {
                InfoBanner(systemImage: "checkmark.seal.fill",
                           title: "Perfect score",
                           message: "Nothing was missed on this attempt.",
                           tint: Palette.success)
            } else {
                ForEach(missed.prefix(showingAll ? missed.count : 3)) { outcome in
                    MockQuestionRow(outcome: outcome)
                }

                if missed.count > 3 && !showingAll {
                    SecondaryButton(title: "Show all \(missed.count)") {
                        withAnimation(reduceMotion ? nil : Motion.snappy) { showingAll = true }
                    }
                }
            }
        }
    }

    // MARK: Plan

    @ViewBuilder
    private var planSection: some View {
        if !plan.isEmpty {
            PageSection(title: "What to study next") {
                VStack(alignment: .leading, spacing: 12) {
                    ForEach(Array(plan.enumerated()), id: \.offset) { index, step in
                        HStack(alignment: .top, spacing: 10) {
                            Text("\(index + 1)")
                                .font(.appCaptionBold)
                                .foregroundStyle(Palette.accent)
                                .frame(width: 20, height: 20)
                                .background(Circle().fill(Palette.accentSoft))
                            Text(step)
                                .font(.appCallout)
                                .foregroundStyle(Palette.textPrimary)
                                .fixedSize(horizontal: false, vertical: true)
                            Spacer(minLength: 0)
                        }
                    }
                }
                .padding(.vertical, 12)
            }
        }
    }

    private func durationText(_ seconds: Double) -> String {
        let total = max(0, Int(seconds.rounded()))
        if total < 60 { return "\(total)s" }
        return "\(total / 60)m \(total % 60)s"
    }
}

// MARK: - Question row

struct MockQuestionRow: View {
    let outcome: MockQuestionOutcome
    @EnvironmentObject private var store: AppStore
    @Environment(\.glassReduceMotion) private var reduceMotion
    @State private var expanded = false
    @State private var isBookmarked = false

    private var question: QuestionData { outcome.question }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top, spacing: 10) {
                Button {
                    toggleExpanded()
                } label: {
                    HStack(alignment: .top, spacing: 10) {
                        Image(systemName: outcome.isCorrect ? "checkmark.circle.fill" : "xmark.circle.fill")
                            .font(.system(size: 17, weight: .semibold))
                            .foregroundStyle(outcome.isCorrect ? Palette.success : Palette.danger)
                        VStack(alignment: .leading, spacing: 4) {
                            Text(question.text)
                                .font(.appCallout.weight(.medium))
                                .foregroundStyle(Palette.textPrimary)
                                .multilineTextAlignment(.leading)
                                .lineLimit(expanded ? nil : 2)
                                .fixedSize(horizontal: false, vertical: true)
                            if expanded, let figure = QuestionFigure.forQuestion(question.id) {
                                QuestionFigureView(figure: figure)
                                    .padding(.vertical, 4)
                            }
                            if outcome.flagged {
                                TagPill(text: "Flagged", color: Palette.emphasis, soft: Palette.emphasisSoft, icon: "flag.fill")
                            }
                        }
                    }
                }
                .buttonStyle(.plain)

                Spacer(minLength: 0)
                bookmarkButton
                Button(action: toggleExpanded) {
                    Image(systemName: expanded ? "chevron.up" : "chevron.down")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(Palette.textTertiary)
                        .frame(width: 30, height: 30)
                        .hitTarget()
                }
                .buttonStyle(.plain)
                .accessibilityLabel(expanded ? "Collapse question" : "Expand question")
            }

            if expanded {
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(Array(question.choices.enumerated()), id: \.offset) { index, text in
                        HStack(alignment: .top, spacing: 8) {
                            Text(AnswerLetter(rawValue: index)?.label ?? "")
                                .font(.appCaptionBold)
                                .foregroundStyle(color(for: index))
                                .frame(width: 16, alignment: .leading)
                            Text(text)
                                .font(.appFootnote)
                                .foregroundStyle(color(for: index))
                                .fixedSize(horizontal: false, vertical: true)
                            Spacer(minLength: 0)
                            if index == question.correctIndex {
                                Image(systemName: "checkmark")
                                    .font(.system(size: 11, weight: .bold))
                                    .foregroundStyle(Palette.success)
                            } else if index == outcome.selectedIndex {
                                Image(systemName: "xmark")
                                    .font(.system(size: 11, weight: .bold))
                                    .foregroundStyle(Palette.danger)
                            }
                        }
                    }
                    if outcome.selectedIndex < 0 {
                        Text("You didn't answer this question.")
                            .font(.appCaption)
                            .foregroundStyle(Palette.textTertiary)
                    }
                    if !question.explanation.isEmpty {
                        Divider().overlay(Palette.stroke)
                        Text(question.explanation)
                            .font(.appFootnote)
                            .foregroundStyle(Palette.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    if question.hasChoiceRationales {
                        Divider().overlay(Palette.stroke)
                        ChoiceRationaleList(question: question,
                                            selectedIndex: outcome.selectedIndex < 0 ? nil : outcome.selectedIndex)
                    }
                    Divider().overlay(Palette.stroke)
                    ContentReportButton(report: .question(question))
                }
                .transition(reduceMotion ? .opacity : .opacity.combined(with: .move(edge: .top)))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .appCard()
        .onAppear { isBookmarked = question.isBookmarked }
    }

    private var bookmarkButton: some View {
        Button {
            toggleBookmark()
        } label: {
            Image(systemName: isBookmarked ? "bookmark.fill" : "bookmark")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(isBookmarked ? Palette.emphasis : Palette.textTertiary)
                .frame(width: 30, height: 30)
                .background(Circle().fill(isBookmarked ? Palette.emphasisSoft : Palette.cardSunken))
                .hitTarget()
        }
        .buttonStyle(PressableButtonStyle(scale: 0.94, haptic: false))
        .accessibilityLabel(isBookmarked ? "Remove bookmark" : "Bookmark question")
    }

    private func toggleExpanded() {
        Haptics.tap()
        withAnimation(reduceMotion ? nil : Motion.snappy) { expanded.toggle() }
    }

    private func toggleBookmark() {
        Haptics.select()
        let next = !isBookmarked
        if store.bank.setBookmarked(next, questionID: question.id) {
            withAnimation(Motion.quick) { isBookmarked = next }
            store.refresh()
        }
    }

    private func color(for index: Int) -> Color {
        if index == question.correctIndex { return Palette.success }
        if index == outcome.selectedIndex { return Palette.danger }
        return Palette.textSecondary
    }
}

// MARK: - Full list

struct FullExamReviewList: View {
    let outcomes: [MockQuestionOutcome]

    var body: some View {
        ScrollView {
            LazyVStack(spacing: 10) {
                ForEach(outcomes) { outcome in
                    MockQuestionRow(outcome: outcome)
                }
            }
            .padding(.horizontal, Metrics.gutter)
            .padding(.vertical, 12)
        }
        .appCanvas()
        .bluePage("All questions")
    }
}
