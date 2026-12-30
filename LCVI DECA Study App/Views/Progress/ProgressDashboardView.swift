//
//  ProgressDashboardView.swift
//  LCVI DECA Study App
//
//  You: what you have done on the blue, what to work on in one list, and the
//  detail behind each figure a tap away. The Shop, Settings and the wallet are
//  reached from here.
//

import SwiftUI

struct ProgressDashboardView: View {
    @EnvironmentObject private var store: AppStore

    @State private var indicatorStats: [IndicatorStat] = []
    @State private var availableIndicatorCodes: Set<String> = []
    @State private var tagAccuracy: [(tag: String, correct: Int, total: Int)] = []
    /// A year, because the calendar steps back through it. The card takes the
    /// last 28.
    @State private var history: [DailyProgressSnapshot] = []
    @State private var achievements: [AchievementStatus] = []
    @State private var session: SessionPayload?

    /// The areas of the student's exam, the costliest first.
    @State private var examAreas: [ExamAreaStat] = []

    @State private var pushMarks = false
    @State private var pushAccuracy = false
    @State private var pushIndicators = false
    @State private var pushCalendar = false
    @State private var pushAchievements = false
    @State private var pushShop = false
    @State private var pushSettings = false

    private var dash: DashboardState { store.dashboard }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: Metrics.tileGap) {
                    hero.appearIn(0)

                    TilePair {
                        indicatorTile
                        badgeTile
                    }
                    .padding(.horizontal, Metrics.tileGap)
                    .appearIn(1)

                    let race = WeekRace(days: Array(history.suffix(14)))
                    if !race.isEmpty {
                        WeekRaceCard(race: race)
                            .padding(.horizontal, Metrics.tileGap)
                            .appearIn(2)
                    }

                    if store.settings.eventHasExam, examAreas.contains(where: \.isJudged) {
                        PlainList(heading: "What's costing you marks", rows: marksRows)
                            .padding(.horizontal, Metrics.tileGap)
                            .appearIn(2)
                    } else if !weakTopics.isEmpty {
                        PlainList(heading: "Weakest topics", rows: weakTopics)
                            .padding(.horizontal, Metrics.tileGap)
                            .appearIn(2)
                    }

                    PlainList(rows: detailRows)
                        .padding(.horizontal, Metrics.tileGap)
                        .appearIn(3)
                }
                .scrollOffsetProbe()
                .padding(.bottom, 24)
            }
            .reportsScrollOffset()
            .appCanvas()
            .rootScreenChrome()
            .navigationDestination(isPresented: $pushMarks) {
                ExamMarksView(track: store.settings.track, onPractise: practise(area:))
            }
            .navigationDestination(isPresented: $pushAccuracy) { AccuracyView() }
            .navigationDestination(isPresented: $pushIndicators) {
                IndicatorListView(stats: indicatorStats,
                                  availableCodes: availableIndicatorCodes,
                                  onPractise: startIndicatorDrill)
            }
            .navigationDestination(isPresented: $pushCalendar) {
                StudyDaysView(days: history, streak: dash.streak)
            }
            .navigationDestination(isPresented: $pushAchievements) { AchievementsView() }
            .navigationDestination(isPresented: $pushShop) { ShopView() }
            .navigationDestination(isPresented: $pushSettings) { SettingsView() }
        }
        .onAppear(perform: consumeIntents)
        .onChange(of: store.wantsShop) { _ in consumeIntents() }
        .onChange(of: store.wantsSettings) { _ in consumeIntents() }
        .onAppear(perform: reload)
        .fullScreenCover(item: $session) { payload in
            PracticeSessionView(payload: payload).environmentObject(store)
        }
    }

    private var hero: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 8) {
                HeroLabel("You").frame(maxWidth: .infinity, alignment: .leading)
                RoundButton(symbol: "wallet.pass", label: "Wallet",
                            ink: .white, fill: .white.opacity(0.16)) { store.showProfile = true }
                RoundButton(symbol: "gearshape", label: "Settings",
                            ink: .white, fill: .white.opacity(0.16)) { pushSettings = true }
            }

            TwoTone.hero(dash.totalQuestionsAnswered.formatted(),
                         dash.totalQuestionsAnswered == 1 ? "question" : "questions", size: 66)
                .padding(.top, 2)

            AdaptiveStack(horizontalSpacing: 6, verticalSpacing: 6) {
                BlueChip(text: "\(thisMonth.formatted()) in 4 weeks")
                if dash.streak.longest > 0 {
                    BlueChip(text: "Best streak \(dash.streak.longest) day\(dash.streak.longest == 1 ? "" : "s")",
                             symbol: "flame.fill")
                }
                AXGate { if !$0 { Spacer(minLength: 0) } }
            }
            .padding(.top, 8)

            ActivityBars(days: Array(history.suffix(28)))
                .padding(.top, 26)
        }
        .padding(.horizontal, 24)
        .padding(.top, 8)
        .blueHero(bottom: 26)
    }

    /// The days the bars below draw.
    private var thisMonth: Int { history.suffix(28).reduce(0) { $0 + $1.answered } }

    // MARK: Tiles

    private var indicatorTile: some View {
        Tile(title: "Indicators", symbol: "target", minHeight: 146) { pushIndicators = true } content: {
            VStack(alignment: .leading, spacing: 10) {
                TwoTone(value: "\(practisedIndicators)", unit: "/\(indicatorStats.count)", size: 34)
                Meter(value: indicatorStats.isEmpty ? 0
                      : Double(practisedIndicators) / Double(indicatorStats.count))
            }
        }
    }

    private var badgeTile: some View {
        let earned = achievements.filter(\.isUnlocked).count
        return Tile(title: "Badges", symbol: "rosette", minHeight: 146) { pushAchievements = true } content: {
            VStack(alignment: .leading, spacing: 10) {
                TwoTone(value: "\(earned)", unit: "/\(achievements.count)", size: 34)
                Meter(value: achievements.isEmpty ? 0 : Double(earned) / Double(achievements.count))
            }
        }
    }

    /// Flags first, then the push, so a page asked for from another tab slides
    /// in instead of being there already.
    private func consumeIntents() {
        if store.wantsShop {
            store.wantsShop = false
            DispatchQueue.main.async { pushShop = true }
        } else if store.wantsSettings {
            store.wantsSettings = false
            DispatchQueue.main.async { pushSettings = true }
        }
    }

    // MARK: Lists

    /// The three areas costing the most, then the way to the rest.
    private var marksRows: [PlainRow] {
        examAreas.filter(\.isJudged).prefix(3).map { stat in
            PlainRow(title: stat.area.name,
                     value: "\(Int((stat.accuracy * 100).rounded()))%",
                     detail: stat.detail) { practise(area: stat) }
        } + [PlainRow(title: "Every area on your exam", value: "") { pushMarks = true }]
    }

    /// The three topics answered worst, each one a tap from practising it.
    /// Two answers minimum: one wrong answer on a tag is not a weak topic, and
    /// weakest-first would put every single-question tag at the top.
    private var weakTopics: [PlainRow] {
        tagAccuracy
            .filter { $0.total >= 2 && $0.correct < $0.total }
            .sorted { Double($0.correct) / Double($0.total) < Double($1.correct) / Double($1.total) }
            .prefix(3)
            .map { item in
                PlainRow(title: item.tag.sentenceCased,
                         value: "\(Int((Double(item.correct) / Double(item.total) * 100).rounded()))%",
                         standing: Double(item.correct) / Double(item.total)) {
                    practise(topic: item.tag)
                }
            }
    }

    private var detailRows: [PlainRow] {
        [
            PlainRow(title: "Accuracy",
                     value: dash.totalQuestionsAnswered == 0
                         ? "" : "\(Int((dash.overallAccuracy * 100).rounded()))%",
                     symbol: "checkmark.circle") { pushAccuracy = true },
            PlainRow(title: "Calendar",
                     value: "\(dash.streak.current)-day streak",
                     symbol: "calendar") { pushCalendar = true },
            PlainRow(title: "Shop",
                     value: "\(store.settings.coins.formatted()) coins",
                     symbol: "bag") { pushShop = true }
        ]
    }

    private var practisedIndicators: Int {
        indicatorStats.filter { $0.timesAnswered > 0 || $0.roleplayCount > 0 }.count
    }

    // MARK: Starting practice

    private func practise(topic: String) {
        // Every cluster, because the figure beside the topic counts them all.
        var options = SessionOptions(mode: .topic, cluster: nil, count: 12)
        options.tags = [topic]
        start(options, title: topic.sentenceCased)
    }

    private func practise(area stat: ExamAreaStat) {
        var options = SessionOptions(mode: .topic, cluster: nil, count: 12)
        options.area = stat.area
        start(options, title: stat.area.name)
    }

    private func startIndicatorDrill(_ stat: IndicatorStat) {
        Haptics.tap()
        var options = SessionOptions(mode: .indicator, cluster: nil, count: 12)
        options.indicators = [stat.code]
        start(options, title: "PI \(stat.code)")
    }

    private func start(_ options: SessionOptions, title: String) {
        let built = store.sessions.build(options)
        guard !built.questions.isEmpty else { return }
        session = SessionPayload(session: built, title: title)
    }

    // MARK: Load

    private func reload() {
        store.refresh()
        indicatorStats = store.indicators.stats(cluster: store.settings.selectionCluster)
        // Distinct values, not a read of every question: this runs on each
        // switch to the tab, which rebuilds the screen.
        availableIndicatorCodes = store.bank.indicatorCodesInUse()
        tagAccuracy = store.sessions.accuracyByTag(cluster: nil)
        examAreas = store.sessions.examAreas(track: store.settings.track)
        history = store.streaks.history(days: 365, goal: store.settings.dailyGoal)
        achievements = store.achievements.statuses()
    }
}

// MARK: - Calendar

/// The month calendar and the streak it draws.
struct StudyDaysView: View {
    let days: [DailyProgressSnapshot]
    let streak: StreakState

    var body: some View {
        ScrollView {
            VStack(spacing: Metrics.tileGap) {
                VStack(alignment: .leading, spacing: 4) {
                    HeroLabel("Calendar")
                    TwoTone.hero("\(streak.current)", "day streak")
                    AdaptiveStack(horizontalSpacing: 6, verticalSpacing: 6) {
                        BlueChip(text: "Best streak \(streak.longest) day\(streak.longest == 1 ? "" : "s")",
                                 symbol: "flame.fill")
                        BlueChip(text: streak.freezes == 0 ? "No freezes"
                                 : "\(streak.freezes) freeze\(streak.freezes == 1 ? "" : "s") ready",
                                 symbol: "snowflake")
                    }
                    .padding(.top, 6)
                }
                .padding(.horizontal, 24)
                .padding(.top, pinnedBarHeight)
                .blueHero(bottom: 26)

                StudyCalendar(days: days, streak: streak)
                    .appCard()
                    .padding(.horizontal, Metrics.tileGap)

                PageNote("A freeze is used by itself when you miss a day, so your streak carries on. You start with one and earn another every \(StreakRules.daysPerFreeze) days in a row. You can hold \(StreakRules.maxFreezes).")
                    .padding(.horizontal, Metrics.tileGap)
            }
            .padding(.bottom, 30)
        }
        .appCanvas()
        .pinnedBar()
    }
}

// MARK: - Accuracy

/// Where answers go wrong, by cluster and topic, then exam scores and study
/// advice from the on-device model where there is one.
struct AccuracyView: View {
    @EnvironmentObject private var store: AppStore

    @State private var clusterAccuracy: [DECACluster: (correct: Int, total: Int)] = [:]
    @State private var tagAccuracy: [(tag: String, correct: Int, total: Int)] = []
    @State private var mockSummaries: [MockExamSummary] = []
    @State private var aiAdvice: String?
    @State private var loadingAdvice = false
    /// True while a finished answer is waiting to be shown (`AIAnswerReveal`).
    @State private var holdingAdvice = false
    /// The last request came back with nothing. Without it the old advice
    /// vanished and the button returned to rest, which read as a dead tap.
    @State private var adviceFailed = false

    private var dash: DashboardState { store.dashboard }
    private var hasAccuracy: Bool { !clusterRows.isEmpty || !topicRows.isEmpty }

    var body: some View {
        ScrollView {
            VStack(spacing: Metrics.tileGap) {
                hero

                VStack(spacing: Metrics.tileGap) {
                    if !hasAccuracy && mockSummaries.isEmpty {
                        EmptyStateView(systemImage: "chart.bar",
                                       title: "Nothing to show yet",
                                       message: "Answer some questions and your accuracy by cluster and topic appears here.")
                            .appCard()
                    } else {
                        if store.ai.isUsable { adviceBlock }
                        if !clusterRows.isEmpty { scores("By cluster", clusterRows) }
                        if !topicRows.isEmpty { scores("By topic", topicRows) }
                        if !mockSummaries.isEmpty { examScoreCard }
                    }
                }
                .padding(.horizontal, Metrics.tileGap)
            }
            .padding(.bottom, 30)
        }
        .appCanvas()
        .pinnedBar()
        .onAppear {
            clusterAccuracy = store.sessions.accuracyByCluster()
            tagAccuracy = store.sessions.accuracyByTag(cluster: nil)
            mockSummaries = store.mocks.summaries()
            store.ai.prewarm(loadingCoach: false)
        }
    }

    private var hero: some View {
        VStack(alignment: .leading, spacing: 4) {
            HeroLabel("Accuracy")
            if dash.totalQuestionsAnswered == 0 {
                TwoTone.hero("No answers", size: 48)
            } else {
                TwoTone.hero("\(Int((dash.overallAccuracy * 100).rounded()))", "%")
                BlueChip(text: "\(dash.totalQuestionsAnswered.formatted()) question\(dash.totalQuestionsAnswered == 1 ? "" : "s") answered")
                    .padding(.top, 6)
            }
        }
        .padding(.horizontal, 24)
        .padding(.top, pinnedBarHeight)
        .blueHero(bottom: 26)
    }

    /// Generates local study advice and displays the latest response.
    private var adviceBlock: some View {
        VStack(alignment: .leading, spacing: Metrics.tileGap) {
            // `holdingAdvice` is kept but is never true now: the reveal no
            // longer waits for the matrix, so the button returns to rest the
            // frame the advice lands, which is the frame it starts flowing
            // out of it.
            PrimaryButton(title: aiAdvice == nil || loadingAdvice ? "Get study advice" : "Get new advice",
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
                    AIProse(aiAdvice ?? "", isTitled: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .appCard()
                } waiting: {
                    // Not a heading and not a repeat of the button: a local
                    // model can take several seconds on an older phone, and
                    // this is the only place that says why the wait is
                    // happening.
                    PageNote("Running on your device. This can take a moment.")
                }
            } else if adviceFailed {
                // Same shape as the other AI sites' failure line. The button
                // above is the retry, so there is no second one here.
                PageNote("Study advice couldn't run this time. Try again in a moment.")
            }
        }
        // Button and advice measured in one space, so the liquid knows where
        // the button is.
        .aiRevealSpace()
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
                                                  accuracy: dash.overallAccuracy) { aiAdvice = $0 }
            loadingAdvice = false
            adviceFailed = aiAdvice == nil
            if aiAdvice != nil { Haptics.tap() }
        }
    }

    private func scores(_ title: String, _ rows: [AccuracyRow]) -> some View {
        PageSection(title: title, note: "Weakest first") {
            ForEach(Array(rows.enumerated()), id: \.element.id) { index, row in
                if index > 0 { RowLine() }
                ScoreRow(title: row.label, correct: row.correct, total: row.total)
            }
        }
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
            .map { AccuracyRow(id: $0.tag, label: $0.tag.sentenceCased,
                               correct: $0.correct, total: $0.total) }
            .sorted { $0.value < $1.value }
            .prefix(6)
            .map { $0 }
    }

    private var examScoreCard: some View {
        PageSection(title: "Cluster exams",
                    note: "\(mockSummaries.count) attempt\(mockSummaries.count == 1 ? "" : "s")") {
            ScoreTrendChart(summaries: mockSummaries.reversed(), showsTitle: false)
                .padding(.vertical, 12)
        }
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

    private var practised: Int {
        stats.filter { $0.timesAnswered > 0 || $0.roleplayCount > 0 }.count
    }

    var body: some View {
        ScrollView {
            VStack(spacing: Metrics.tileGap) {
                VStack(alignment: .leading, spacing: 4) {
                    HeroLabel("Indicators practised")
                    TwoTone.hero("\(practised)", "/\(stats.count)")
                    HeroChoice(title: "Order", selection: $weakestFirst, options: [true, false]) {
                        $0 ? "Weakest first" : "Strongest first"
                    }
                    .padding(.horizontal, -8)
                    .padding(.top, 14)
                }
                .padding(.horizontal, 24)
                .padding(.top, pinnedBarHeight)
                .blueHero()

                PageSection {
                    // Lazy: a combined track lists all 113.
                    LazyVStack(spacing: 0) {
                        ForEach(Array(ordered.enumerated()), id: \.element.id) { index, stat in
                            if index > 0 { RowLine() }
                            row(stat)
                        }
                    }
                }
                .padding(.horizontal, Metrics.tileGap)
            }
            .padding(.bottom, 30)
        }
        .appCanvas()
        .pinnedBar()
    }

    private func row(_ stat: IndicatorStat) -> some View {
        let available = availableCodes.contains(stat.code)
        return Button {
            onPractise(stat)
        } label: {
            PerformanceIndicatorBar(code: stat.code,
                                    text: stat.text,
                                    value: stat.masteryScore,
                                    detail: detail(for: stat),
                                    valueLabel: "mastery")
                .opacity(available ? 1 : 0.5)
                .padding(.vertical, 14)
                .contentShape(Rectangle())
        }
        .buttonStyle(PressableButtonStyle(scale: 0.99, haptic: false))
        .disabled(!available)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(stat.code), \(stat.text), \(Int((stat.masteryScore * 100).rounded())) percent mastery")
        .accessibilityHint(available ? "Practise this indicator" : "No questions available for this indicator")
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

    private var earned: Int { statuses.filter(\.isUnlocked).count }

    var body: some View {
        ScrollView {
            VStack(spacing: Metrics.tileGap) {
                VStack(alignment: .leading, spacing: 4) {
                    HeroLabel("Badges earned")
                    TwoTone.hero("\(earned)", "/\(statuses.count)")
                    SegmentBar(total: max(1, statuses.count), done: earned)
                        .padding(.top, 14)
                    if earned > 0 {
                        Text("Tap an earned badge to see it again.")
                            .font(.appFootnote)
                            .foregroundStyle(.white)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.top, 14)
                    }
                }
                .padding(.horizontal, 24)
                .padding(.top, pinnedBarHeight)
                .blueHero(bottom: 26)

                VStack(spacing: Metrics.tileGap) {
                    ForEach(AchievementTier.allCases) { tier in
                        let items = statuses.filter { $0.definition.tier == tier }
                        if !items.isEmpty { section(tier: tier, items: items) }
                    }
                }
                .padding(.horizontal, Metrics.tileGap)
            }
            .padding(.bottom, 30)
        }
        .appCanvas()
        .pinnedBar()
        .onAppear { statuses = store.achievements.statuses() }
    }

    /// One card per tier, easiest first, earned rows at the top of each.
    private func section(tier: AchievementTier, items: [AchievementStatus]) -> some View {
        let earned = items.filter(\.isUnlocked)
        let ordered = earned + items.filter { !$0.isUnlocked }
        return PageSection(title: tier.title, note: "\(earned.count) of \(items.count)") {
            ForEach(Array(ordered.enumerated()), id: \.element.id) { index, status in
                if index > 0 { RowLine() }
                if status.isUnlocked {
                    // A plain button, not a `TiltCard`: the tilt takes a
                    // resting finger before the scroll can (§8.72).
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

    private func row(_ status: AchievementStatus) -> some View {
        HStack(spacing: 14) {
            AchievementBadge(status: status, size: 44, showsTitle: false)
            VStack(alignment: .leading, spacing: 3) {
                Text(status.definition.title)
                    .font(.appBodyMedium)
                    .foregroundStyle(status.isUnlocked ? Palette.textPrimary : Palette.textSecondary)
                Text(status.definition.detail)
                    .font(.appFootnote)
                    .foregroundStyle(Palette.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                // Each badge pays its own amount, so a locked row says what it
                // will pay. An earned one may have paid something else (1.0
                // paid 25 for every badge, the unlock code pays nothing).
                if let date = status.unlockedAt {
                    Text("Earned \(date.formatted(date: .abbreviated, time: .omitted))")
                        .font(.appCaption)
                        .foregroundStyle(Palette.textSecondary)
                } else {
                    Text("Pays \(CoinRate.achievement(status.definition).formatted()) coins")
                        .font(.appCaption)
                        .foregroundStyle(Palette.textSecondary)
                }
            }
            .multilineTextAlignment(.leading)
            .frame(maxWidth: .infinity, alignment: .leading)
            if status.isUnlocked {
                Image(systemName: "play.circle")
                    .font(.system(size: 18, weight: .medium))
                    .foregroundStyle(Palette.textSecondary)
                    .decorative()
            }
        }
        .padding(.vertical, 13)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityHint(status.isUnlocked ? "Replays the unlock animation" : "")
    }
}
