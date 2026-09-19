//
//  ProgressDashboardView.swift
//  LCVI DECA Study App
//
//  Analytics without overwhelming the screen: headline stats first, then
//  breakdowns, then achievements.
//

import SwiftUI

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
    @State private var session: SessionPayload?

    private var dash: DashboardState { store.dashboard }

    // MARK: Body

    /// Four groups, not fourteen blocks.
    ///
    /// This screen used to run **nine `SectionHeader`s of equal weight** down a
    /// flat `VStack(spacing: 24)`, so nothing on it was more important than
    /// anything else and the eye had nothing to group by. The gaps now follow
    /// the hierarchy `Metrics` has stated all along — 32 between groups, 14
    /// between cards inside one, 10 under a heading — which is the rule
    /// `DesignSystem.swift` says the section gap was raised to 32 *for*, naming
    /// this screen.
    ///
    /// Each group answers one question: what today looks like, what to practise,
    /// how accurate you are, what you have earned.
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: Metrics.sectionSpacing) {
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
        VStack(alignment: .leading, spacing: Metrics.stackSpacing) {
            brandRow
            titleBlock
            statStrip
        }
    }

    /// Wordmark left, the profile pill right — the reference's second screen
    /// puts the student's own entry point in the slot the first screen gives
    /// to Credits.
    private var brandRow: some View {
        BrandRow {
            Button {
                Haptics.tap()
                store.requestedTab = .settings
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
            }
            .buttonStyle(PressableButtonStyle(scale: 0.95, haptic: false))
            .accessibilityLabel("Profile and settings")
        }
    }

    /// The screen says what it is, and the event says what it is.
    ///
    /// The slot used to hold the bare event code at 44pt — "PBM", "FMS" — which
    /// made a four-letter abbreviation the largest thing on the page while the
    /// name it stands for sat unused in `DECAEvents`, and left the screen never
    /// naming itself at all. §6 recorded the old arrangement as "the event
    /// standing in for the person"; the reason it gave (Glass has no name to
    /// greet) is satisfied by a subtitle just as well as by a headline.
    private var titleBlock: some View {
        ScreenHeader("Progress", subtitle: eventLine)
    }

    private var eventLine: String {
        if let event = store.settings.event { return "\(event.code) · \(event.name)" }
        return store.settings.track.displayName
    }

    // MARK: Stats

    /// Three figures, split by hairlines.
    ///
    /// Every label carries the noun its figure is counting. "Answered" was a
    /// bare integer with nothing saying *what* was answered, and "Streak" a bare
    /// integer with no unit — it read as a score rather than a run of days.
    ///
    /// It is the **best** streak here because the calendar below owns the
    /// current one, drawn as the band running through it and named in its
    /// caption. Two different facts rather than one fact twice — and the record
    /// is something the app has tracked since the first build and never showed.
    private var statStrip: some View {
        StatStrip(items: [
            .init(label: "Questions", value: "\(dash.totalQuestionsAnswered)"),
            .init(label: "Accuracy", value: "\(Int((dash.overallAccuracy * 100).rounded()))%"),
            .init(label: "Best streak", value: "\(dash.streak.longest)")
        ])
    }

    // MARK: Group 1 — the day and the week

    private var daysGroup: some View {
        VStack(alignment: .leading, spacing: Metrics.headerGap) {
            SectionHeader(title: "Your days")
            VStack(alignment: .leading, spacing: Metrics.stackSpacing) {
                todayCard
                calendarBlock
            }
        }
    }

    /// Today's short list, in **one** card.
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
            items.append(TodayItem(id: "quickthink",
                                   title: "One Quick Think",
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

    /// Floats, no card — §5's rule that cards group lists and single figures
    /// float, and a calendar is one object however many days it holds.
    private var calendarBlock: some View {
        VStack(alignment: .leading, spacing: Metrics.headerGap) {
            CardHeading(title: "Your days", caption: calendarCaption)
            StudyCalendar(days: history, streak: dash.streak)
        }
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

    // MARK: Group 2 — what to practise

    private var practiceGroup: some View {
        VStack(alignment: .leading, spacing: Metrics.headerGap) {
            SectionHeader(title: "What to practise")
            VStack(alignment: .leading, spacing: Metrics.stackSpacing) {
                indicatorCard
                if store.ai.isUsable { adviceCard }
            }
        }
    }

    /// **One card, weakest first**, where there were two.
    ///
    /// "Study these next" and "Your indicators" were the same rows sorted two
    /// ways — the weak end in one card, the strong end in another, from one
    /// fetch. That is two cards, eight bars and a question ("why is MK:001 in
    /// both?") for a screen whose job is to answer *what do I do next*. The
    /// strong end was never the answer to that, so this card is the weak end
    /// and the rest is one tap away.
    ///
    /// Three rows rather than five, because three fits on the screen with the
    /// heading that explains it.
    private var indicatorCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            // The caption used to carry a second sentence explaining that the
            // percentage is mastery. That word is under every figure now, which
            // is where a reader is when they need it.
            CardHeading(title: "Your weakest indicators",
                        caption: "Tap one to practise it.")

            if practiceQueue.isEmpty {
                Text("Nothing practised yet. Answer questions tagged with a performance indicator and they turn up here.")
                    .font(.appFootnote)
                    .foregroundStyle(Palette.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                // Hairlines, not a bigger gap. Three rows of the same shape
                // with nothing between them is where the eye loses track of
                // which sentence belongs to which figure — the same reason the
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
    /// then the ones never touched — the same order `suggested(cluster:limit:)`
    /// builds in the service, computed here so the card and the pushed list
    /// cannot disagree about it.
    private var practiceQueue: [IndicatorStat] {
        let practised = indicatorStats
            .filter { $0.timesAnswered > 0 || $0.roleplayCount > 0 }
            .sorted { $0.masteryScore < $1.masteryScore }
        let untouched = indicatorStats.filter { $0.timesAnswered == 0 && $0.roleplayCount == 0 }
        return practised + untouched
    }

    private var adviceCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            CardHeading(title: "Study advice")
            // No caption above the button. It would be a second line of
            // explanation directly over a control that already says what it
            // does, and the line under a running generation already says where
            // the work happens.
            VStack(alignment: .leading, spacing: 10) {
                if let aiAdvice {
                    AIProse(aiAdvice)
                } else if loadingAdvice {
                    // The light crosses the line it is talking about, which a
                    // spinner beside it could not do. A local model can take
                    // several seconds on an older phone and the only thing
                    // worse than a wait is a wait that looks like nothing is
                    // happening.
                    AIThinkingRow(label: "Reading your weak areas…",
                                  detail: "This runs on your device, so it can take a moment.",
                                  tint: Palette.accent)
                } else {
                    Button {
                        Haptics.tap()
                        requestAdvice()
                    } label: {
                        Label("Get study advice for my weak areas", systemImage: "sparkles")
                            .font(.appFootnote.weight(.semibold))
                            .foregroundStyle(Palette.accent)
                    }
                    .buttonStyle(.plain)
                    .accessibilityHint("Reviews your weakest indicators on this device")
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .appCard()
    }

    private func requestAdvice() {
        guard store.ai.isUsable, !loadingAdvice else { return }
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

    /// The band word is gone from this line. It was the fourth statement of one
    /// number in a row that already carried the bar, the percentage and the
    /// code's colour — and "Meets expectations" beside "67%" is the same fact
    /// said twice, in a place where the reader is counting.
    private func detail(for stat: IndicatorStat) -> String {
        if stat.timesAnswered == 0 && stat.roleplayCount == 0 { return "Not practised yet" }
        var parts = ["\(stat.timesCorrect) of \(stat.timesAnswered) correct"]
        if stat.roleplayCount > 0 {
            parts.append("\(stat.roleplayCount) roleplay\(stat.roleplayCount == 1 ? "" : "s")")
        }
        return parts.joined(separator: " · ")
    }

    // MARK: Group 3 — accuracy

    @ViewBuilder
    private var accuracyGroup: some View {
        let hasAccuracy = !clusterAccuracy.isEmpty || !tagAccuracy.isEmpty
        if hasAccuracy || !mockSummaries.isEmpty {
            VStack(alignment: .leading, spacing: Metrics.headerGap) {
                SectionHeader(title: "Accuracy")
                VStack(alignment: .leading, spacing: Metrics.stackSpacing) {
                    if hasAccuracy { weakAreasCard }
                    if !mockSummaries.isEmpty { examScoreCard }
                }
            }
        }
    }

    /// **Twelve bars became twelve lines of text**, in one card instead of two.
    ///
    /// The cluster card and the topic card asked the same question — where do
    /// you get things wrong — and answered it with two stacks of six identical
    /// capsules. A bar earns its place when a reader has to compare lengths at
    /// a glance; **sorted worst-first, the order already does that**, and the
    /// bar is then a second drawing of a number printed beside it. The number
    /// is tinted on the same thresholds the bars used, so the colour survives
    /// as reinforcement rather than as the only channel — which is also why
    /// this no longer needs a key.
    private var weakAreasCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            CardHeading(title: "Weakest areas",
                        caption: "Sorted weakest first, across every question you have answered.")

            if !clusterAccuracy.isEmpty {
                accuracyGroupRows(title: "By cluster", rows: clusterRows)
            }
            if !tagAccuracy.isEmpty {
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
        tagAccuracy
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
        case 0.6..<0.85: return Palette.accent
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

    // MARK: Group 4 — achievements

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
                        ForEach(achievements.prefix(8)) { status in
                            AchievementBadge(status: status, size: 54, showsTitle: false)
                        }
                    }
                    // Eight unlabelled badges in a card with nothing saying the
                    // card goes anywhere. Five of the thirteen are only ever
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
        availableIndicatorCodes = Set(store.bank.allIndicatorCodes())
        clusterAccuracy = store.sessions.accuracyByCluster()
        tagAccuracy = store.sessions.accuracyByTag(cluster: nil)
        mockSummaries = store.mocks.summaries()
        history = store.streaks.history(days: 365, goal: store.settings.dailyGoal)
        achievements = store.achievements.statuses()
    }
}

// MARK: - Every indicator

/// The full list, pushed rather than expanded in place.
///
/// "Show all" used to grow the card on the dashboard, which on the
/// combined-exam track means 113 rows appearing under a heading — a card that
/// is most of the screen, in a screen that is already a scroll. A push is the
/// pattern this file already uses for achievements, and it gives the list room
/// for the sort control it needs.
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
            LazyVStack(alignment: .leading, spacing: Metrics.stackSpacing) {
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
            VStack(alignment: .leading, spacing: Metrics.sectionSpacing) {
                if !unlocked.isEmpty {
                    section(title: "Unlocked", items: unlocked)
                }
                if !locked.isEmpty {
                    section(title: "Still to earn", items: locked)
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

    private var unlocked: [AchievementStatus] { statuses.filter(\.isUnlocked) }
    private var locked: [AchievementStatus] { statuses.filter { !$0.isUnlocked } }

    private func section(title: String, items: [AchievementStatus]) -> some View {
        VStack(alignment: .leading, spacing: Metrics.headerGap) {
            SectionHeader(title: title,
                          // The hold is not something anyone guesses, so the
                          // line that already explains the tap explains it too.
                          subtitle: items.first?.isUnlocked == true
                            ? "\(items.count) · tap to replay, hold to tilt"
                            : "\(items.count)")
            VStack(spacing: 10) {
                ForEach(items) { status in
                    if status.isUnlocked {
                        // Press-activated rather than touch-activated: this is
                        // a ScrollView, and a zero-distance drag on every row
                        // would be a list that cannot be scrolled. Holding
                        // picks the card up; tapping still replays the badge.
                        TiltCard(maxAngle: 10,
                                 activation: .press,
                                 cornerRadius: Metrics.cardRadius,
                                 onTap: {
                                     // Reuses the app's celebration overlay so a
                                     // student can watch a badge they have
                                     // already earned again.
                                     Haptics.tap()
                                     store.enqueue(.achievement(status.definition))
                                 }) {
                            row(status)
                        }

                    } else {
                        row(status)
                    }
                }
            }
        }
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
                if let date = status.unlockedAt {
                    Text("Earned \(date.formatted(date: .abbreviated, time: .omitted))")
                        .font(.appCaption)
                        .foregroundStyle(status.definition.isGold ? Palette.emphasis : Palette.accent)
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
