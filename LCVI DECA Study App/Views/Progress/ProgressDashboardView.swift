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
    @State private var suggested: [IndicatorStat] = []
    @State private var availableIndicatorCodes: Set<String> = []
    @State private var clusterAccuracy: [DECACluster: (correct: Int, total: Int)] = [:]
    @State private var tagAccuracy: [(tag: String, correct: Int, total: Int)] = []
    @State private var mockSummaries: [MockExamSummary] = []
    @State private var weekHistory: [DailyProgressSnapshot] = []
    @State private var achievements: [AchievementStatus] = []
    @State private var showAllIndicators = false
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
    /// Every label now carries the noun its figure is counting. "Answered" was
    /// a bare integer with nothing saying *what* was answered, and "Streak" a
    /// bare integer with no unit — it read as a score rather than a run of days.
    private var statStrip: some View {
        StatStrip(items: [
            .init(label: "Questions", value: "\(dash.totalQuestionsAnswered)"),
            .init(label: "Accuracy", value: "\(Int((dash.overallAccuracy * 100).rounded()))%"),
            .init(label: "Day streak", value: "\(dash.streak.current)")
        ])
    }

    // MARK: Group 1 — the day and the week

    private var daysGroup: some View {
        VStack(alignment: .leading, spacing: Metrics.headerGap) {
            SectionHeader(title: "Your days",
                          subtitle: "\(store.settings.dailyGoal) questions a day")
            VStack(alignment: .leading, spacing: Metrics.stackSpacing) {
                todayCard
                weekBlock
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
    /// float, and the week is one figure seven times.
    private var weekBlock: some View {
        VStack(alignment: .leading, spacing: Metrics.headerGap) {
            CardHeading(title: "Last 7 days",
                        caption: "Goal is \(store.settings.dailyGoal) a day")
            WeekBarChart(days: weekHistory, goal: store.settings.dailyGoal)
        }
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
            SectionHeader(title: "What to practise",
                          subtitle: "\(store.settings.track.shortName) · tap a row to practise it")
            VStack(alignment: .leading, spacing: Metrics.stackSpacing) {
                if !suggested.isEmpty { studyNextCard }
                indicatorCard
                if store.ai.isUsable { adviceCard }
            }
        }
    }

    /// The weakest indicators, drawn the way every other indicator is drawn.
    ///
    /// These three used to appear **twice** on this screen, from one fetch: as
    /// bare code chips near the top — "FI:085", tappable, explaining nothing —
    /// and again further down as code-plus-statement rows that explained the
    /// code and could not be tapped. The rendering that taught you what the
    /// code meant was the one you could not act on. One rendering now, and it
    /// is the one that does both.
    private var studyNextCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            CardHeading(title: "Study these next",
                        caption: "Weak, or not practised yet")
            VStack(spacing: 14) {
                ForEach(suggested) { stat in
                    indicatorRow(stat)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .appCard()
    }

    private var indicatorCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            CardHeading(title: "Your indicators",
                        caption: indicatorCaption,
                        actionTitle: showAllIndicators ? "Show less" : "Show all") {
                withAnimation(Motion.snappy) { showAllIndicators.toggle() }
            }

            if displayedIndicators.isEmpty {
                Text("Nothing practised yet. Answer questions tagged with a performance indicator and they turn up here.")
                    .font(.appFootnote)
                    .foregroundStyle(Palette.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                // Lazy because "Show all" on the combined-exam track has no
                // cluster to filter by and can ask for all 113 rows at once,
                // each of which is two `Text`s, a `GeometryReader` and two
                // capsules.
                LazyVStack(spacing: 14) {
                    ForEach(displayedIndicators) { stat in
                        indicatorRow(stat)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .appCard()
    }

    /// Says which end of the list this is, and what the percentage means.
    ///
    /// The card is sorted strongest-first and was headed "tap one to practise
    /// it", which told a student the opposite of what it was showing. And the
    /// percentage is a *mastery* score — confidence-weighted, so it converges on
    /// raw accuracy only after about eight answers — which is why a row can
    /// legitimately read "44%" beside "4 of 5 correct". Naming it once here is
    /// what stops that reading as a contradiction; suffixing every row with the
    /// word was measured and costs more than it buys (38 of the 113 indicator
    /// statements would start truncating, where none do today).
    private var indicatorCaption: String {
        let scope = showAllIndicators
            ? "All \(indicatorStats.count), strongest first."
            : "Your strongest five."
        return "\(scope) A percentage is mastery, which rises as you answer more."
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
    /// than opening an empty session. That gating is also why the suggestions
    /// card draws through here — as bare chips they had no gating at all, so a
    /// chip for a code the bank cannot serve looked identical to one that
    /// worked and did nothing when tapped.
    @ViewBuilder
    private func indicatorRow(_ stat: IndicatorStat) -> some View {
        let available = availableIndicatorCodes.contains(stat.code)
        Button {
            startIndicatorDrill(stat)
        } label: {
            PerformanceIndicatorBar(code: stat.code,
                                    text: stat.text,
                                    value: stat.masteryScore,
                                    detail: detail(for: stat))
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

    private var displayedIndicators: [IndicatorStat] {
        let practiced = indicatorStats.filter { $0.timesAnswered > 0 || $0.roleplayCount > 0 }
        let sorted = practiced.sorted { $0.masteryScore > $1.masteryScore }
        if showAllIndicators { return indicatorStats.sorted { $0.masteryScore > $1.masteryScore } }
        return Array(sorted.prefix(5))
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

    // MARK: Group 3 — accuracy

    @ViewBuilder
    private var accuracyGroup: some View {
        let hasBars = !clusterAccuracy.isEmpty || !tagAccuracy.isEmpty
        if hasBars || !mockSummaries.isEmpty {
            VStack(alignment: .leading, spacing: Metrics.headerGap) {
                SectionHeader(title: "Accuracy")
                VStack(alignment: .leading, spacing: Metrics.stackSpacing) {
                    if !clusterAccuracy.isEmpty { clusterCard }
                    if !tagAccuracy.isEmpty { topicCard }
                    if hasBars {
                        ChartKey(items: [
                            .init(color: Palette.danger, label: "Needs work"),
                            .init(color: Palette.accent, label: "Getting there"),
                            .init(color: Palette.success, label: "On track")
                        ])
                    }
                    if !mockSummaries.isEmpty { examScoreCard }
                }
            }
        }
    }

    /// The bars are coloured by how you did, on both cards.
    ///
    /// This one used to pass `cluster.tint`, which returns the accent for all
    /// six clusters (§5a retired the cluster tints), so every bar was one
    /// colour and the argument carried nothing — while the topic card below it
    /// used the same component to mean something entirely different. One
    /// component, one meaning, one key under both.
    private var clusterCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            CardHeading(title: "By cluster", caption: "Across every cluster, not only yours")
            VStack(spacing: 13) {
                ForEach(DECACluster.allCases.filter { clusterAccuracy[$0] != nil }) { cluster in
                    let entry = clusterAccuracy[cluster]!
                    let value = entry.total == 0 ? 0 : Double(entry.correct) / Double(entry.total)
                    LabeledBar(label: cluster.shortName,
                               value: value,
                               caption: "\(entry.correct) of \(entry.total)",
                               tint: barTint(value))
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .appCard()
    }

    private var topicCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            CardHeading(title: "By topic", caption: "Your six most-answered topics")
            VStack(spacing: 13) {
                ForEach(tagAccuracy.prefix(6), id: \.tag) { row in
                    let value = row.total == 0 ? 0 : Double(row.correct) / Double(row.total)
                    LabeledBar(label: row.tag.capitalized,
                               value: value,
                               caption: "\(row.correct) of \(row.total)",
                               tint: barTint(value))
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .appCard()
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
        suggested = store.indicators.suggested(cluster: store.settings.selectionCluster, limit: 3)
        availableIndicatorCodes = Set(store.bank.allIndicatorCodes())
        clusterAccuracy = store.sessions.accuracyByCluster()
        tagAccuracy = store.sessions.accuracyByTag(cluster: nil)
        mockSummaries = store.mocks.summaries()
        weekHistory = store.streaks.history(days: 7, goal: store.settings.dailyGoal)
        achievements = store.achievements.statuses()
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
