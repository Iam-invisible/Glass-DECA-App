//
//  ProgressDashboardView.swift
//  LCVI DECA Study App
//
//  Analytics without overwhelming the screen: headline stats first, then
//  breakdowns, then achievements.
//

import SwiftUI

/// Progress is the densest screen in the app, and at the shared gaps it was
/// reported as jumbled. Measured, the cause is one number doing two jobs: the
/// gap between two whole cards is `ProgressGap.peer` at 14, and the largest
/// gap *inside* a card on this screen is also 14 — `weakAreasCard` and the
/// achievements grid both use it — with the rest at 9 to 12. So two rows of one
/// card sat exactly as far apart as two separate cards, and nothing grouped.
/// §5 names that failure mode: a screen that uses one gap everywhere gives the
/// eye nothing to group by.
///
/// **The gaps that separate open up; the gap that binds does not.**
/// `Metrics.headerGap` still ties a `SectionHeader` to what it names at 10, and
/// card internals are untouched — that contrast is what the card edge is read
/// against. The hierarchy keeps its shape and steps harder: **10 / 20 / 44**
/// against 10 / 14 / 32, so 2.0x and 2.2x where it was 1.4x and 2.3x.
private enum ProgressGap {
    /// Peers inside one group. `ProgressGap.peer` (14), opened up.
    static let peer: CGFloat = 20
    /// Between groups. `ProgressGap.section` (32), opened up.
    static let section: CGFloat = 44
}

struct ProgressDashboardView: View {
    @EnvironmentObject private var store: AppStore

    @State private var indicatorStats: [IndicatorStat] = []
    @State private var availableIndicatorCodes: Set<String> = []
    @State private var clusterAccuracy: [DECACluster: (correct: Int, total: Int)] = [:]
    @State private var tagAccuracy: [(tag: String, correct: Int, total: Int)] = []
    @State private var mockSummaries: [MockExamSummary] = []
    /// A year, not a week. `history` runs one fetch whatever the span, and the
    /// calendar needs enough behind it to step back through.
    @State private var history: [DailyProgressSnapshot] = []
    @State private var achievements: [AchievementStatus] = []
    @State private var aiAdvice: String?
    @State private var loadingAdvice = false
    /// True while a finished answer is waiting for the matrix's wave to reach
    /// the core. The button stays busy through it so the dots are still
    /// rippling at the instant the burst comes out of them.
    @State private var holdingAdvice = false
    /// The last request came back with nothing. Without it the old advice
    /// vanished and the button returned to rest, which read as a dead tap.
    @State private var adviceFailed = false
    @State private var session: SessionPayload?

    private var dash: DashboardState { store.dashboard }

    // MARK: Body

    /// Groups daily activity, practice priorities, accuracy and achievements.
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: ProgressGap.section) {
                    head.appearIn(0)
                    daysGroup.appearIn(1)
                    practiceGroup.appearIn(2)
                    accuracyGroup.appearIn(3)
                    achievementsGroup.appearIn(4)
                }
                .scrollOffsetProbe()
                .padding(.horizontal, Metrics.gutter)
                .padding(.top, 8)
                .padding(.bottom, 24)
            }
            .reportsScrollOffset()
            .appCanvas()
            .rootScreenChrome()
        }
        .onAppear(perform: reload)
        .fullScreenCover(item: $session) { payload in
            PracticeSessionView(payload: payload).environmentObject(store)
        }
    }

    // MARK: The head of the screen

    private var head: some View {
        VStack(alignment: .leading, spacing: ProgressGap.peer) {
            brandRow
            titleBlock
            statStrip
            if store.ai.isUsable { adviceBlock }
        }
    }

    /// Generates local study advice and displays the latest response.
    private var adviceBlock: some View {
        VStack(alignment: .leading, spacing: ProgressGap.peer) {
            // `holdingAdvice` is kept but is never true now: the reveal no
            // longer waits for the matrix, so the button returns to rest the
            // frame the advice lands, which is the frame it starts flowing
            // out of it.
            PrimaryButton(title: aiAdvice == nil || holdingAdvice ? "Get study advice" : "Get new advice",
                          systemImage: "sparkles",
                          isBusy: loadingAdvice || holdingAdvice,
                          action: requestAdvice)
                .accessibilityHint("Reviews your weakest indicators on this device")
                // The advice flows out of this button. See `AIAnswerReveal`.
                .aiRevealSource()

            if loadingAdvice || holdingAdvice || aiAdvice != nil {
                AIAnswerReveal(isReady: aiAdvice != nil,
                               origin: LiquidBurst.underButton,
                               edge: .card,
                               onHold: { holdingAdvice = $0 }) {
                    AIProse(aiAdvice ?? "")
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .appCard()
                } waiting: {
                    // Not a heading and not a repeat of the button: a local
                    // model can take several seconds on an older phone, and
                    // this is the only place that says why the wait is
                    // happening.
                    Text("Running on your device. This can take a moment.")
                        .font(.appCaption)
                        .foregroundStyle(Palette.textSecondary)
                }
            } else if adviceFailed {
                // Same shape as the other AI sites' failure line. The button
                // above is the retry, so there is no second one here.
                Text("Study advice couldn't run this time. Try again in a moment.")
                    .font(.appFootnote)
                    .foregroundStyle(Palette.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        // Button and advice measured in one space, so the liquid knows where
        // the button is.
        .aiRevealSpace()
    }

    /// Wordmark left, the profile pill right; the reference's second screen
    /// puts the student's own entry point in the slot the first screen gives
    /// to Credits. It opens the profile ticket over the app, which links on
    /// to Settings.
    private var brandRow: some View {
        BrandRow {
            Button {
                Haptics.tap()
                store.showProfile = true
            } label: {
                HStack(spacing: 8) {
                    Text("Profile")
                        .font(.appFootnote)
                        .foregroundStyle(Palette.textSecondary)
                    Image(systemName: store.settings.track.symbol)
                        .font(.system(size: 13, weight: .light))
                        .foregroundStyle(Palette.canvas)
                        .frame(width: 28, height: 28)
                        .background(Circle().fill(Palette.textPrimary))
                }
                .padding(.leading, 14)
                .padding(.trailing, 4)
                .padding(.vertical, 4)
                .background(Capsule(style: .continuous).fill(Palette.cardSunken))
                .hitOutset(visibleHeight: 36)
            }
            .buttonStyle(PressableButtonStyle(scale: 0.95, haptic: false))
            .accessibilityLabel("Profile")
        }
    }

    /// Uses the full event name as context instead of making its code the page title.
    private var titleBlock: some View {
        ScreenHeader("Progress", subtitle: eventLine)
    }

    private var eventLine: String {
        if let event = store.settings.event { return "\(event.code) · \(event.name)" }
        return store.settings.track.displayName
    }

    // MARK: Stats

    /// Summary figures for questions, accuracy and longest streak.
    private var statStrip: some View {
        StatStrip(items: [
            // `.formatted()` because a String interpolation does not group
            // digits (§8.63), and the profile ticket prints this same figure
            // as "1,240".
            .init(label: "Questions", value: dash.totalQuestionsAnswered.formatted()),
            .init(label: "Accuracy", value: "\(Int((dash.overallAccuracy * 100).rounded()))%"),
            .init(label: "Best streak", value: "\(dash.streak.longest)")
        ])
    }

    // MARK: Group 1; the day and the week

    private var daysGroup: some View {
        VStack(alignment: .leading, spacing: Metrics.headerGap) {
            SectionHeader(title: "Your days", subtitle: calendarCaption)
            VStack(alignment: .leading, spacing: ProgressGap.peer) {
                todayCard
                calendarBlock
            }
        }
    }

    /// Today's short list, in one card.
    ///
    /// It was three separate rounded rectangles stacked under a ruled heading,
    /// which is three objects drawn for one list. Hairlines do the separating a
    /// card each was doing, the way `StatStrip` already divides its figures.
    private var todayCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            CardHeading(title: "Today",
                        caption: "\(dash.today.answered) of \(store.settings.dailyGoal) questions answered")
            VStack(spacing: 0) {
                ForEach(Array(todayItems.enumerated()), id: \.element.id) { index, item in
                    if index > 0 { hairline }
                    CheckRow(title: item.title, isDone: item.isDone, action: item.action)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .appCard()
    }

    private struct TodayItem: Identifiable {
        let id: String
        let title: String
        let isDone: Bool
        let action: () -> Void
    }

    private var todayItems: [TodayItem] {
        var items: [TodayItem] = [
            TodayItem(id: "questions",
                      title: "Answer \(store.settings.dailyGoal) questions",
                      isDone: dash.today.goalMet,
                      action: startDailyPractice)
        ]
        if store.settings.eventHasRoleplay {
            // The goal runs 1 to 10, and the tick waits for all of it, so the
            // row names the number rather than always saying one. Read from
            // the same value `quickThinkGoalMet` compares against.
            let thinkGoal = max(1, dash.quickThinkGoal)
            items.append(TodayItem(id: "quickthink",
                                   title: thinkGoal == 1 ? "One Quick Think" : "\(thinkGoal) Quick Thinks",
                                   isDone: dash.quickThinkGoalMet,
                                   action: { store.requestedTab = .study }))
        }
        items.append(TodayItem(id: "review",
                               title: dash.dueForReview > 0
                                   ? "Clear \(dash.dueForReview) due for review"
                                   : "Nothing due for review",
                               isDone: dash.dueForReview == 0,
                               action: { store.requestedTab = .study }))
        return items
    }

    /// Floats without a card or extra heading because the calendar is one figure
    /// and its month row already names the period.
    private var calendarBlock: some View {
        StudyCalendar(days: history, streak: dash.streak)
    }

    /// The streak is named once, here, and drawn once, as the band running
    /// through the calendar. The stat strip carries the *best* streak instead,
    /// which is a different fact and one the app had never shown.
    private var calendarCaption: String {
        let run = dash.streak.current
        let streakPart = run == 0
            ? "No streak running"
            : "\(run)-day streak"
        return "\(streakPart) · goal is \(store.settings.dailyGoal) questions a day"
    }

    private func startDailyPractice() {
        let remaining = dash.today.goalMet ? store.settings.dailyGoal : max(1, dash.today.remaining)
        let built = store.sessions.build(.daily(cluster: store.settings.selectionCluster, count: remaining))
        guard !built.questions.isEmpty else { return }
        session = SessionPayload(session: built)
    }

    // MARK: - What to practise

    private var practiceGroup: some View {
        VStack(alignment: .leading, spacing: Metrics.headerGap) {
            SectionHeader(title: "What to practise",
                          subtitle: "Your weakest indicators. Tap one to start a drill.")
            indicatorCard
        }
    }

    /// Three weakest indicators with a link to the full list.
    private var indicatorCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            if practiceQueue.isEmpty {
                Text("Nothing practised yet. Answer questions tagged with a performance indicator and they will appear here.")
                    .font(.appFootnote)
                    .foregroundStyle(Palette.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                // Hairlines, not a bigger gap. Three rows of the same shape
                // with nothing between them is where the eye loses track of
                // which sentence belongs to which figure; the same reason the
                // today checklist above is divided rather than spaced.
                VStack(spacing: 0) {
                    ForEach(Array(practiceQueue.prefix(3).enumerated()), id: \.element.id) { index, stat in
                        if index > 0 {
                            hairline.padding(.vertical, 13)
                        }
                        indicatorRow(stat)
                    }
                }
            }

            if indicatorStats.count > 3 {
                NavigationLink {
                    IndicatorListView(stats: indicatorStats,
                                      availableCodes: availableIndicatorCodes) { stat in
                        startIndicatorDrill(stat)
                    }
                } label: {
                    HStack(spacing: 5) {
                        Text("See all \(indicatorStats.count)")
                            .font(.appFootnote.weight(.semibold))
                        Image(systemName: "chevron.right")
                            .font(.system(size: 11, weight: .semibold))
                            .decorative()
                    }
                    .foregroundStyle(Palette.accent)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .appCard()
    }

    /// The order a student should work in: practised-but-weak first, ascending,
    /// then the ones never touched; the same order `suggested(cluster:limit:)`
    /// builds in the service, computed here so the card and the pushed list
    /// cannot disagree about it.
    private var practiceQueue: [IndicatorStat] {
        let practised = indicatorStats
            .filter { $0.timesAnswered > 0 || $0.roleplayCount > 0 }
            .sorted { $0.masteryScore < $1.masteryScore }
        let untouched = indicatorStats.filter { $0.timesAnswered == 0 && $0.roleplayCount == 0 }
        return practised + untouched
    }

    private func requestAdvice() {
        guard store.ai.isUsable, !loadingAdvice, !holdingAdvice else { return }
        // Cleared, not left standing. `AIAnswerReveal` starts its hold when
        // `isReady` goes false→true, so advice that is never cleared means the
        // second request and every one after it swaps its text in with no
        // burst at all. It is also the more honest waiting state: the advice on
        // screen is not an answer to the question just asked.
        aiAdvice = nil
        adviceFailed = false
        loadingAdvice = true
        let weak = store.indicators.weakest(cluster: store.settings.selectionCluster, limit: 3)
        let weakTopics = tagAccuracy
            .filter { $0.total >= 2 && Double($0.correct) / Double($0.total) < 0.7 }
            .prefix(3)
            .map(\.tag)
        Task { @MainActor in
            aiAdvice = await store.ai.studyAdvice(track: store.settings.track,
                                                  weakIndicators: weak,
                                                  weakTopics: Array(weakTopics),
                                                  accuracy: dash.overallAccuracy)
            loadingAdvice = false
            adviceFailed = aiAdvice == nil
            if aiAdvice != nil { Haptics.tap() }
        }
    }

    /// One indicator, and the only thing the PI heatmap did that this list did
    /// not: tapping builds a 12-question drill on that code.
    ///
    /// A code with no questions in the bank dims and stops responding rather
    /// than opening an empty session.
    @ViewBuilder
    private func indicatorRow(_ stat: IndicatorStat) -> some View {
        let available = availableIndicatorCodes.contains(stat.code)
        Button {
            startIndicatorDrill(stat)
        } label: {
            PerformanceIndicatorBar(code: stat.code,
                                    text: stat.text,
                                    value: stat.masteryScore,
                                    detail: detail(for: stat),
                                    valueLabel: "mastery")
                .opacity(available ? 1 : 0.5)
        }
        .buttonStyle(PressableButtonStyle(scale: 0.99, haptic: false))
        .disabled(!available)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(stat.code), \(stat.text), \(Int((stat.masteryScore * 100).rounded())) percent mastery")
        .accessibilityHint(available ? "Practise this indicator" : "No questions available for this indicator")
    }

    private func startIndicatorDrill(_ stat: IndicatorStat) {
        Haptics.tap()
        var options = SessionOptions(mode: .indicator, cluster: nil, count: 12)
        options.indicators = [stat.code]
        let built = store.sessions.build(options)
        guard !built.questions.isEmpty else { return }
        session = SessionPayload(session: built, title: "PI \(stat.code)")
    }

    /// Summarizes attempts without repeating the mastery band shown elsewhere.
    private func detail(for stat: IndicatorStat) -> String {
        if stat.timesAnswered == 0 && stat.roleplayCount == 0 { return "Not practised yet" }
        var parts = ["\(stat.timesCorrect) of \(stat.timesAnswered) correct"]
        if stat.roleplayCount > 0 {
            parts.append("\(stat.roleplayCount) roleplay\(stat.roleplayCount == 1 ? "" : "s")")
        }
        return parts.joined(separator: " · ")
    }

    // MARK: - Accuracy

    @ViewBuilder
    private var accuracyGroup: some View {
        let hasAccuracy = !clusterAccuracy.isEmpty || !tagAccuracy.isEmpty
        if hasAccuracy || !mockSummaries.isEmpty {
            VStack(alignment: .leading, spacing: Metrics.headerGap) {
                SectionHeader(title: "Accuracy")
                VStack(alignment: .leading, spacing: ProgressGap.peer) {
                    if hasAccuracy { weakAreasCard }
                    if !mockSummaries.isEmpty { examScoreCard }
                }
            }
        }
    }

    /// Weakest cluster and topic rows, sorted by accuracy.
    private var weakAreasCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            CardHeading(title: "Weakest areas",
                        caption: "Sorted weakest first, across every question you have answered.")

            if !clusterAccuracy.isEmpty {
                accuracyGroupRows(title: "By cluster", rows: clusterRows)
            }
            if !topicRows.isEmpty {
                if !clusterAccuracy.isEmpty { hairline }
                accuracyGroupRows(title: "By topic", rows: topicRows)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .appCard()
    }

    private struct AccuracyRow: Identifiable {
        let id: String
        let label: String
        let correct: Int
        let total: Int
        var value: Double { total == 0 ? 0 : Double(correct) / Double(total) }
    }

    private var clusterRows: [AccuracyRow] {
        clusterAccuracy
            .map { AccuracyRow(id: $0.key.rawValue, label: $0.key.shortName,
                               correct: $0.value.correct, total: $0.value.total) }
            .sorted { $0.value < $1.value }
    }

    private var topicRows: [AccuracyRow] {
        // Two answers minimum. One wrong answer on a tag is a data point, not
        // a weak topic, and sorting weakest first puts every single-question
        // tag at 0% above the topics the student actually keeps missing: on a
        // seeded phone with 55 answers, four of the six slots were "0 of 1".
        // `requestAdvice` already used this threshold to pick what to tell the
        // model; the screen was the half that did not.
        tagAccuracy
            .filter { $0.total >= 2 }
            .map { AccuracyRow(id: $0.tag, label: $0.tag.capitalized,
                               correct: $0.correct, total: $0.total) }
            .sorted { $0.value < $1.value }
            .prefix(6)
            .map { $0 }
    }

    private func accuracyGroupRows(title: String, rows: [AccuracyRow]) -> some View {
        VStack(alignment: .leading, spacing: 9) {
            Text(title)
                .font(.appCaptionBold)
                .foregroundStyle(Palette.textSecondary)
                .accessibilityAddTraits(.isHeader)

            ForEach(rows) { row in
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Text(row.label)
                        .font(.appFootnote)
                        .foregroundStyle(Palette.textPrimary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)

                    Spacer(minLength: 8)

                    Text("\(row.correct) of \(row.total)")
                        .font(.appCaption)
                        .foregroundStyle(Palette.textSecondary)
                        .monospacedDigit()

                    Text("\(Int((row.value * 100).rounded()))%")
                        .font(.appCaptionBold)
                        .foregroundStyle(barTint(row.value))
                        .monospacedDigit()
                        .frame(width: 38, alignment: .trailing)
                }
                .accessibilityElement(children: .combine)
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

    private var examScoreCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            CardHeading(title: "Cluster exam scores",
                        caption: "\(mockSummaries.count) attempt\(mockSummaries.count == 1 ? "" : "s")")
            ScoreTrendChart(summaries: mockSummaries.reversed(), showsTitle: false)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .appCard()
    }

    // MARK: Group 4; achievements

    private var achievementsGroup: some View {
        VStack(alignment: .leading, spacing: Metrics.headerGap) {
            SectionHeader(title: "Achievements",
                          subtitle: "\(achievements.filter(\.isUnlocked).count) of \(achievements.count) unlocked")
            NavigationLink {
                AchievementsView()
            } label: {
                VStack(spacing: 14) {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 4),
                              spacing: 14) {
                        ForEach(achievementPreview) { status in
                            AchievementBadge(status: status, size: 54, showsTitle: false, showsTier: true)
                        }
                    }
                    // Eight unlabelled badges in a card with nothing saying the
                    // card goes anywhere. Most of the list is only ever
                    // visible through this push.
                    HStack(spacing: 5) {
                        Text("See all \(achievements.count)")
                            .font(.appFootnote.weight(.semibold))
                            .foregroundStyle(Palette.accent)
                        Image(systemName: "chevron.right")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(Palette.accent)
                            .decorative()
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .appCard()
            }
            .buttonStyle(PressableButtonStyle(scale: 0.99, haptic: false))
        }
    }

    /// What the card's eight slots show: the rarest earned first, then the
    /// easiest still to earn, which is the next one a student can get.
    /// Definition order alone would fill the card with Common badges.
    private var achievementPreview: [AchievementStatus] {
        let earned = achievements.filter(\.isUnlocked)
            .sorted { $0.definition.tier > $1.definition.tier }
        let next = achievements.filter { !$0.isUnlocked }
        return Array((earned + next).prefix(8))
    }

    // MARK: Furniture

    private var hairline: some View {
        Rectangle()
            .fill(Palette.stroke)
            .frame(height: 1)
    }

    // MARK: Load

    private func reload() {
        store.refresh()
        indicatorStats = store.indicators.stats(cluster: store.settings.selectionCluster)
        // Distinct values, not a read of every question: this runs on each
        // switch to the tab, which rebuilds the screen.
        availableIndicatorCodes = store.bank.indicatorCodesInUse()
        clusterAccuracy = store.sessions.accuracyByCluster()
        tagAccuracy = store.sessions.accuracyByTag(cluster: nil)
        mockSummaries = store.mocks.summaries()
        history = store.streaks.history(days: 365, goal: store.settings.dailyGoal)
        achievements = store.achievements.statuses()
    }
}

// MARK: - Every indicator

/// Full indicator list with weak-to-strong and strong-to-weak sorting.
struct IndicatorListView: View {
    let stats: [IndicatorStat]
    let availableCodes: Set<String>
    let onPractise: (IndicatorStat) -> Void

    @State private var weakestFirst = true

    private var ordered: [IndicatorStat] {
        stats.sorted { weakestFirst ? $0.masteryScore < $1.masteryScore
                                    : $0.masteryScore > $1.masteryScore }
    }

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: ProgressGap.peer) {
                AppSegmentedPicker("Order",
                                   selection: $weakestFirst,
                                   options: [true, false]) { $0 ? "Weakest first" : "Strongest first" }

                ForEach(ordered) { stat in
                    let available = availableCodes.contains(stat.code)
                    Button {
                        onPractise(stat)
                    } label: {
                        PerformanceIndicatorBar(code: stat.code,
                                                text: stat.text,
                                                value: stat.masteryScore,
                                                detail: detail(for: stat),
                                                valueLabel: "mastery")
                            .opacity(available ? 1 : 0.5)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .appCard()
                    }
                    .buttonStyle(PressableButtonStyle(scale: 0.99, haptic: false))
                    .disabled(!available)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("\(stat.code), \(stat.text), \(Int((stat.masteryScore * 100).rounded())) percent mastery")
                    .accessibilityHint(available ? "Practise this indicator" : "No questions available for this indicator")
                }
            }
            .padding(.horizontal, Metrics.gutter)
            .padding(.vertical, 14)
        }
        .appCanvas()
        .navigationTitle("Indicators")
        .toolbar(.visible, for: .navigationBar)
        .navigationBarTitleDisplayMode(.inline)
    }

    private func detail(for stat: IndicatorStat) -> String {
        if stat.timesAnswered == 0 && stat.roleplayCount == 0 { return "Not practised yet" }
        var parts = ["\(stat.timesCorrect) of \(stat.timesAnswered) correct"]
        if stat.roleplayCount > 0 {
            parts.append("\(stat.roleplayCount) roleplay\(stat.roleplayCount == 1 ? "" : "s")")
        }
        parts.append(MasteryBand.title(score: stat.masteryScore, answered: stat.timesAnswered))
        return parts.joined(separator: " · ")
    }
}

// MARK: - Achievements grid

struct AchievementsView: View {
    @EnvironmentObject private var store: AppStore
    @State private var statuses: [AchievementStatus] = []

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: ProgressGap.section) {
                if statuses.contains(where: \.isUnlocked) {
                    Text("Tap an earned achievement to replay it.")
                        .font(.appFootnote)
                        .foregroundStyle(Palette.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                ForEach(AchievementTier.allCases) { tier in
                    let items = statuses.filter { $0.definition.tier == tier }
                    if !items.isEmpty { section(tier: tier, items: items) }
                }
            }
            .padding(.horizontal, Metrics.gutter)
            .padding(.vertical, 14)
        }
        .appCanvas()
        .navigationTitle("Achievements")
        .toolbar(.visible, for: .navigationBar)
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { statuses = store.achievements.statuses() }
    }

    /// One section per tier, easiest first, earned rows at the top of each.
    private func section(tier: AchievementTier, items: [AchievementStatus]) -> some View {
        let earned = items.filter(\.isUnlocked)
        let ordered = earned + items.filter { !$0.isUnlocked }
        return VStack(alignment: .leading, spacing: Metrics.headerGap) {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                SectionHeader(title: tier.title,
                              subtitle: "\(earned.count) of \(items.count) earned · \(coinRange(tier)) coins")
                Spacer(minLength: 0)
                TierPips(tier: tier, size: 6)
            }
            VStack(spacing: 10) {
                ForEach(ordered) { status in
                    if status.isUnlocked {
                        // A plain button, not a `TiltCard`. The tilt's press
                        // activation picks a card up after 0.16s, which is
                        // shorter than the pause before most scrolls, so a
                        // finger resting on a row tilted it and the list did
                        // not move. It only showed once every row was earned
                        // (GLASSUNLOCK): with a few, there were still plain
                        // rows to scroll from. A button in a ScrollView never
                        // takes the drag. Tapping still replays the badge
                        // through the app's celebration overlay.
                        Button {
                            store.enqueue(.achievement(status.definition))
                        } label: {
                            row(status)
                        }
                        .buttonStyle(PressableButtonStyle(scale: 0.98))
                    } else {
                        row(status)
                    }
                }
            }
        }
    }

    private func coinRange(_ tier: AchievementTier) -> String {
        let range = CoinRate.achievementRange(tier)
        return range.lowerBound == range.upperBound
            ? range.lowerBound.formatted()
            : "\(range.lowerBound.formatted())–\(range.upperBound.formatted())"
    }

    private func row(_ status: AchievementStatus) -> some View {
        HStack(spacing: 13) {
            AchievementBadge(status: status, size: 48, showsTitle: false)
            VStack(alignment: .leading, spacing: 3) {
                Text(status.definition.title)
                    .font(.appBodyMedium)
                    .foregroundStyle(status.isUnlocked ? Palette.textPrimary : Palette.textSecondary)
                    .multilineTextAlignment(.leading)
                Text(status.definition.detail)
                    .font(.appCaption)
                    .foregroundStyle(Palette.textTertiary)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                // Each badge pays its own amount, so a locked row says what it
                // will pay. An earned one may have paid something else (1.0
                // paid 25 for every badge, the unlock code pays nothing).
                if status.unlockedAt == nil {
                    Text("Pays \(CoinRate.achievement(status.definition).formatted()) coins")
                        .font(.appCaption)
                        .foregroundStyle(Palette.textSecondary)
                }
                if let date = status.unlockedAt {
                    Text("Earned \(date.formatted(date: .abbreviated, time: .omitted))")
                        .font(.appCaption)
                        .foregroundStyle(status.definition.tier.tint)
                }
            }
            Spacer(minLength: 0)
            if status.isUnlocked {
                Image(systemName: "play.circle")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(Palette.textTertiary)
            }
        }
        .appCard()
        .accessibilityElement(children: .combine)
        .accessibilityHint(status.isUnlocked ? "Replays the unlock animation" : "")
    }
}
