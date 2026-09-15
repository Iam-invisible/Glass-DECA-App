//
//  StudyView.swift
//  LCVI DECA Study App
//
//  The home of the three-pane app: Study · Progress · Settings.
//
//  This screen absorbs what used to be four tabs. Today, Practice, Mock Exams
//  and Roleplay were all the same verb — *study* — scattered across the tab
//  bar with overlapping launch rows. Mock Exams and Roleplay keep their entire
//  screens; they are pushed from their cards instead of owning tabs.
//
//  The layout follows the reference: a wordmark row with the balance as a
//  Credits pill, an assistant card that opens on a question rather than a
//  dashboard, the day as a single accent figure, a serif section heading over
//  a boxless search and a chip row, then an eight-card grid two up.
//
//  This is also where the app-level intents land: widget deep links, the
//  summary screen's "open Mistake Notebook", and "set up a mock exam" all
//  resolve here, because Study is always the first tab.
//

import SwiftUI

struct StudyView: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var session: SessionPayload?
    @State private var showingCramSetup = false
    @State private var showingQuickThink = false
    @State private var pushMistakes = false
    @State private var pushMock = false
    @State private var pushRoleplay = false
    @State private var pushLibrary = false
    @State private var searchText = ""
    @State private var showCoinGuide = false

    private var dash: DashboardState { store.dashboard }
    private var cluster: DECACluster { store.settings.cluster }

    var body: some View {
        NavigationStack {
            ScrollViewReader { scroller in
            ScrollView {
                // One even rhythm rather than the header/peer/section
                // hierarchy the old column needed. There is only one group
                // here now — the grid — so a section gap would be separating
                // it from nothing.
                VStack(spacing: 22) {
                    brandRow.appearIn(0)
                    assistant.appearIn(1)
                    dayBlock.appearIn(2).guideAnchor(.goalCard)
                        .id(GuideTarget.goalCard)
                    sectionHeading.appearIn(3)
                    searchRow.appearIn(4)
                    filterRow.appearIn(5)

                    if dash.questionBankCount == 0 {
                        EmptyStateView(systemImage: "tray",
                                       title: "No questions yet",
                                       message: "Add or import a question bank to start practising.",
                                       actionTitle: "Add questions") {
                            store.openQuestionBankManager()
                        }
                        .appCard()
                        .appearIn(4)
                    } else {
                        cardGrid.guideAnchor(.waysToStudy)
                            .id(GuideTarget.waysToStudy)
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
        .overlay {
            if showCoinGuide {
                CoinGuideOverlay(coins: store.settings.coins) { showCoinGuide = false }
                    .transition(.opacity)
            }
        }
        .animation(reduceMotion ? nil : Motion.quick, value: showCoinGuide)
        .onChange(of: store.pendingDeepLink) { _ in consumeDeepLink() }
        .onChange(of: store.wantsMistakeNotebook) { _ in consumeIntents() }
        .onChange(of: store.wantsMockExam) { _ in consumeIntents() }
        // A link that arrived before this tab existed (cold launch, or straight
        // out of onboarding) is still waiting here.
        .onAppear {
            consumeDeepLink()
            consumeIntents()
        }
    }

    // MARK: - Header and the day

    /// The wordmark, and the balance as the reference's Credits pill.
    ///
    /// The balance moved here from the pinned HUD in `RootView`. It stops
    /// surviving a scroll, which is a real loss — but the reference puts
    /// exactly one pill in this slot and a floating badge over the top of it
    /// would be two things in one corner. Tapping it still opens the guide.
    private var brandRow: some View {
        BrandRow {
            CreditsPill(credits: store.settings.coins) { showCoinGuide = true }
        }
    }

    /// The reference opens on a question rather than a dashboard, and the two
    /// pills are the two ways into the app. The row underneath carries the
    /// weakest indicator, which is the most useful single thing the app knows
    /// about a student at any moment.
    private var assistant: some View {
        AssistantCard(question: "How can I help?",
                      leadingTitle: "Library",
                      leadingSymbol: "square.grid.2x2",
                      leadingAction: { pushLibrary = true },
                      trailingTitle: "AI coach",
                      trailingSymbol: "waveform",
                      trailingAction: { store.requestedTab = .progress },
                      focusCode: dash.weakestIndicator?.code,
                      focusText: dash.weakestIndicator?.text,
                      focusAction: startWeakest)
    }

    /// The serif heading the reference puts over its card grid, with the date
    /// beneath it.
    private var sectionHeading: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text("Today's study")
                .font(.appLargeTitle)
                .foregroundStyle(Palette.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            Text(Self.dateLine.string(from: Date()))
                .font(.appCallout)
                .foregroundStyle(Palette.textSecondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private static let dateLine: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "EEEE, MMMM d"
        return f
    }()

    private func startWeakest() {
        guard let weakest = dash.weakestIndicator else { return }
        var options = SessionOptions(mode: .indicator, cluster: nil, count: 12)
        options.indicators = [weakest.code]
        let built = store.sessions.build(options)
        guard !built.questions.isEmpty else { return }
        session = SessionPayload(session: built, title: "PI \(weakest.code)")
    }

    /// The reference puts one figure under the name and nothing else: a glyph,
    /// the number in the accent, the target in plain text. That is exactly what
    /// a daily goal is, so the arc, the two goal cards and the streak card
    /// collapse into this plus one grey line.
    ///
    /// What that gives up is the arc, which was a real object and is missed.
    /// What it buys is the thing this screen is now for — the grid below it
    /// starts above the fold instead of 240pt down.
    private var dayBlock: some View {
        VStack(spacing: 9) {
            Text(greetingLine)
                .font(.appCallout)
                .foregroundStyle(Palette.textSecondary)

            GoalLine(systemImage: allGoalsMet ? "checkmark.seal.fill" : "bolt.fill",
                     value: min(dash.today.answered, store.settings.dailyGoal),
                     target: store.settings.dailyGoal,
                     unit: "today")

            if dash.streak.current > 0 {
                StreakBadge(streak: dash.streak.current,
                            freezes: dash.streak.freezes,
                            compact: true)
            }
        }
        .frame(maxWidth: .infinity)
        .onAppear(perform: acknowledgeStreak)
        .onChange(of: store.pendingStreakCelebration) { _ in acknowledgeStreak() }
    }

    /// `StreakBadge` pulses its flame whenever the count changes, which is the
    /// part of the old collect animation that survives the layout change. The
    /// pending value still has to be cleared or it is handed back on every
    /// launch forever.
    private func acknowledgeStreak() {
        guard store.pendingStreakCelebration != nil, store.fullScreenLayers == 0 else { return }
        store.pendingStreakCelebration = nil
    }

    private var searchRow: some View {
        SearchField(placeholder: "search by topic or indicator...", text: $searchText)
            .onSubmit { pushLibrary = true }
    }

    /// Cluster and event as removable chips, then a route to the rest. These
    /// are the two filters that actually govern what the app serves, so they
    /// are the two the reference's chip row maps onto.
    private var filterRow: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 9) {
                FilterChip(label: cluster.shortName,
                           isActive: true,
                           onRemove: {},
                           action: { store.requestedTab = .settings })
                if !store.settings.eventCode.isEmpty {
                    FilterChip(label: store.settings.eventCode,
                               isActive: true,
                               onRemove: {},
                               action: { store.requestedTab = .settings })
                }
                FilterChip(label: "See all filters",
                           action: { store.requestedTab = .settings })
            }
            .padding(.horizontal, 2)
            .padding(.vertical, 4)
        }
    }

    // MARK: - What the header says

    private var showsQuickThink: Bool { store.settings.eventHasRoleplay }
    private var questionsMet: Bool { dash.today.goalMet }
    private var allGoalsMet: Bool {
        questionsMet && (!showsQuickThink || dash.quickThinkGoalMet)
    }
    private var nothingDoneToday: Bool {
        dash.today.answered == 0 && dash.quickThinkToday == 0
    }

    /// The largest text on the home screen, so it should be the line that says
    /// the most.
    ///
    /// It used to be the time of day — "Morning", "Afternoon" — which is the
    /// one thing on this screen a student can already see on their own status
    /// bar. Everything else in the panel states a number: the ring centre, both
    /// goal cards and the line directly underneath this one. The title was the
    /// only element free to say where the day actually stands, and it was
    /// spending that on the clock.
    ///
    /// All four hold one line at 32pt Michroma to at least 134% Dynamic Type on
    /// an iPhone 8, which is what keeps the header from changing height — and
    /// shifting the whole panel — as the day is worked through. Michroma is
    /// wide enough that this is a real constraint and not a formality: "Done
    /// for today" reads better and wraps at 112%.
    private var greetingLine: String {
        if allGoalsMet { return "Done today" }
        // Only reachable with Quick Think shown and still open; without it,
        // the questions goal is the whole day and the branch above catches it.
        if questionsMet { return "Nearly there" }
        if nothingDoneToday { return "Start today" }
        return "Keep going"
    }

    // MARK: - The grid

    /// Eight ways to study, two up, each a square plate with its count hanging
    /// off the corner and its caption underneath.
    ///
    /// No section heading. The reference's grid has none — the screen is the
    /// grid, and "Ways to study" above it would be a label for the only thing
    /// there. Eight cards also fill four clean rows, which is why daily
    /// practice and the library joined the six modes instead of living as a
    /// launcher above and a banner below.
    private var cardGrid: some View {
        LazyVGrid(columns: [GridItem(.flexible(), spacing: 16),
                            GridItem(.flexible(), spacing: 16)],
                  spacing: 22) {
            BrowseCard(title: "Daily practice",
                       caption: dash.today.goalMet ? "goal met" : "\(max(0, store.settings.dailyGoal - dash.today.answered)) to go",
                       systemImage: "bolt.fill",
                       count: nonZero(store.settings.dailyGoal - dash.today.answered),
                       action: startDaily)
                .appearIn(4, distance: 10)

            BrowseCard(title: "Review Due",
                       caption: countCaption(dash.dueForReview, "question"),
                       systemImage: "arrow.triangle.2.circlepath",
                       count: nonZero(dash.dueForReview),
                       action: startReviewDue)
                .appearIn(5, distance: 10)

            BrowseCard(title: "Mistakes",
                       caption: countCaption(dash.openMistakes, "open"),
                       systemImage: "book.closed.fill",
                       count: dash.openMistakes) { pushMistakes = true }
                .appearIn(6, distance: 10)

            BrowseCard(title: "Bookmarks",
                       caption: countCaption(dash.bookmarkedQuestions, "saved"),
                       systemImage: "bookmark.fill",
                       count: nonZero(dash.bookmarkedQuestions),
                       action: startBookmarked)
                .appearIn(7, distance: 10)

            BrowseCard(title: "Mock Exams",
                       caption: "timed papers",
                       systemImage: "doc.text.fill") { pushMock = true }
                .appearIn(8, distance: 10)

            BrowseCard(title: "Roleplay",
                       caption: "scenarios",
                       systemImage: "person.wave.2.fill") { pushRoleplay = true }
                .appearIn(9, distance: 10)

            BrowseCard(title: "Exam Cram",
                       caption: "beat the clock",
                       systemImage: "timer") { showingCramSetup = true }
                .appearIn(10, distance: 10)

            // The eighth slot is Quick Think where the student's event scores a
            // roleplay, and the Library where it does not.
            //
            // Quick Think had lost its only route entirely: it used to launch
            // from the second goal row inside `TodayPanel`, and nothing
            // replaced that when the panel went. It cannot simply be added as a
            // ninth card — an odd count strands one square beside a gap, which
            // is the reason the Library used to be a full-width banner rather
            // than a seventh tile.
            //
            // The Library loses least by giving up the slot: the search field
            // above submits straight into it, so it keeps a route on the same
            // screen. Quick Think has no other door.
            if store.settings.eventHasRoleplay {
                BrowseCard(title: "Quick Think",
                           caption: quickThinkCaption,
                           systemImage: "brain.head.profile",
                           count: nonZero(max(0, store.settings.quickThinkGoal - dash.quickThinkToday))) {
                    showingQuickThink = true
                }
                .appearIn(11, distance: 10)
            } else {
                BrowseCard(title: "Library",
                           caption: "\(dash.questionBankCount) questions",
                           systemImage: "square.grid.2x2.fill") { pushLibrary = true }
                    .appearIn(11, distance: 10)
            }
        }
    }

    private var quickThinkCaption: String {
        let left = max(0, store.settings.quickThinkGoal - dash.quickThinkToday)
        return left == 0 ? "goal met" : "\(left) to go"
    }

    private func countCaption(_ count: Int, _ noun: String) -> String {
        count == 1 ? "1 \(noun)" : "\(count) \(noun)s"
    }

    /// A count of zero is not a badge worth drawing — the card falls back to
    /// the chevron, which is the same affordance rule the tiles used: a number
    /// means it launches something, a chevron means it takes you somewhere.
    private func nonZero(_ value: Int) -> Int? {
        value > 0 ? value : nil
    }

    private var footerNote: some View {
        Text("Practice questions in this app are sample study questions, not official DECA Ontario exam content.")
            .font(.appCaption)
            .foregroundStyle(Palette.textTertiary)
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
            .padding(.top, 4)
    }

    // MARK: - Launchers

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
        let built = store.sessions.build(.daily(cluster: cluster, count: remaining))
        guard !built.questions.isEmpty else { return }
        session = SessionPayload(session: built)
    }

    private func startReviewDue() {
        guard dash.dueForReview > 0 else { return }
        var options = SessionOptions(mode: .reviewDue, cluster: cluster, count: 20)
        options.cluster = cluster
        let built = store.sessions.build(options)
        guard !built.questions.isEmpty else { return }
        session = SessionPayload(session: built)
    }

    private func startBookmarked() {
        guard dash.bookmarkedQuestions > 0 else { return }
        let built = store.sessions.build(SessionOptions(mode: .bookmarked,
                                                        cluster: cluster,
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
