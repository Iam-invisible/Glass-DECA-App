//
//  StudyView.swift
//  LCVI DECA Study App
//
//  Main study screen. It launches practice, exams, roleplays and the library,
//  and handles app-level navigation from widgets and summaries.
//

import SwiftUI

struct StudyView: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.glassReduceMotion) private var reduceMotion

    @State private var session: SessionPayload?
    @State private var showingCramSetup = false
    @State private var showingQuickThink = false
    @State private var pushMistakes = false
    @State private var pushMock = false
    @State private var pushRoleplay = false
    @State private var pushLibrary = false
    @State private var pushPrepared = false
    @State private var pushReview = false
    @State private var pushDate = false
    @State private var pushPlan = false
    /// Topics answered worst first, for the deck.
    @State private var topics: [(name: String, value: Double)] = []
    @State private var examScores: [Double] = []
    /// Every day up to the competition, today first. Empty without a date.
    @State private var plan: [PlanDay] = []
    @State private var isPlanDone = false
    /// The exam area costing the most marks.
    @State private var costliest: ExamAreaStat?
    /// An exam left part way through.
    @State private var examDraft: ExamDraft?
    @State private var week: [DailyProgressSnapshot] = []
    /// The count to show while a session covers the page, so it rises once
    /// the student is looking. Nil follows the truth.
    @State private var heldAnswered: Int?
    /// The streak shown beside it, held for the same reason.
    @State private var heldStreak: Int?
    @State private var covered = false
    @State private var countRun = 0
    @State private var showingClusterQuiz = false

    private var dash: DashboardState { store.dashboard }
    /// What the student is preparing for, used for display.
    private var track: StudyTrack { store.settings.track }
    /// Content filter. Nil keeps every cluster in a combined exam.
    private var selectionCluster: DECACluster? { store.settings.selectionCluster }

    var body: some View {
        NavigationStack {
            ScrollViewReader { scroller in
            ScrollView {
                VStack(spacing: Metrics.tileGap) {
                    hero

                    if store.settings.competitionHasPassed {
                        CompetitionResultCard(stage: store.settings.competitionStage,
                                              onAdvance: { endCompetition(advanced: true) },
                                              onFinish: { endCompetition(advanced: false) })
                            .padding(.horizontal, Metrics.tileGap)
                            .appearIn(1)
                    }

                    if track == .undecided {
                        // Choosing a cluster is the one setup step still open.
                        QuizEntryCard(detail: "Answer 8 short questions to see your top 3 clusters. Until you choose, practice mixes all six.") {
                            showingClusterQuiz = true
                        }
                        .padding(.horizontal, Metrics.tileGap)
                        .appearIn(1)
                        .guideAnchor(.clusterQuiz)
                        .id(GuideTarget.clusterQuiz)
                    }

                    TilePair {
                        dateTile
                        examTile
                    }
                    .padding(.horizontal, Metrics.tileGap)
                    .appearIn(2)

                    if let day = plan.first {
                        PlanTodayCard(day: day, area: costliest, isDone: isPlanDone,
                                      onStart: { start(day.task) }, onOpen: { pushPlan = true })
                            .padding(.horizontal, Metrics.tileGap)
                            .appearIn(3)
                    }

                    PlainList(rows: rows)
                        .padding(.horizontal, Metrics.tileGap)
                        .appearIn(3)
                        .guideAnchor(.waysToStudy)
                        .id(GuideTarget.waysToStudy)

                    footerNote.appearIn(4)
                        .padding(.horizontal, 24)
                        .padding(.top, 18)
                }
                .scrollOffsetProbe()
                .padding(.bottom, 24)
            }
            .reportsScrollOffset()
            .appCanvas()
            .rootScreenChrome()
            .navigationDestination(isPresented: $pushMistakes) { MistakeNotebookView() }
            .navigationDestination(isPresented: $pushMock)     { MockExamsView() }
            .navigationDestination(isPresented: $pushRoleplay) { RoleplayView() }
            .navigationDestination(isPresented: $pushLibrary)  { LibraryView() }
            .navigationDestination(isPresented: $pushPrepared) {
                if let guide = preparedGuide { PreparedEventView(guide: guide) }
            }
            .navigationDestination(isPresented: $pushDate)     { CompetitionDateView() }
            .navigationDestination(isPresented: $pushPlan) {
                StudyPlanView(days: plan, stage: store.settings.competitionStage)
            }
            .navigationDestination(isPresented: $pushReview) {
                ReviewView(startDue: startReviewDue, startBookmarks: startBookmarked)
            }
            // When the tour moves to a stop, bring it on screen first. The
            // anchors are live, so the spotlight follows the scroll.
            .onChange(of: store.guideFocus) { focus in
                guard let focus, focus != .tabBar else { return }
                withAnimation(reduceMotion ? nil : Motion.gentle) {
                    scroller.scrollTo(focus, anchor: .center)
                }
            }
            }
        }
        .fullScreenCover(item: $session) { payload in
            PracticeSessionView(payload: payload)
                .environmentObject(store)
        }
        .sheet(isPresented: $showingCramSetup) {
            ExamCramSetupView { payload in
                showingCramSetup = false
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { session = payload }
            }
            .environmentObject(store)
        }
        .fullScreenCover(isPresented: $showingQuickThink) {
            QuickThinkView().environmentObject(store)
        }
        .fullScreenCover(isPresented: $showingClusterQuiz) {
            ClusterQuizView(flow: .clusterOnly) { cluster, event in
                store.applyClusterQuiz(cluster: cluster, event: event)
            }
        }
        .onChange(of: store.pendingDeepLink) { _ in consumeDeepLink() }
        .onChange(of: store.wantsMistakeNotebook) { _ in consumeIntents() }
        .onChange(of: store.wantsMockExam) { _ in consumeIntents() }
        // A link that arrived before this tab existed (cold launch, or straight
        // out of onboarding) is still waiting here.
        .onAppear {
            consumeDeepLink()
            consumeIntents()
            #if DEBUG
            consumePreviewQuestion()
            #endif
            acknowledgeStreak()
            load()
        }
        .onChange(of: store.pendingStreakCelebration) { _ in acknowledgeStreak() }
        // The plan is for a day, and the app may still be open the next one.
        .onChange(of: dash.today.dayKey) { _ in load() }
        // The dates can be changed from inside the plan, which stays open.
        .onChange(of: store.settings.milestones) { _ in load() }
        #if DEBUG
        .onChange(of: store.previewQuestionKey) { _ in consumePreviewQuestion() }
        #endif
    }

    // MARK: - Header and the day

    private var hero: some View {
        VStack(alignment: .leading, spacing: 0) {
            AdaptiveStack(horizontalSpacing: 8, verticalSpacing: 8) {
                HeroLabel(title)
                    .frame(maxWidth: .infinity, alignment: .leading)
                streak
                coins
            }
            .frame(minHeight: 46)

            CountingFigure(value: Double(heldAnswered ?? today.answered), unit: "/\(today.goal)")
                .padding(.top, 2)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(spokenDay)

            Group {
                if dash.questionBankCount == 0 {
                    emptyBank
                } else {
                    VStack(spacing: 16) {
                        deck
                        WhiteButton(title: today.questionsMet ? "Practise more" : today.answered > 0 ? "Continue" : "Practise",
                                    arrow: true, action: startDaily)
                            .padding(.horizontal, 16)
                    }
                }
            }
            .padding(.horizontal, -24)
            .padding(.top, 18)
            .guideAnchor(.goalCard)
            .id(GuideTarget.goalCard)
        }
        .padding(.horizontal, 24)
        .padding(.top, 8)
        .blueHero()
        .appearIn(0)
        .onChange(of: store.fullScreenLayers) { layers in
            if layers > 0 {
                guard !covered else { return }
                covered = true
                countRun &+= 1
                heldAnswered = today.answered
                heldStreak = dash.streak.current
            } else if covered {
                covered = false
                load()
                countUp()
            }
        }
    }

    /// Raises the count to the truth once the session has gone. Every path
    /// ends with `heldAnswered` and `heldStreak` back at nil.
    private func countUp() {
        guard !reduceMotion, heldAnswered != today.answered || heldStreak != dash.streak.current else {
            heldAnswered = nil
            heldStreak = nil
            return
        }
        countRun &+= 1
        let run = countRun
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
            guard run == countRun else { return }
            withAnimation(.easeOut(duration: 0.9)) { heldAnswered = nil }
            // The run goes up once the count has got there.
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.75) {
                guard run == countRun else { return }
                withAnimation(Motion.snappy) { heldStreak = nil }
            }
        }
    }

    private var title: String {
        let away = dash.streak.current == 0 && today.answered == 0 && dash.totalQuestionsAnswered > 0
        return away ? "Welcome back" : today.title
    }

    private var spokenDay: String {
        var text = "\(today.answered) of \(today.goal) questions today."
        if today.quickThinksLeft > 0 {
            text += " \(today.quickThinksLeft) Quick Think\(today.quickThinksLeft == 1 ? "" : "s") left."
        }
        return text
    }

    private var emptyBank: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Add or import a question bank to start practising.")
                .font(.appBody)
                .foregroundStyle(.white)
            WhiteButton(title: "Add questions") { store.openQuestionBankManager() }
        }
        .padding(.horizontal, 24)
    }

    // MARK: The deck

    @ViewBuilder private var deck: some View {
        if today.allMet {
            Deck(behind: behind(topics), action: { store.requestedTab = .progress }) { weekCard }
                .accessibilityHint("Opens your progress")
        } else if let next = topics.first {
            Deck(behind: behind(Array(topics.dropFirst())), action: { practise(topic: next.name) },
                 onTurn: turnTopics) {
                VStack(alignment: .leading, spacing: 22) {
                    AdaptiveStack(horizontalSpacing: 8, verticalSpacing: 6) {
                        BlueChip(text: "Work on this", ink: Palette.textPrimary, fill: Palette.cardSunken)
                        AXGate { if !$0 { Spacer(minLength: 0) } }
                        Text("Right so far").font(.appFootnote).foregroundStyle(Palette.textSecondary)
                    }
                    VStack(spacing: 14) {
                        AdaptiveStack(horizontalSpacing: 12, verticalSpacing: 4) {
                            Text(next.name.sentenceCased)
                                .font(.appLargeTitle)
                                .tracking(-1.1)
                                .foregroundStyle(Palette.textPrimary)
                                .axLineLimit(1)
                                .axScale(0.55)
                                .frame(maxWidth: .infinity, alignment: .leading)
                            TwoTone(value: "\(Int((next.value * 100).rounded()))", unit: "%", size: 30)
                                .fixedSize()
                        }
                        Meter(value: next.value, isScore: true).id(next.name)
                    }
                }
            }
            .accessibilityHint("Practises this topic")
        } else {
            Deck(behind: [], action: startDaily) {
                VStack(alignment: .leading, spacing: 22) {
                    BlueChip(text: "Today's set", ink: Palette.textPrimary, fill: Palette.cardSunken)
                    VStack(alignment: .leading, spacing: 6) {
                        Text("\(max(1, dash.today.remaining)) questions")
                            .font(.appLargeTitle)
                            .tracking(-1.1)
                            .foregroundStyle(Palette.textPrimary)
                        Text("Your weakest topics show here once you have answered a few.")
                            .font(.appCallout)
                            .foregroundStyle(Palette.textSecondary)
                            .multilineTextAlignment(.leading)
                    }
                }
            }
        }
    }

    /// Brings another topic to the front. The ones passed go to the back.
    private func turnTopics(by step: Int) {
        guard topics.count > 1 else { return }
        let cut = ((step % topics.count) + topics.count) % topics.count
        topics = Array(topics[cut...] + topics[..<cut])
    }

    private func behind(_ rest: [(name: String, value: Double)]) -> [DeckItem] {
        rest.prefix(2).map {
            DeckItem(id: $0.name, title: $0.name.sentenceCased, value: "\(Int(($0.value * 100).rounded()))%")
        }
    }

    /// Once the day is done, the front card is the week.
    private var weekCard: some View {
        VStack(alignment: .leading, spacing: 20) {
            BlueChip(text: "Done for today", symbol: "checkmark", ink: Palette.successInk, fill: Palette.successSoft)
            TwoTone(value: "\(dash.streak.current)", unit: "-day streak", size: 34)
            HStack(spacing: 0) {
                ForEach(week, id: \.dayKey) { day in
                    VStack(spacing: 6) {
                        Circle()
                            .fill(day.goalMet ? Palette.meterLit : Palette.cardSunken)
                            .frame(width: 32, height: 32)
                            .overlay {
                                if day.goalMet {
                                    Image(systemName: "checkmark")
                                        .font(.system(size: 13, weight: .bold))
                                        .foregroundStyle(Palette.card)
                                }
                            }
                        Text(weekday(day)).font(.appSans(13)).foregroundStyle(Palette.textSecondary)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(week.filter(\.goalMet).count) of the last 7 days")
        }
    }

    private func weekday(_ day: DailyProgressSnapshot) -> String {
        guard let date = DayKey.date(from: day.dayKey) else { return "" }
        return date.formatted(.dateTime.weekday(.narrow))
    }

    /// Clears the date that has gone. Advancing moves on a round and opens the
    /// date page for it.
    private func endCompetition(advanced: Bool) {
        let settings = store.settings
        withAnimation(reduceMotion ? nil : Motion.gentle) {
            settings.competitionDate = nil
            settings.competitionStage = advanced ? settings.competitionStage.next ?? .regionals : .regionals
        }
        Task { await store.syncNotifications() }
        if advanced { pushDate = true }
    }

    // MARK: Chips

    /// The run, and the freezes held to protect it.
    private var streak: some View {
        let run = heldStreak ?? dash.streak.current
        let freezes = dash.streak.freezes
        return HStack(spacing: 9) {
            HStack(spacing: 5) {
                LivingFlame(isLit: run > 0)
                Text("\(run)").contentTransition(.numericText())
            }
            .bump(on: run, peak: 1.3) { old, new in new > old }
            if freezes > 0 {
                HStack(spacing: 4) {
                    Image(systemName: "snowflake").font(.system(size: 11, weight: .semibold))
                    Text("\(freezes)")
                }
            }
        }
        .font(.appFootnote.weight(.medium))
        .monospacedDigit()
        .foregroundStyle(.white)
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .background(Capsule(style: .continuous).fill(.white.opacity(0.16)))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel((run == 0 ? "No day streak yet" : "\(run) day streak")
                            + (freezes > 0 ? ", \(freezes) freeze\(freezes == 1 ? "" : "s") ready" : ""))
        .guideAnchor(.streak)
        .id(GuideTarget.streak)
    }

    /// Coins from a session land here, so it stays on the screen even though
    /// it is not what the screen is about.
    private var coins: some View {
        // `coins - awaiting` rather than `coins`: the balance is already
        // banked, this is the figure catching up as the coins land.
        let balance = store.settings.coins - store.coinsAwaitingCollection
        return Button {
            Haptics.tap()
            store.showCoinGuide = true
        } label: {
            HStack(spacing: 6) {
                CoinFace(size: 19, onBlue: true)
                    // Once for each coin that lands.
                    .bump(on: balance, peak: 1.25) { old, new in new > old }
                Text(balance.formatted()).font(.appFootnote.weight(.medium)).monospacedDigit()
                    .contentTransition(.numericText())
                    .animation(reduceMotion ? nil : Motion.snappy, value: balance)
            }
            .foregroundStyle(.white)
            .padding(.leading, 7)
            .padding(.trailing, 12)
            .padding(.vertical, 6)
            .background(Capsule(style: .continuous).fill(.white.opacity(0.16)))
            .hitOutset(visibleHeight: 31)
        }
        .buttonStyle(PressableButtonStyle(scale: 0.95, haptic: false))
        .accessibilityLabel("\(balance) coins")
        .accessibilityHint("Shows how coins are earned")
        .coinWalletAnchor()
        .guideAnchor(.coins)
        .id(GuideTarget.coins)
    }

    // MARK: Tiles

    private var dateTile: some View {
        Tile(title: store.settings.competitionDate == nil ? "Competition" : store.settings.competitionStage.title, symbol: "flag") { pushDate = true } content: {
            if let days = store.settings.daysToCompetition, let date = store.settings.competitionDate {
                VStack(alignment: .leading, spacing: 6) {
                    if days == 0 {
                        TwoTone(value: "Today", size: 34)
                    } else {
                        TwoTone(value: "\(days)", unit: days == 1 ? "day" : "days", size: 42)
                    }
                    Text(date.formatted(.dateTime.day().month(.wide)))
                        .font(.appFootnote).foregroundStyle(Palette.textSecondary)
                    if let exam = store.settings.earlyExamDate, exam >= Calendar.current.startOfDay(for: Date()) {
                        Text("Exam \(exam.formatted(.dateTime.day().month(.wide)))")
                            .font(.appFootnote).foregroundStyle(Palette.textSecondary)
                    }
                }
            } else {
                VStack(alignment: .leading, spacing: 6) {
                    TwoTone(value: "Add a date", size: 25)
                    Text("Get a plan for each day")
                        .font(.appFootnote).foregroundStyle(Palette.textSecondary)
                        .multilineTextAlignment(.leading)
                }
            }
        }
    }

    private var examTile: some View {
        Tile(title: "Cluster exam", symbol: "timer") { pushMock = true } content: {
            if let examDraft {
                VStack(alignment: .leading, spacing: 6) {
                    TwoTone(value: "\(examDraft.answeredCount)", unit: "/\(examDraft.items.count)", size: 42)
                    Text(examDraft.secondsLeft.map { "Resume, \(max(1, Int($0 / 60))) min left" } ?? "Resume your exam")
                        .font(.appFootnote).foregroundStyle(Palette.textSecondary)
                        .multilineTextAlignment(.leading)
                }
            } else if let last = examScores.last {
                VStack(alignment: .leading, spacing: 8) {
                    if examScores.count > 1 {
                        Sparkline(values: examScores.suffix(8).map { $0 })
                            .frame(height: 34)
                            .decorative()
                    }
                    TwoTone(value: "\(Int(last.rounded()))", unit: "%", size: 42)
                }
            } else {
                VStack(alignment: .leading, spacing: 6) {
                    TwoTone(value: "Not yet", size: 25)
                    Text("100 questions, 70 minutes")
                        .font(.appFootnote).foregroundStyle(Palette.textSecondary)
                        .multilineTextAlignment(.leading)
                }
            }
        }
    }

    private func load() {
        topics = store.sessions.accuracyByTag(cluster: nil)
            // Two answers minimum: one wrong answer is not a weak topic.
            .filter { $0.total >= 2 && $0.correct < $0.total }
            .map { (name: $0.tag, value: Double($0.correct) / Double($0.total)) }
            .sorted { $0.value < $1.value }
            .prefix(4).map { $0 }
        examDraft = store.exams.draft()
        let exams = store.mocks.summaries()
        examScores = exams.reversed().map(\.scorePercent)
        loadPlan(examDates: exams.filter { $0.questionCount >= 25 }.map(\.date))
        week = store.streaks.history(days: 7, goal: store.settings.dailyGoal)
    }

    private func loadPlan(examDates: [Date]) {
        let settings = store.settings
        guard let daysLeft = settings.daysToCompetition, daysLeft > 0 else {
            plan = []
            return
        }
        let round = settings.roundComponents
        costliest = round.hasExam
            ? store.sessions.examAreas(track: track).first(where: \.isJudged) : nil
        // An entry is written long before the round that judges it, so it is in
        // the plan for regionals too.
        plan = StudyPlan(hasExam: round.hasExam,
                         hasRoleplay: round.hasRoleplay,
                         hasPresentation: round.hasPresentation,
                         hasEntry: preparedGuide != nil,
                         examDay: settings.earlyExamDate,
                         entryDue: settings.roundEntryDate,
                         examDates: examDates)
            .days(from: Date(), daysLeft: daysLeft)
        isPlanDone = plan.first.map { isDone($0.task, examDates: examDates) } ?? false
    }

    /// Read from what was done today, so there is nothing to tick off.
    private func isDone(_ task: PlanTask, examDates: [Date]) -> Bool {
        let calendar = Calendar.current
        switch task {
        case .exam:     return examDates.contains(where: calendar.isDateInToday)
        case .practice: return dash.today.goalMet
        case .goOver, .review, .cram: return dash.today.answered > 0
        case .roleplay: return store.roleplayResponses().first?.date.map(calendar.isDateInToday) ?? false
        case .quickThink: return dash.quickThinkToday > 0
        case .presentation, .judge:
            guard let guide = preparedGuide else { return false }
            return store.recordings.recordings(of: Recording.prepared(guide.kind))
                .contains { calendar.isDateInToday($0.date) }
        case .light, .entry, .handIn, .examDay: return false
        }
    }

    private func start(_ task: PlanTask) {
        switch task {
        case .exam:         pushMock = true
        case .goOver:       pushMistakes = true
        case .roleplay:     pushRoleplay = true
        case .quickThink:   showingQuickThink = true
        case .entry, .presentation, .judge, .handIn: pushPrepared = true
        case .examDay:      pushDate = true
        case .review:       pushReview = true
        case .cram:         showingCramSetup = true
        case .light:        pushLibrary = true
        case .practice:
            guard let costliest else { return startDaily() }
            var options = SessionOptions(mode: .topic, cluster: nil, count: 12)
            options.area = costliest.area
            let built = store.sessions.build(options)
            guard !built.questions.isEmpty else { return startDaily() }
            session = SessionPayload(session: built, title: costliest.area.name)
        }
    }

    private var today: TodayState {
        TodayState(answered: dash.today.answered,
                   goal: store.settings.dailyGoal,
                   quickThinkDone: dash.quickThinkToday,
                   quickThinkGoal: store.settings.quickThinkGoal,
                   countsQuickThink: store.settings.eventHasRoleplay)
    }

    /// `StreakFlame` now handles the visible animation. Clear the old pending
    /// value so it is not restored on every launch.
    private func acknowledgeStreak() {
        guard store.pendingStreakCelebration != nil, store.fullScreenLayers == 0 else { return }
        store.pendingStreakCelebration = nil
    }

    // MARK: - The list

    /// The other ways to study, each with the one figure that says whether it
    /// needs opening. Roleplay and Quick Think are left out for events that
    /// never score a roleplay.
    private var rows: [PlainRow] {
        var list = [PlainRow(title: "Review", value: reviewValue, symbol: "arrow.counterclockwise") { pushReview = true }]
        if store.settings.eventHasRoleplay {
            let left = today.quickThinksLeft
            // Above the rest because it counts toward the day: a goal a
            // student cannot see is one they miss.
            list.append(PlainRow(title: "Quick Think",
                                 value: left == 0 ? "Done today" : "\(left) to go",
                                 symbol: "bolt") { showingQuickThink = true })
            list.append(PlainRow(title: "Roleplay",
                                 value: dash.roleplayCount == 0 ? "Not tried yet" : "\(dash.roleplayCount.formatted()) done",
                                 symbol: "bubble.left.and.bubble.right") { pushRoleplay = true })
        }
        if let guide = preparedGuide {
            let done = guide.checks.filter { store.settings.preparedDoneIDs.contains($0.id) }.count
            list.append(PlainRow(title: guide.entry.name,
                                 value: done == 0 ? "Not started" : "\(done) of \(guide.checks.count)",
                                 symbol: "doc.text") { pushPrepared = true })
        }
        list.append(PlainRow(title: "Library",
                             value: "\(dash.questionBankCount.formatted()) questions",
                             symbol: "books.vertical") { pushLibrary = true })
        return list
    }

    /// The outline for the student's own event, when it is prepared ahead.
    private var preparedGuide: PreparedEvent? {
        PreparedEvent.guide(forCode: store.settings.event?.code)
    }

    private var reviewValue: String {
        if dash.dueForReview > 0 { return "\(dash.dueForReview.formatted()) due" }
        if dash.openMistakes > 0 {
            return "\(dash.openMistakes.formatted()) mistake\(dash.openMistakes == 1 ? "" : "s")"
        }
        return "Nothing due"
    }

    /// Non-affiliation and sample-content notice shown on Today.
    private var footerNote: some View {
        VStack(spacing: 4) {
            Text(PrivacyPolicy.nonAffiliation)
            Text("Practice questions are sample study questions, not official exam content.")
        }
        .font(.appCaption)
        // Secondary, not tertiary: tertiary is 2.51:1 on the light canvas,
        // and this is the one statement of non-affiliation on the screen.
        .foregroundStyle(Palette.textSecondary)
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
        .padding(.top, 4)
    }

    // MARK: - Launchers

    #if DEBUG
    private func consumePreviewQuestion() {
        guard let key = store.previewQuestionKey, session == nil else { return }
        let built = store.sessions.buildPreviewQuestion(key: key)
        guard !built.questions.isEmpty else { return }
        store.previewQuestionKey = nil
        session = SessionPayload(session: built)
    }
    #endif

    private func consumeDeepLink() {
        guard let link = store.pendingDeepLink, session == nil else { return }
        store.pendingDeepLink = nil
        switch link {
        case .dailyPractice: startDaily()
        case .examCram:      showingCramSetup = true
        case .reviewDue:     startReviewDue()
        case .quickThink:    showingQuickThink = true
        case .mistakes:
            // Same reset-then-act as consumeIntents: a navigationDestination
            // already true at first render does not push reliably on iOS 16.
            DispatchQueue.main.async { pushMistakes = true }
        }
    }

    /// Reset-then-act, as everywhere: flipping local state after the screen
    /// is mounted pushes reliably on iOS 16.
    private func consumeIntents() {
        if store.wantsMistakeNotebook {
            store.wantsMistakeNotebook = false
            DispatchQueue.main.async { pushMistakes = true }
        }
        if store.wantsMockExam {
            store.wantsMockExam = false
            DispatchQueue.main.async { pushMock = true }
        }
    }

    private func startDaily() {
        let remaining = dash.today.goalMet ? store.settings.dailyGoal : max(1, dash.today.remaining)
        let built = store.sessions.build(.daily(cluster: selectionCluster, count: remaining, track: track))
        guard !built.questions.isEmpty else { return }
        session = SessionPayload(session: built)
    }

    private func practise(topic: String) {
        var options = SessionOptions(mode: .topic, cluster: nil, count: 12)
        options.tags = [topic]
        let built = store.sessions.build(options)
        guard !built.questions.isEmpty else { return startDaily() }
        session = SessionPayload(session: built, title: topic.sentenceCased)
    }

    private func startReviewDue() {
        guard dash.dueForReview > 0 else { return }
        let options = SessionOptions(mode: .reviewDue, cluster: selectionCluster, count: 20)
        let built = store.sessions.build(options)
        guard !built.questions.isEmpty else { return }
        session = SessionPayload(session: built)
    }

    private func startBookmarked() {
        guard dash.bookmarkedQuestions > 0 else { return }
        let built = store.sessions.build(SessionOptions(mode: .bookmarked,
                                                        cluster: selectionCluster,
                                                        count: min(20, dash.bookmarkedQuestions)))
        guard !built.questions.isEmpty else { return }
        session = SessionPayload(session: built)
    }
}

// MARK: - Session payload

struct SessionPayload: Identifiable {
    let id = UUID()
    let session: BuiltSession
    var timeLimitSeconds: Double? = nil
    var title: String? = nil
}
