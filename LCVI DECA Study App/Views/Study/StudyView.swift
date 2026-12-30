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
    @State private var pushReview = false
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
                VStack(spacing: 0) {
                    topRow.appearIn(0)
                        .padding(.horizontal, 8)
                    Text(today.title)
                        .font(.appPlainTitle)
                        .tracking(-0.9)
                        .foregroundStyle(Palette.textPrimary)
                        .axLineLimit(1)
                        .axScale(0.7)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .accessibilityAddTraits(.isHeader)
                        .padding(.horizontal, 8)
                        .padding(.top, 22)
                        .padding(.bottom, 16)
                        .appearIn(1)

                    if track == .undecided {
                        // Choosing a cluster is the one setup step still open.
                        QuizEntryCard(detail: "Answer 8 short questions to see your top 3 clusters. Until you choose, practice mixes all six.") {
                            showingClusterQuiz = true
                        }
                        .appearIn(1)
                        .guideAnchor(.clusterQuiz)
                        .id(GuideTarget.clusterQuiz)
                        .padding(.bottom, 4)
                    }

                    if dash.questionBankCount == 0 {
                        EmptyStateView(systemImage: "tray",
                                       title: "No questions yet",
                                       message: "Add or import a question bank to start practising.",
                                       actionTitle: "Add questions") {
                            store.openQuestionBankManager()
                        }
                        .appCard()
                        .appearIn(2)
                    } else {
                        TodayCard(today: today, action: startDaily)
                            .appearIn(2)
                            .guideAnchor(.goalCard)
                            .id(GuideTarget.goalCard)
                            .padding(.bottom, 4)
                    }

                    PlainList(rows: rows)
                        .appearIn(3)
                        .guideAnchor(.waysToStudy)
                        .id(GuideTarget.waysToStudy)

                    footerNote.appearIn(4)
                        .padding(.top, 28)
                }
                .scrollOffsetProbe()
                // 12 for the cards. Words outside them sit 8 further in, on
                // the 20pt line every other tab's titles use.
                .padding(.horizontal, 12)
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
        }
        .onChange(of: store.pendingStreakCelebration) { _ in acknowledgeStreak() }
        #if DEBUG
        .onChange(of: store.previewQuestionKey) { _ in consumePreviewQuestion() }
        #endif
    }

    // MARK: - Header and the day

    /// The mark, the streak and the coin balance.
    private var topRow: some View {
        HStack(spacing: 0) {
            Text("G")
                .font(.custom(AppType.wordmark, fixedSize: 26))
                .foregroundStyle(Palette.textPrimary)
                .accessibilityLabel("Glass")
            Spacer(minLength: 12)
            AdaptiveStack(horizontalSpacing: 18, verticalSpacing: 8, verticalAlignment: .trailing) {
                streak
                coins
            }
        }
        .frame(minHeight: 44)
    }

    private var streak: some View {
        let run = dash.streak.current
        return HStack(spacing: 5) {
            StreakFlame(size: 24, streak: run)
            Text("\(run) day\(run == 1 ? "" : "s")")
                .font(.appBodyMedium)
                .monospacedDigit()
                .foregroundStyle(Palette.textPrimary)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(run == 0 ? "No day streak yet" : "\(run) day streak")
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
                CoinFace(size: 22)
                Text(balance.formatted())
                    .font(.appBodyMedium)
                    .monospacedDigit()
                    .foregroundStyle(Palette.textPrimary)
            }
            .hitOutset(visibleHeight: 24)
        }
        .buttonStyle(PressableButtonStyle(scale: 0.95, haptic: false))
        .accessibilityLabel("\(balance) coins")
        .accessibilityHint("Shows how coins are earned")
        .coinWalletAnchor()
        .guideAnchor(.coins)
        .id(GuideTarget.coins)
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
        var list = [
            PlainRow(title: "Review", value: reviewValue) { pushReview = true },
            PlainRow(title: "Cluster exam", value: examValue) { pushMock = true }
        ]
        if store.settings.eventHasRoleplay {
            let left = today.quickThinksLeft
            list.append(PlainRow(title: "Roleplay",
                                 value: dash.roleplayCount == 0 ? "Not tried yet" : "\(dash.roleplayCount.formatted()) done") {
                pushRoleplay = true
            })
            // On Study rather than in the Library because it counts toward
            // the day: a goal a student cannot see is one they miss.
            list.append(PlainRow(title: "Quick Think",
                                 value: left == 0 ? "Done today" : "\(left) to go") {
                showingQuickThink = true
            })
        }
        list.append(PlainRow(title: "Library",
                             value: "\(dash.questionBankCount.formatted()) questions") {
            pushLibrary = true
        })
        return list
    }

    private var reviewValue: String {
        if dash.dueForReview > 0 { return "\(dash.dueForReview.formatted()) due" }
        if dash.openMistakes > 0 {
            return "\(dash.openMistakes.formatted()) mistake\(dash.openMistakes == 1 ? "" : "s")"
        }
        return "Nothing due"
    }

    private var examValue: String {
        guard let score = dash.lastMockScore else { return "Not tried yet" }
        return "\(Int(score.rounded()))% last time"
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
