//
//  ProgressDashboardView.swift
//  LCVI DECA Study App
//
//  Progress: what you have done on one card, what to work on in one list, and
//  the detail behind each figure a tap away.
//

import SwiftUI

/// Gaps on the screens Progress opens, which are lists of cards. Wider than
/// `Metrics` because the largest gap inside one of these cards is also 14, and
/// at the shared 14 between cards nothing grouped.
private enum ProgressGap {
    static let peer: CGFloat = 20
    static let section: CGFloat = 44
}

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

    @State private var pushAccuracy = false
    @State private var pushIndicators = false
    @State private var pushCalendar = false
    @State private var pushAchievements = false

    private var dash: DashboardState { store.dashboard }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 0) {
                    topRow
                        .padding(.horizontal, 8)
                        .appearIn(0)
                    ScreenHeader("Progress")
                        .padding(.horizontal, 8)
                        .padding(.top, 22)
                        .padding(.bottom, 14)
                        .appearIn(1)

                    ActivityCard(total: dash.totalQuestionsAnswered, days: Array(history.suffix(28)))
                        .padding(.bottom, 4)
                        .appearIn(2)

                    if !weakTopics.isEmpty {
                        PlainList(heading: "Weakest topics", rows: weakTopics)
                            .padding(.bottom, 4)
                            .appearIn(3)
                    }

                    PlainList(rows: detailRows)
                        .appearIn(4)
                }
                .scrollOffsetProbe()
                .padding(.horizontal, 12)
                .padding(.top, 4)
                .padding(.bottom, 24)
            }
            .reportsScrollOffset()
            .appCanvas()
            .rootScreenChrome()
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
        }
        .onAppear(perform: reload)
        .fullScreenCover(item: $session) { payload in
            PracticeSessionView(payload: payload).environmentObject(store)
        }
    }

    private var topRow: some View {
        HStack {
            BrandLetter()
            Spacer(minLength: 0)
            RoundButton(symbol: "wallet.pass", label: "Wallet") { store.showProfile = true }
        }
    }

    // MARK: Lists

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
                         value: "\(Int((Double(item.correct) / Double(item.total) * 100).rounded()))%") {
                    practise(topic: item.tag)
                }
            }
    }

    private var detailRows: [PlainRow] {
        [
            PlainRow(title: "Accuracy",
                     value: dash.totalQuestionsAnswered == 0
                         ? "" : "\(Int((dash.overallAccuracy * 100).rounded()))%") { pushAccuracy = true },
            PlainRow(title: "Indicators", value: "\(practisedIndicators) practised") { pushIndicators = true },
            PlainRow(title: "Calendar",
                     value: "\(dash.streak.current)-day streak") { pushCalendar = true },
            PlainRow(title: "Achievements",
                     value: "\(achievements.filter(\.isUnlocked).count) of \(achievements.count)") { pushAchievements = true }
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
        history = store.streaks.history(days: 365, goal: store.settings.dailyGoal)
        achievements = store.achievements.statuses()
    }
}

private extension String {
    /// "break-even" to "Break-even", and "CRM" left alone. `capitalized` would
    /// give "Crm".
    var sentenceCased: String { prefix(1).uppercased() + dropFirst() }
}

// MARK: - Calendar

/// The month calendar and the streak it draws.
struct StudyDaysView: View {
    let days: [DailyProgressSnapshot]
    let streak: StreakState

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: ProgressGap.peer) {
                Text(caption)
                    .font(.appCallout)
                    .foregroundStyle(Palette.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                StudyCalendar(days: days, streak: streak)
            }
            .padding(.horizontal, Metrics.gutter)
            .padding(.vertical, 14)
        }
        .appCanvas()
        .navigationTitle("Calendar")
        .toolbar(.visible, for: .navigationBar)
        .navigationBarTitleDisplayMode(.inline)
    }

    private var caption: String {
        let run = streak.current == 0 ? "No streak running." : "\(streak.current)-day streak."
        return streak.longest > streak.current ? "\(run) Your best is \(streak.longest) days." : run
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
            VStack(alignment: .leading, spacing: ProgressGap.peer) {
                if !hasAccuracy && mockSummaries.isEmpty {
                    EmptyStateView(systemImage: "chart.bar",
                                   title: "Nothing to show yet",
                                   message: "Answer some questions and your accuracy by cluster and topic appears here.")
                        .appCard()
                } else {
                    if store.ai.isUsable { adviceBlock }
                    if hasAccuracy { weakAreasCard }
                    if !mockSummaries.isEmpty { examScoreCard }
                }
            }
            .padding(.horizontal, Metrics.gutter)
            .padding(.vertical, 14)
        }
        .appCanvas()
        .navigationTitle("Accuracy")
        .toolbar(.visible, for: .navigationBar)
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            clusterAccuracy = store.sessions.accuracyByCluster()
            tagAccuracy = store.sessions.accuracyByTag(cluster: nil)
            mockSummaries = store.mocks.summaries()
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

    /// Weakest cluster and topic rows, sorted by accuracy.
    private var weakAreasCard: some View {
        VStack(alignment: .leading, spacing: Metrics.headerGap) {
            CardHeading(title: "Weakest areas")

            VStack(alignment: .leading, spacing: 14) {
                if !clusterAccuracy.isEmpty {
                    accuracyGroupRows(title: "By cluster", rows: clusterRows)
                }
                if !topicRows.isEmpty {
                    if !clusterAccuracy.isEmpty { hairline }
                    accuracyGroupRows(title: "By topic", rows: topicRows)
                }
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

    private var hairline: some View {
        Rectangle()
            .fill(Palette.stroke)
            .frame(height: 1)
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
