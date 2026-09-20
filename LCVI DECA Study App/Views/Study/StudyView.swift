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
    @Environment(\.glassReduceMotion) private var reduceMotion

    @State private var session: SessionPayload?
    @State private var showingCramSetup = false
    @State private var showingQuickThink = false
    @State private var pushMistakes = false
    @State private var pushMock = false
    @State private var pushRoleplay = false
    @State private var pushLibrary = false
    @State private var showCoinGuide = false
    @State private var searchText = ""

    private var dash: DashboardState { store.dashboard }
    /// What the student is preparing for — read for display.
    private var track: StudyTrack { store.settings.track }
    /// What to filter content by, nil for the combined exam — read for
    /// selection. Keeping the two apart is what stops a combined-exam student
    /// being quietly narrowed back to one cluster.
    private var selectionCluster: DECACluster? { store.settings.selectionCluster }

    var body: some View {
        NavigationStack {
            ScrollViewReader { scroller in
            ScrollView {
                // One even rhythm rather than the header/peer/section
                // hierarchy the old column needed. There is only one group
                // here now — the grid — so a section gap would be separating
                // it from nothing. The day hero is the single exception: it
                // floats where everything around it is carded, so it pads
                // itself out to a section gap rather than reading as wedged.
                VStack(spacing: 22) {
                    brandRow.appearIn(0)
                    eventRow.appearIn(1)
                    progressHero.appearIn(2).guideAnchor(.goalCard)
                        .id(GuideTarget.goalCard)
                    streakRow.appearIn(3)
                    focusCard.appearIn(4)
                    searchRow.appearIn(5)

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
            // `coins - awaiting` rather than `coins`: the balance is already
            // banked, this is the figure catching up as the coins land.
            CreditsPill(credits: store.settings.coins - store.coinsAwaitingCollection) {
                showCoinGuide = true
            }
            .coinWalletAnchor()
        }
    }

    /// What the student is training for, and what it will score them on.
    ///
    /// The event is the whole reason a student is in the app and Study is where
    /// they arrive, so this is the first thing under the wordmark. It carries
    /// the components the catalogue models per level — the one piece of genuine
    /// competition data the app held and never showed outside the picker.
    private var eventRow: some View {
        CompetitionStrip(event: store.settings.event,
                         track: track) {
            store.requestedTab = .settings
        }
    }

    /// The indicator this student is weakest at, and a button that drills it.
    ///
    /// Indicators are what a DECA exam is assembled from, so "the one you are
    /// worst at" is the most useful single thing the app knows. Falls back to
    /// the day's practice before there is enough history to name one.
    @ViewBuilder
    private var focusCard: some View {
        if let weakest = dash.weakestIndicator {
            FocusCard(code: "PERFORMANCE INDICATOR \(weakest.code)",
                      text: weakest.text,
                      mastery: weakest.masteryScore,
                      detail: "\(weakest.timesCorrect) of \(weakest.timesAnswered) correct · \(MasteryBand.title(score: weakest.masteryScore, answered: weakest.timesAnswered))",
                      actionTitle: "Drill",
                      systemImage: track.symbol,
                      action: startWeakest)
        } else {
            FocusCard(code: "START HERE",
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

    /// Searching the bank is a real need in a study app — a student looking
    /// for "channel management" should not have to remember which mode it
    /// lives under. Submitting opens the Library, which is what searches it.
    private var searchRow: some View {
        SearchField(placeholder: "search questions and indicators...", text: $searchText)
            .onSubmit { pushLibrary = true }
    }

    /// Nothing is drawn for this any more. `StreakBadge` pulsed its flame when
    /// the count changed and went with the layout change, and `StreakFlame`
    /// burns continuously instead — §6's point being that a flame which only
    /// moves when the number does is a picture of a flame. The pending value
    /// still has to be cleared or it is handed back on every launch forever.
    private func acknowledgeStreak() {
        guard store.pendingStreakCelebration != nil, store.fullScreenLayers == 0 else { return }
        store.pendingStreakCelebration = nil
    }

    // MARK: - Features

    /// The two cards the reference runs directly under its section heading.
    /// The streak is the left one because it is the thing with a run attached
    /// to it — the reference's "1 for 20 Days" is the same idea.
    /// **One line where two 210pt cards were.**
    ///
    /// The pair cost a quarter of the screen — 31% of an iPhone 8's — to carry
    /// two integers, and one of them was drawn twice: the "Due now" card read
    /// `dash.dueForReview`, used `arrow.triangle.2.circlepath` and called
    /// `startReviewDue`, which is exactly the grid's "Review Due" card one
    /// scroll below. A 210pt panel and a browse card were the same control.
    ///
    /// The streak card did not act at all — it navigated to Progress, where the
    /// streak now has a real home as the calendar's track. So the two halves are
    /// not the same kind of thing and no longer look like it: **the run is
    /// status and the queue is a control.** A pill beside a line of text is a
    /// shortcut; a second 210pt card was a duplicate.
    ///
    /// It sits directly under the day hero because the hero is *today* and this
    /// is the run of days — §6 keeps those apart deliberately, and adjacent is
    /// not the same as merged.
    private var streakRow: some View {
        HStack(spacing: Metrics.stackSpacing) {
            HStack(spacing: 6) {
                StreakFlame(size: 30, streak: dash.streak.current)

                // The run is a figure, so it is set as one. It was a sentence
                // at body size twice over and read as a caption both times —
                // giving a number the size of a number is what "bigger" was
                // actually asking for, and it costs less width than the
                // sentence did: "365" over "day streak" is 83.6pt at 134%
                // against "No streak yet" at 141.6pt.
                //
                // `numeric` rather than the serif the day hero sets its count
                // in: the hero sits directly above this, and two large serif
                // figures in one column compete for the same job.
                // **Negative, and the line boxes are why.** Manrope's box is
                // 1.366 em, so a 28pt figure reserves 38.2pt for 20.2pt of
                // digit and the rest is leading — at `spacing: 0` the caption
                // sat **11.6pt** below its own figure, measured off a
                // screenshot and predicted at 12.9 from the font's own metrics.
                // A number and its noun are one object; that gap made them two.
                // -7 brings it to about 5, which is what §6 settled the day
                // hero's figure-to-caption gap at, so the two agree.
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

            // Only when there is something to review. A pill reading "Nothing
            // due" is a control that cannot be used, which the old card drew
            // anyway at full size.
            if dash.dueForReview > 0 {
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
        }
        // **The two halves sit together and the empty space goes to the end.**
        // A `Spacer` between them put the pill against the trailing wall, which
        // measured **133pt of a 283pt row — 47% of it** at a two-day streak, and
        // was reported as looking wrong twice. Emptiness at the *end* of a row
        // is what a short line always has; emptiness in the *middle* of one
        // reads as a gap, and that is the whole difference.
        //
        // **The reason this was not done the first time turned out to be wrong,
        // and it is worth recording which.** The objection was that closing the
        // gap means centring the pair, and that the pair would then shift as the
        // streak grew. Measured: "day streak" is **62.4pt** and the figure
        // column takes the wider of the label and the digits, so the column is
        // pinned at 62.4 for every streak up to **999 days** — "365" is 49.8.
        // Nothing moves. Leading is still the choice, because the flame then
        // lines up with the gutter every other leading edge on the screen uses,
        // but the objection did not survive a measurement.
        //
        // `stackSpacing` rather than a new number: §5 reserves it for peers
        // inside one group, and a run and its queue are two peers on one line.
        .frame(maxWidth: .infinity, alignment: .leading)
        // Past `Metrics.rowMinHeight` now, because this stopped being a row of
        // text: a 28pt `numeric` line box is 38pt and the caption under it adds
        // 18, so 56 would have clipped the pair against its own neighbours.
        // Still a minimum rather than a fixed height, so it grows at the
        // accessibility text sizes.
        .frame(minHeight: 64)
    }

    /// A zero reads correctly on the glass — "0" over "day streak" is a count
    /// with its noun, and the row keeps its shape rather than swapping a figure
    /// for a sentence. Spoken straight through it does not, so VoiceOver gets
    /// the sentence instead.
    private var streakLabel: String {
        let run = dash.streak.current
        return run == 0 ? "No day streak yet" : "\(run) day streak"
    }

    // MARK: - Ways to study

    /// Every mode, visible, grouped the way the competition is.
    ///
    /// This was one flat grid under "Ways to study", which was honest and
    /// generic: it described the app rather than the thing the app is for. A
    /// DECA event is scored in components — an exam, a roleplay, or both — and
    /// the strip at the top of this screen now names which ones this student
    /// gets. Those are the headings, so the grid answers the strip.
    ///
    /// **This is not the return of the segments.** Those were three tabs of
    /// four slots each, and the slot count was the problem: padding them out
    /// put Library and Mistakes in twice and pointed "Custom" and "Exam Cram"
    /// at the same sheet. Structure drove content. These are two plain headed
    /// groups of whatever they actually contain, both even, nothing hidden
    /// behind a control.
    ///
    /// The roleplay group appears only for events whose competition scores one
    /// — the catalogue knows, so the home screen does not push work that will
    /// never be marked — and for those students the exam group stands alone
    /// without a heading that implies a missing sibling.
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
                           caption: "\(dash.questionBankCount) questions to browse",
                           systemImage: "square.grid.2x2") { pushLibrary = true }
                .appearIn(9 + examCards.count + roleplayCards.count, distance: 10)
        }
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

    /// What prepares a student for the written component.
    ///
    /// "Cluster exam" rather than "Mock Exams": that is what the paper is
    /// called on the day, on the score report and in every conversation a
    /// competitor has about it. The app was using the generic revision-app word
    /// for the one thing the student already has a name for.
    private var examCards: [SessionCard] {
        [
            SessionCard(title: "Daily practice",
                        caption: dash.today.goalMet ? "goal met" : "\(max(0, store.settings.dailyGoal - dash.today.answered)) to go",
                        symbol: "bolt", count: nonZero(store.settings.dailyGoal - dash.today.answered),
                        action: startDaily),
            SessionCard(title: "Review Due", caption: countCaption(dash.dueForReview, "question", plural: "questions"),
                        symbol: "arrow.triangle.2.circlepath", count: nonZero(dash.dueForReview),
                        action: startReviewDue),
            SessionCard(title: "Mistakes", caption: countCaption(dash.openMistakes, "open"),
                        symbol: "book.closed", count: nonZero(dash.openMistakes),
                        action: { pushMistakes = true }),
            SessionCard(title: "Bookmarks", caption: countCaption(dash.bookmarkedQuestions, "saved"),
                        symbol: "bookmark", count: nonZero(dash.bookmarkedQuestions),
                        action: startBookmarked),
            SessionCard(title: "Cluster Exam", caption: "timed, like the real one", symbol: "doc.text",
                        count: nil, action: { pushMock = true }),
            SessionCard(title: "Exam Cram", caption: "beat the clock", symbol: "timer",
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

    /// Pluralises the noun, and only when the caller passes one.
    ///
    /// It used to append an "s" unconditionally, which was right for
    /// "questions" and produced "0 opens" and "0 saveds" on the two cards whose
    /// word is an adjective — Mistakes and Bookmarks describe what the count is
    /// *of*, not a thing there are several of. A nil plural means the word does
    /// not inflect.
    private func countCaption(_ count: Int, _ noun: String, plural: String? = nil) -> String {
        guard let plural else { return "\(count) \(noun)" }
        return count == 1 ? "1 \(noun)" : "\(count) \(plural)"
    }

    /// A count of zero is not a badge worth drawing — the card falls back to
    /// the chevron, which is the same affordance rule the tiles used: a number
    /// means it launches something, a chevron means it takes you somewhere.
    private func nonZero(_ value: Int) -> Int? {
        value > 0 ? value : nil
    }

    /// The disclaimer, and it now has to cover more than it did.
    ///
    /// It used to disclaim the *questions* only, which was the whole exposure
    /// when the app was a neutral grey study tool that happened to be about
    /// DECA. The app now carries DECA's colours, its vocabulary and a strip
    /// that reads like a competition credential — none of which is DECA's to
    /// own, and all of which adds up to a stronger impression of officialness
    /// than a sentence about question provenance answers.
    ///
    /// So the non-affiliation line leads, worded **verbatim** from
    /// `PrivacyPolicy.swift` so the two cannot drift apart, and the questions
    /// line follows it. Both facts on the screen a student opens first.
    private var footerNote: some View {
        VStack(spacing: 4) {
            Text("Glass is an independent study aid. It is not affiliated with, endorsed by, or sponsored by DECA Inc. or DECA Ontario.")
            Text("Practice questions are sample study questions, not official exam content.")
        }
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
