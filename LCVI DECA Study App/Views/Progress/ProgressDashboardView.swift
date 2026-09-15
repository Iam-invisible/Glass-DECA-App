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

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: Metrics.sectionSpacing) {
                    CenteredHeader("Progress").appearIn(0)
                    profileBlock.appearIn(0)
                    statStrip.appearIn(1)
                    focusSection.appearIn(1)
                    weekSection.appearIn(2)
                    if !clusterAccuracy.isEmpty { clusterSection.appearIn(3) }
                    indicatorSection.appearIn(4)
                    if !tagAccuracy.isEmpty { topicSection.appearIn(5) }
                    if !mockSummaries.isEmpty { mockSection.appearIn(6) }
                    if store.ai.isUsable { adviceSection.appearIn(7) }
                    achievementSection.appearIn(8)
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

    // MARK: The profile block

    /// The reference's profile head, with the event standing in for the person:
    /// a square mark, the name, one grey line, the figure in the accent, then a
    /// black pill.
    ///
    /// The ring that used to open this screen is gone. It stated today's count
    /// twice — once around the ring and once inside it — where `GoalLine` says
    /// it in one line, and the space it cost is what lets the stat strip and
    /// the focus chips sit above the fold.
    private var profileBlock: some View {
        VStack(spacing: 14) {
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(Palette.cardSunken)
                .frame(width: 104, height: 104)
                .overlay {
                    Image(systemName: store.settings.cluster.symbol)
                        .font(.system(size: 42, weight: .regular))
                        .foregroundStyle(Palette.textPrimary.opacity(0.88))
                }

            VStack(spacing: 6) {
                Text(profileName)
                    .font(.appTitle)
                    .foregroundStyle(Palette.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)

                Text(standingLine)
                    .font(.appCallout)
                    .foregroundStyle(Palette.textSecondary)
                    .multilineTextAlignment(.center)

                GoalLine(systemImage: dash.today.goalMet ? "checkmark.seal.fill" : "bolt.fill",
                         value: min(dash.today.answered, dash.today.goal),
                         target: dash.today.goal,
                         unit: "today")
                    .padding(.top, 2)
            }

            PrimaryButton(title: "Practise now", systemImage: "play.fill") {
                startDailyPractice()
            }
            .frame(maxWidth: 260)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .contain)
    }

    /// The event code if one is chosen, because that is what a student says out
    /// loud; the cluster otherwise, which reads as plainly not a code.
    private var profileName: String {
        store.settings.eventCode.isEmpty
            ? store.settings.cluster.shortName
            : store.settings.eventCode
    }

    /// One plain line about where things stand. No poetry — it names a fact and
    /// stops, and it never congratulates a student who has not done anything.
    private var standingLine: String {
        if dash.totalQuestionsAnswered == 0 { return "Nothing answered yet." }
        let streak = dash.streak.current
        if streak >= 2 { return "\(streak) days running." }
        let pct = Int((dash.overallAccuracy * 100).rounded())
        return "\(pct)% correct across \(dash.totalQuestionsAnswered) questions."
    }

    private func startDailyPractice() {
        let remaining = dash.today.goalMet ? store.settings.dailyGoal : max(1, dash.today.remaining)
        let built = store.sessions.build(.daily(cluster: store.settings.cluster, count: remaining))
        guard !built.questions.isEmpty else { return }
        session = SessionPayload(session: built)
    }

    // MARK: Stats

    /// Three figures, split by hairlines. The six two-up `StatCard`s this
    /// replaces were the same information at four times the height, and three
    /// of them — review due, mastered, roleplays — are counts a student goes
    /// looking for rather than glances at. They still exist, on the screens
    /// that own them.
    private var statStrip: some View {
        StatStrip(items: [
            .init(label: "Answered", value: "\(dash.totalQuestionsAnswered)"),
            .init(label: "Accuracy", value: "\(Int((dash.overallAccuracy * 100).rounded()))%"),
            .init(label: "Streak", value: "\(dash.streak.current)")
        ])
    }

    // MARK: Focus

    /// The reference's "Interests" row, carrying the indicators this student is
    /// weakest at. A chip is a real route: tapping one drills that indicator.
    @ViewBuilder
    private var focusSection: some View {
        let focus = Array(suggested.prefix(5))
        if !focus.isEmpty {
            VStack(alignment: .leading, spacing: Metrics.headerGap) {
                SectionHeader(title: "Focus areas")
                FlowRow(spacing: 8) {
                    ForEach(focus) { stat in
                        IconChip(label: stat.code, systemImage: "target") {
                            startIndicatorDrill(stat)
                        }
                    }
                }
            }
        }
    }

    // MARK: Week

    private var weekSection: some View {
        VStack(alignment: .leading, spacing: Metrics.headerGap) {
            SectionHeader(title: "Last 7 days")
            HStack(alignment: .bottom, spacing: 7) {
                ForEach(weekHistory, id: \.dayKey) { day in
                    VStack(spacing: 6) {
                        GeometryReader { geo in
                            VStack {
                                Spacer(minLength: 0)
                                RoundedRectangle(cornerRadius: 5, style: .continuous)
                                    .fill(day.goalMet ? Palette.success
                                          : (day.answered > 0 ? Palette.emphasis : Palette.cardSunken))
                                    .frame(height: max(6, geo.size.height * barFraction(day)))
                            }
                        }
                        .frame(height: 66)
                        Text(weekdayLabel(day.dayKey))
                            .font(.appSans(10, weight: .medium))
                            .foregroundStyle(Palette.textTertiary)
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("\(weekdayLabel(day.dayKey)): \(day.answered) questions")
                }
            }
            // The bars are their own shape against the canvas; a panel behind
            // them was a second rectangle around seven rectangles.
            .padding(.vertical, 6)
        }
    }

    private func barFraction(_ day: DailyProgressSnapshot) -> Double {
        let peak = max(1, weekHistory.map(\.answered).max() ?? 1, day.goal)
        return min(1, Double(day.answered) / Double(peak))
    }

    private func weekdayLabel(_ dayKey: String) -> String {
        guard let date = DayKey.date(from: dayKey) else { return "" }
        let formatter = DateFormatter()
        formatter.dateFormat = "EEEEE"
        return formatter.string(from: date)
    }

    // MARK: Clusters

    private var clusterSection: some View {
        VStack(alignment: .leading, spacing: Metrics.headerGap) {
            SectionHeader(title: "Accuracy by cluster")
            VStack(spacing: 13) {
                ForEach(DECACluster.allCases.filter { clusterAccuracy[$0] != nil }) { cluster in
                    let entry = clusterAccuracy[cluster]!
                    LabeledBar(label: cluster.shortName,
                               value: entry.total == 0 ? 0 : Double(entry.correct) / Double(entry.total),
                               caption: "\(entry.correct)/\(entry.total)",
                               tint: cluster.tint)
                }
            }
            .appCard()
        }
    }

    private func startIndicatorDrill(_ stat: IndicatorStat) {
        Haptics.tap()
        var options = SessionOptions(mode: .indicator, cluster: nil, count: 12)
        options.indicators = [stat.code]
        let built = store.sessions.build(options)
        guard !built.questions.isEmpty else { return }
        session = SessionPayload(session: built, title: "PI \(stat.code)")
    }

    // MARK: Indicators

    private var indicatorSection: some View {
        VStack(alignment: .leading, spacing: Metrics.headerGap) {
            SectionHeader(title: "Performance indicators",
                          subtitle: "\(store.settings.cluster.shortName) · tap one to practise it",
                          actionTitle: showAllIndicators ? "Show less" : "Show all") {
                withAnimation(Motion.snappy) { showAllIndicators.toggle() }
            }

            if indicatorStats.isEmpty {
                EmptyStateView(systemImage: "target",
                               title: "No indicator data yet",
                               message: "Answer questions tagged with performance indicators to see mastery here.")
                    .appCard()
            } else {
                VStack(spacing: 14) {
                    ForEach(displayedIndicators) { stat in
                        indicatorRow(stat)
                    }
                }
                .appCard()

                if !suggested.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        Label("Study these next", systemImage: "arrow.right.circle")
                            .font(.appCaptionBold)
                            .foregroundStyle(Palette.accent)
                        ForEach(suggested) { stat in
                            HStack(alignment: .top, spacing: 8) {
                                Text(stat.code)
                                    .font(.appCaptionBold)
                                    .foregroundStyle(Palette.accent)
                                    .frame(width: 52, alignment: .leading)
                                Text(stat.text)
                                    .font(.appFootnote)
                                    .foregroundStyle(Palette.textPrimary)
                                    .fixedSize(horizontal: false, vertical: true)
                                Spacer(minLength: 0)
                            }
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .appCard()
                }
            }
        }
    }

    /// One indicator, and the only thing the PI heatmap did that this list did
    /// not: tapping builds a 12-question drill on that code.
    ///
    /// The heatmap was a second rendering of the same 53 stats — same mastery
    /// score, same band — differing only in that it was a grid and it was
    /// tappable. Its roleplay marker is already in `detail(for:)` as a count,
    /// so folding the tap in here left nothing behind worth a section.
    ///
    /// A code with no questions in the bank dims and stops responding rather
    /// than opening an empty session; that gating came from the heatmap too.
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

    private var displayedIndicators: [IndicatorStat] {
        let practiced = indicatorStats.filter { $0.timesAnswered > 0 || $0.roleplayCount > 0 }
        let sorted = practiced.sorted { $0.masteryScore > $1.masteryScore }
        if showAllIndicators { return indicatorStats.sorted { $0.masteryScore > $1.masteryScore } }
        return Array(sorted.prefix(5))
    }

    private func detail(for stat: IndicatorStat) -> String {
        if stat.timesAnswered == 0 && stat.roleplayCount == 0 { return "Not practised yet" }
        var parts = ["\(stat.timesCorrect)/\(stat.timesAnswered) correct"]
        if stat.roleplayCount > 0 {
            parts.append("\(stat.roleplayCount) roleplay\(stat.roleplayCount == 1 ? "" : "s")")
        }
        parts.append(stat.band.title)
        return parts.joined(separator: " · ")
    }

    // MARK: Topics

    private var topicSection: some View {
        VStack(alignment: .leading, spacing: Metrics.headerGap) {
            SectionHeader(title: "Accuracy by topic")
            VStack(spacing: 13) {
                ForEach(tagAccuracy.prefix(6), id: \.tag) { row in
                    LabeledBar(label: row.tag.capitalized,
                               value: row.total == 0 ? 0 : Double(row.correct) / Double(row.total),
                               caption: "\(row.correct)/\(row.total)",
                               tint: barTint(row.total == 0 ? 0 : Double(row.correct) / Double(row.total)))
                }
            }
            .appCard()
        }
    }

    private func barTint(_ value: Double) -> Color {
        switch value {
        case 0.85...:    return Palette.success
        case 0.6..<0.85: return Palette.accent
        default:         return Palette.danger
        }
    }

    // MARK: Mock exams

    private var mockSection: some View {
        VStack(alignment: .leading, spacing: Metrics.headerGap) {
            SectionHeader(title: "Mock exam scores",
                          subtitle: "\(mockSummaries.count) attempt\(mockSummaries.count == 1 ? "" : "s")")
            ScoreTrendChart(summaries: mockSummaries.reversed())
                .appCard()
        }
    }

    // MARK: AI advice

    private var adviceSection: some View {
        VStack(alignment: .leading, spacing: Metrics.headerGap) {
            SectionHeader(title: "Study advice")
            // No "On-device coaching" caption above this any more. It was a
            // sparkle glyph in accent type sitting directly over a button that
            // is also a sparkle glyph in accent type, so the card offered two
            // things that looked equally tappable and only one was. Where the
            // work happens is worth saying once, and the line under the button
            // says it — it is not worth a heading that competes with the only
            // control on the card.
            VStack(alignment: .leading, spacing: 10) {
                if let aiAdvice {
                    Text(aiAdvice)
                        .font(.appCallout)
                        .foregroundStyle(Palette.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                } else if loadingAdvice {
                    VStack(alignment: .leading, spacing: 6) {
                        Label("Reading your weak areas…", systemImage: "sparkles")
                            .font(.appFootnote.weight(.semibold))
                            .foregroundStyle(Palette.accent)
                            // The light crosses the line it is talking about,
                            // which a spinner beside it could not do. A local
                            // model can take several seconds on an older phone
                            // and the only thing worse than a wait is a wait
                            // that looks like nothing is happening.
                            .shimmering(true)

                        Text("This runs on your device, so it can take a moment.")
                            .font(.appCaption)
                            .foregroundStyle(Palette.textTertiary)
                    }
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
            .frame(maxWidth: .infinity, alignment: .leading)
            .appCard()
        }
    }

    private func requestAdvice() {
        guard store.ai.isUsable, !loadingAdvice else { return }
        loadingAdvice = true
        let weak = store.indicators.weakest(cluster: store.settings.cluster, limit: 3)
        let weakTopics = tagAccuracy
            .filter { $0.total >= 2 && Double($0.correct) / Double($0.total) < 0.7 }
            .prefix(3)
            .map(\.tag)
        Task { @MainActor in
            aiAdvice = await store.ai.studyAdvice(cluster: store.settings.cluster,
                                                  weakIndicators: weak,
                                                  weakTopics: Array(weakTopics),
                                                  accuracy: dash.overallAccuracy)
            loadingAdvice = false
            if aiAdvice != nil { Haptics.tap() }
        }
    }

    // MARK: Achievements

    private var achievementSection: some View {
        VStack(alignment: .leading, spacing: Metrics.headerGap) {
            SectionHeader(title: "Achievements",
                          subtitle: "\(achievements.filter(\.isUnlocked).count) of \(achievements.count) unlocked")
            NavigationLink {
                AchievementsView()
            } label: {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 4),
                          spacing: 14) {
                    ForEach(achievements.prefix(8)) { status in
                        AchievementBadge(status: status, size: 54, showsTitle: false)
                    }
                }
                .appCard()
            }
            .buttonStyle(PressableButtonStyle(scale: 0.99, haptic: false))
        }
    }

    // MARK: Load

    private func reload() {
        store.refresh()
        indicatorStats = store.indicators.stats(cluster: store.settings.cluster)
        suggested = store.indicators.suggested(cluster: store.settings.cluster, limit: 3)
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
