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
    @State private var showingClusterQuiz = false
    @State private var showingConceptFeed = false

    private var dash: DashboardState { store.dashboard }
    /// What the student is preparing for, used for display.
    private var track: StudyTrack { store.settings.track }
    /// Content filter. Nil keeps every cluster in a combined exam.
    private var selectionCluster: DECACluster? { store.settings.selectionCluster }

    var body: some View {
        NavigationStack {
            ScrollViewReader { scroller in
            ScrollView {
                // Keep one vertical rhythm. The uncarded day hero supplies its
                // own extra spacing.
                VStack(spacing: 22) {
                    brandRow.appearIn(0)
                        .id(GuideTarget.coins)
                    eventRow.appearIn(1)
                    if track == .undecided {
                        // Deciding is the one setup step still open, so it
                        // sits with the strip that shows the track.
                        QuizEntryCard(detail: "Answer 8 short questions to see your top 3 clusters. Until you choose, practice mixes all six.") {
                            showingClusterQuiz = true
                        }
                        .appearIn(1)
                        .guideAnchor(.clusterQuiz)
                        .id(GuideTarget.clusterQuiz)
                    }
                    progressHero.appearIn(2).guideAnchor(.goalCard)
                        .id(GuideTarget.goalCard)
                    streakRow.appearIn(3).guideAnchor(.streak)
                        .id(GuideTarget.streak)
                    focusCard.appearIn(4)

                    if dash.questionBankCount == 0 {
                        EmptyStateView(systemImage: "tray",
                                       title: "No questions yet",
                                       message: "Add or import a question bank to start practising.",
                                       actionTitle: "Add questions") {
                            store.openQuestionBankManager()
                        }
                        .appCard()
                        .appearIn(5)
                    } else {
                        sessionsSection.guideAnchor(.waysToStudy)
                            .id(GuideTarget.waysToStudy)
                    }

                    if !ConceptLibrary.all.isEmpty {
                        conceptsSection.appearIn(10)
                            .guideAnchor(.conceptFeed)
                            .id(GuideTarget.conceptFeed)
                    }

                    footerNote.appearIn(11)
                }
                .scrollOffsetProbe()
                .padding(.horizontal, Metrics.gutter)
                .padding(.top, 4)
                .padding(.bottom, 24)
            }
            .reportsScrollOffset()
            .appCanvas()
            .rootScreenChrome()
            .navigationDestination(isPresented: $pushMistakes) { MistakeNotebookView() }
            .navigationDestination(isPresented: $pushMock)     { MockExamsView() }
            .navigationDestination(isPresented: $pushRoleplay) { RoleplayView() }
            .navigationDestination(isPresented: $pushLibrary)  { LibraryView() }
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
        .fullScreenCover(isPresented: $showingConceptFeed) {
            ConceptFeedView().environmentObject(store)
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
        }
        #if DEBUG
        .onChange(of: store.previewQuestionKey) { _ in consumePreviewQuestion() }
        #endif
    }

    // MARK: - Header and the day

    /// Wordmark and tappable credit balance.
    private var brandRow: some View {
        BrandRow {
            // `coins - awaiting` rather than `coins`: the balance is already
            // banked, this is the figure catching up as the coins land.
            CreditsPill(credits: store.settings.coins - store.coinsAwaitingCollection) {
                store.showCoinGuide = true
            }
            .coinWalletAnchor()
            .guideAnchor(.coins)
        }
    }

    /// Selected event and its scored components.
    private var eventRow: some View {
        CompetitionStrip(event: store.settings.event,
                         track: track) {
            store.requestedTab = .settings
        }
    }

    /// Drills the weakest known indicator, or starts daily practice before
    /// enough answer history exists.
    @ViewBuilder
    private var focusCard: some View {
        if let weakest = dash.weakestIndicator {
            FocusCard(code: "Performance indicator \(weakest.code)",
                      text: weakest.text,
                      mastery: weakest.masteryScore,
                      detail: "\(weakest.timesCorrect) of \(weakest.timesAnswered) correct · \(MasteryBand.title(score: weakest.masteryScore, answered: weakest.timesAnswered))",
                      actionTitle: "Drill",
                      systemImage: track.symbol,
                      action: startWeakest)
        } else {
            FocusCard(code: "Start here",
                      text: "Answer a few questions to find your weakest performance indicator.",
                      mastery: dash.today.fraction,
                      detail: "\(max(0, store.settings.dailyGoal - dash.today.answered)) to today's goal",
                      actionTitle: "Practise",
                      systemImage: track.symbol,
                      action: startDaily)
        }
    }

    /// The day, once and large. See `DailyProgressHero` for why this replaced
    /// three separate renderings of the same number.
    private var progressHero: some View {
        DailyProgressHero(date: Date(),
                          answered: dash.today.answered,
                          goal: store.settings.dailyGoal,
                          correct: dash.today.correct,
                          quickThinkDone: dash.quickThinkToday,
                          quickThinkGoal: store.settings.quickThinkGoal,
                          showsQuickThink: showsQuickThink,
                          actionTitle: allGoalsMet ? "Practise anyway" : "Practise",
                          action: startDaily)
            .onAppear(perform: acknowledgeStreak)
            .onChange(of: store.pendingStreakCelebration) { _ in acknowledgeStreak() }
    }

    private func startWeakest() {
        guard let weakest = dash.weakestIndicator else { return }
        var options = SessionOptions(mode: .indicator, cluster: nil, count: 12)
        options.indicators = [weakest.code]
        let built = store.sessions.build(options)
        guard !built.questions.isEmpty else { return }
        session = SessionPayload(session: built, title: "PI \(weakest.code)")
    }

    private var showsQuickThink: Bool { store.settings.eventHasRoleplay }
    private var questionsMet: Bool { dash.today.goalMet }
    private var allGoalsMet: Bool {
        questionsMet && (!showsQuickThink || dash.quickThinkGoalMet)
    }

    /// `StreakFlame` now handles the visible animation. Clear the old pending
    /// value so it is not restored on every launch.
    private func acknowledgeStreak() {
        guard store.pendingStreakCelebration != nil, store.fullScreenLayers == 0 else { return }
        store.pendingStreakCelebration = nil
    }

    // MARK: - Features

    /// Current streak and an optional shortcut to due reviews.
    private var streakRow: some View {
        HStack(spacing: 0) {
            HStack(spacing: 6) {
                StreakFlame(size: 30, streak: dash.streak.current)

                // Negative spacing offsets the numeric font's large line box.
                VStack(alignment: .leading, spacing: -7) {
                    Text("\(dash.streak.current)")
                        .font(.numeric(28, weight: .bold))
                        .foregroundStyle(Palette.textPrimary)
                    Text("day streak")
                        .font(.appFootnote)
                        .foregroundStyle(Palette.textSecondary)
                }
            }
            .accessibilityElement(children: .combine)
            .accessibilityLabel(streakLabel)
            .frame(maxWidth: .infinity)

            // Only when there is something to review. A pill reading "Nothing
            // due" is a control that cannot be used, which the old card drew
            // anyway at full size.
            if dash.dueForReview > 0 {
                ZStack {
                    Button {
                        Haptics.tap()
                        startReviewDue()
                    } label: {
                        HStack(spacing: 6) {
                            Text("\(dash.dueForReview) due")
                                .font(.appCallout.weight(.semibold))
                                .monospacedDigit()
                            Image(systemName: "chevron.right")
                                .font(.system(size: 11, weight: .semibold))
                                .decorative()
                        }
                        .foregroundStyle(Palette.accent)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 11)
                        .background(Capsule(style: .continuous).fill(Palette.accentSoft))
                        .hitTarget()
                    }
                    .buttonStyle(PressableButtonStyle(scale: 0.96, haptic: false))
                    .accessibilityLabel("\(dash.dueForReview) questions due for review")
                    .accessibilityHint("Starts a review session")
                }
                .frame(maxWidth: .infinity)
            }
        }
        // Equal-width halves place the streak at 1/4 and the action at 3/4.
        // The ZStack expands the action's half without enlarging its hit area.
        .frame(maxWidth: .infinity, alignment: .center)
        // Leave room for the numeral and caption, but allow accessibility text
        // sizes to grow beyond the minimum.
        .frame(minHeight: 64)
    }

    /// A zero reads correctly on the glass; "0" over "day streak" is a count
    /// with its noun, and the row keeps its shape rather than swapping a figure
    /// for a sentence. Spoken straight through it does not, so VoiceOver gets
    /// the sentence instead.
    private var streakLabel: String {
        let run = dash.streak.current
        return run == 0 ? "No day streak yet" : "\(run) day streak"
    }

    // MARK: - Ways to study

    /// Study modes grouped by the exam and roleplay components of the event.
    private var sessionsSection: some View {
        VStack(alignment: .leading, spacing: 20) {
            VStack(alignment: .leading, spacing: 14) {
                SectionHeader(title: showsRoleplayGroup ? "Exam" : "Ways to study")
                    .appearIn(6)
                grid(of: examCards, from: 7)
            }

            if showsRoleplayGroup {
                VStack(alignment: .leading, spacing: 14) {
                    SectionHeader(title: "Roleplay")
                        .appearIn(7 + examCards.count)
                    grid(of: roleplayCards, from: 8 + examCards.count)
                }
            }

            WideBrowseCard(title: "Library",
                           // Grouped, because this is a five-figure number a student reads.
                           // `Text("\(int)")` groups on its own through
                           // LocalizedStringKey; a String interpolation does not,
                           // and this caption is built as a String. It rendered
                           // "7500 questions to browse".
                           caption: "\(dash.questionBankCount.formatted()) questions to browse",
                           systemImage: "square.grid.2x2") { pushLibrary = true }
                .appearIn(9 + examCards.count + roleplayCards.count, distance: 10)
        }
    }

    /// The concept feed: short cards swiped through one at a time, at the
    /// bottom of the screen because it is the lightest way to study here.
    private var conceptsSection: some View {
        VStack(alignment: .leading, spacing: Metrics.headerGap) {
            SectionHeader(title: "Concepts")
            WideBrowseCard(title: "Swipe through concepts",
                           caption: conceptsCaption,
                           systemImage: "rectangle.stack") { showingConceptFeed = true }
        }
    }

    private var conceptsCaption: String {
        let saved = store.settings.savedConceptIDs.count
        let set = "\(ConceptFeedBuilder.setSize) picture cards, with a quick question every \(ConceptFeedBuilder.checkEvery)"
        return saved == 0 ? set : "\(set) · \(saved) saved"
    }

    /// Roleplay and Quick Think are one group or no group. A heading over a
    /// single card is a label, not a grouping.
    private var showsRoleplayGroup: Bool { !roleplayCards.isEmpty }

    private func grid(of list: [SessionCard], from index: Int) -> some View {
        LazyVGrid(columns: [GridItem(.flexible(), spacing: 14),
                            GridItem(.flexible(), spacing: 14)],
                  spacing: 20) {
            ForEach(Array(list.enumerated()), id: \.offset) { offset, card in
                BrowseCard(title: card.title,
                           caption: card.caption,
                           systemImage: card.symbol,
                           count: card.count,
                           action: card.action)
                    .appearIn(index + offset, distance: 10)
            }
        }
    }

    private struct SessionCard {
        let title: String
        let caption: String
        let symbol: String
        let count: Int?
        let action: () -> Void
    }

    /// Sessions that prepare a student for the written exam.
    private var examCards: [SessionCard] {
        [
            SessionCard(title: "Daily practice",
                        caption: dash.today.goalMet ? "goal met" : "\(max(0, store.settings.dailyGoal - dash.today.answered)) to go",
                        symbol: "bolt", count: nonZero(store.settings.dailyGoal - dash.today.answered),
                        action: startDaily),
            SessionCard(title: "Review due", caption: countCaption(dash.dueForReview, "question", plural: "questions"),
                        symbol: "arrow.triangle.2.circlepath", count: nonZero(dash.dueForReview),
                        action: startReviewDue),
            SessionCard(title: "Mistakes", caption: countCaption(dash.openMistakes, "open"),
                        symbol: "book.closed", count: nonZero(dash.openMistakes),
                        action: { pushMistakes = true }),
            SessionCard(title: "Bookmarks", caption: countCaption(dash.bookmarkedQuestions, "saved"),
                        symbol: "bookmark", count: nonZero(dash.bookmarkedQuestions),
                        action: startBookmarked),
            SessionCard(title: "Cluster exam", caption: "timed, like the real one", symbol: "doc.text",
                        count: nil, action: { pushMock = true }),
            SessionCard(title: "Exam Cram", caption: "short timed practice", symbol: "timer",
                        count: nil, action: { showingCramSetup = true })
        ]
    }

    /// What prepares a student for the presented component. Empty for events
    /// whose competition never scores one.
    private var roleplayCards: [SessionCard] {
        guard store.settings.eventHasRoleplay else { return [] }
        return [
            SessionCard(title: "Roleplay", caption: "judged scenarios",
                        symbol: "person.wave.2", count: nil,
                        action: { pushRoleplay = true }),
            SessionCard(title: "Quick Think", caption: quickThinkCaption,
                        symbol: "brain",
                        count: nonZero(max(0, store.settings.quickThinkGoal - dash.quickThinkToday)),
                        action: { showingQuickThink = true })
        ]
    }

    // MARK: - The grid

    private var quickThinkCaption: String {
        let left = max(0, store.settings.quickThinkGoal - dash.quickThinkToday)
        return left == 0 ? "goal met" : "\(left) to go"
    }

    /// Inflects only when the caller supplies a plural form.
    private func countCaption(_ count: Int, _ noun: String, plural: String? = nil) -> String {
        guard let plural else { return "\(count) \(noun)" }
        return count == 1 ? "1 \(noun)" : "\(count) \(plural)"
    }

    /// Hides a zero count so the card shows its navigation chevron instead.
    private func nonZero(_ value: Int) -> Int? {
        value > 0 ? value : nil
    }

    /// Non-affiliation and sample-content notice shown on the Study screen.
    private var footerNote: some View {
        VStack(spacing: 4) {
            Text("Glass is an independent study aid. It is not affiliated with, endorsed by, or sponsored by DECA Inc. or DECA Ontario.")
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
        let built = store.sessions.build(.daily(cluster: selectionCluster, count: remaining))
        guard !built.questions.isEmpty else { return }
        session = SessionPayload(session: built)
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
