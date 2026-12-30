//
//  AppStore.swift
//  LCVI DECA Study App
//
//  The single coordination point: owns persistence, every service, and the
//  derived numbers the dashboard reads. All work is local and synchronous.
//

import Combine
import CoreData
import Foundation
import SwiftUI

/// Something worth celebrating, surfaced as an overlay.
enum AppEvent: Identifiable, Equatable {
    case goalCompleted(streak: Int)
    case freezeEarned(total: Int)
    case achievement(AchievementDefinition)

    var id: String {
        switch self {
        case .goalCompleted:              return "goal"
        case .freezeEarned:               return "freeze"
        case .achievement(let def):       return "achievement-\(def.code)"
        }
    }
}

/// Everything the Today tab and widgets display.
struct DashboardState: Equatable {
    var today = DailyProgressSnapshot(dayKey: "", answered: 0, correct: 0, goal: 10,
                                      goalMet: false, secondsStudied: 0)
    var streak = StreakState()
    var dueForReview = 0
    var openMistakes = 0
    var mistakesMastered = 0
    var totalQuestionsAnswered = 0
    var overallAccuracy: Double = 0
    var questionBankCount = 0
    var bookmarkedQuestions = 0
    var mockExamCount = 0
    var lastMockScore: Double? = nil
    var roleplayCount = 0
    var quickThinkCount = 0
    /// Quick Thinks completed today; the second daily goal's numerator.
    var quickThinkToday = 0
    var quickThinkGoal = 1
    var quickThinkGoalMet: Bool { quickThinkToday >= max(1, quickThinkGoal) }
    var achievementsUnlocked = 0
    var weakestIndicator: IndicatorStat? = nil
}

@MainActor
final class AppStore: ObservableObject {

    // Infrastructure
    let persistence: PersistenceController
    var context: NSManagedObjectContext { persistence.viewContext }

    // Preferences
    let settings: UserSettings
    let streakStore: StreakStore

    // Services
    let bank: QuestionBankService
    let sr: SpacedRepetitionService
    let mistakes: MistakeNotebookService
    let indicators: PerformanceIndicatorService
    let sessions: PracticeSessionService
    let mocks: MockExamService
    /// The exam left part way through, and what finished ones add.
    let exams: ExamStore
    let recordings: RecordingStore
    let streaks: StreakService
    let achievements: AchievementService
    let notifications: NotificationService
    let importExport: ImportExportService
    let ai: FoundationModelFeedbackService
    /// Second AI tier for devices Apple Intelligence does not reach.
    /// Nothing downloads unless the student asks for it.
    let localModel: LocalModelService

    // Derived state
    @Published private(set) var dashboard = DashboardState()
    @Published var eventQueue: [AppEvent] = []
    /// How many full-screen flows are currently presented. A `fullScreenCover`
    /// draws above anything the root view can, so celebrations have to be
    /// hosted by the top-most layer rather than always by the root.
    @Published var fullScreenLayers = 0
    /// Set when the user taps a widget or a shortcut into a specific flow.
    @Published var pendingDeepLink: DeepLink? = nil

    #if DEBUG
    /// One question requested by a screenshot capture launch.
    @Published var previewQuestionKey: String? = nil
    #endif

    /// A streak celebration queued until no full-screen session covers Study.
    @Published var pendingStreakCelebration: Int? = nil

    /// Something went well enough to ask for a rating once the student is back
    /// on a tab. Not persisted: a moment that has passed is not asked about.
    var wantsReview = false

    /// Earned coins waiting for the collection animation. The stored balance is
    /// already current, so this temporary value is not persisted.
    @Published var coinsAwaitingCollection = 0

    // MARK: Navigation intents
    //
    // RootView consumes tab requests; destination screens consume their own pushes.

    /// A tab some screen wants selected. RootView consumes and clears it.
    @Published var requestedTab: AppTab? = nil
    /// Settings should push the Question Bank Manager when it next appears.
    @Published var wantsQuestionBank = false
    /// You should push Settings, or the Shop, when it next appears.
    @Published var wantsSettings = false
    @Published var wantsShop = false
    /// Study should push the Mistake Notebook when it next appears.
    @Published var wantsMistakeNotebook = false
    /// Study should push Mock Exams when it next appears.
    @Published var wantsMockExam = false
    /// The guided tour overlay. Fired automatically the moment onboarding
    /// hands over, and replayable from Settings.
    @Published var showGuide = false
    /// The profile ticket, drawn over everything at the root.
    @Published var showProfile = false
    /// How coins are earned, opened from Study's balance and drawn at the
    /// root so it covers the tab bar like the other full-app overlays.
    @Published var showCoinGuide = false
    /// The update's "What's new", drawn over everything at the root. Asked
    /// once at launch after an update; opened straight to the list from
    /// Settings, which is what `whatsNewFromSettings` records.
    @Published var showWhatsNew = false
    var whatsNewFromSettings = false
    /// The tour stop currently on stage. Study watches this and scrolls the
    /// element into view before the spotlight lands on it.
    @Published var guideFocus: GuideTarget? = nil

    /// One tap from any "no questions yet" state to the place that fixes it.
    func openQuestionBankManager() {
        wantsQuestionBank = true
        openSettings()
    }

    func openSettings() {
        wantsSettings = true
        requestedTab = .progress
    }

    func openShop() {
        wantsShop = true
        requestedTab = .progress
    }

    func openMistakeNotebook() {
        wantsMistakeNotebook = true
        requestedTab = .study
    }

    func openMockExams() {
        wantsMockExam = true
        requestedTab = .study
    }
    /// Shown on every cold launch. Not persisted; a fresh process means a
    /// fresh reveal, and Settings can re-arm it.
    @Published var showIntro = true

    // MARK: Bunny companion

    /// The last thing worth a reaction, and a counter that changes on every
    /// one. The counter exists because the same event twice in a row must
    /// still re-fire the sprite; two correct answers should not leave the
    /// face stuck on the first one.
    @Published private(set) var bunnyEvent: BunnyEvent?
    @Published private(set) var bunnyToken: Int = 0

    /// Consecutive answers of the same kind: positive for correct, negative
    /// for wrong, reset by the other outcome. Not persisted; a run is a thing
    /// that is happening now, and one that survived a relaunch would have the
    /// companion reacting to a session the student has forgotten.
    private var answerRun = 0

    /// Cheap and safe to call from anywhere: it does nothing at all unless the
    /// companion has been bought, so call sites do not each have to check.
    func react(_ event: BunnyEvent) {
        guard settings.ownedAppItemIDs.contains(BunnyCompanion.itemID) else { return }
        bunnyEvent = event
        bunnyToken &+= 1
    }

    /// `UserSettings` publishes its own changes. Without forwarding them,
    /// anything observing `AppStore` (which is every screen) never hears about
    /// a preference change and silently fails to redraw.
    private var settingsBridge: AnyCancellable?

    /// Attaches the local coach as soon as its model download finishes.
    private var localModelBridge: AnyCancellable?

    /// Widget entry points. Each one lands on Study, which owns every launcher
    /// they need; `onOpenURL` switches to Study before setting one.
    enum DeepLink: Equatable {
        case dailyPractice
        case examCram
        case reviewDue
        case mistakes
        case quickThink
    }

    init(inMemory: Bool = false) {
        let persistence = PersistenceController(inMemory: inMemory)
        self.persistence = persistence

        let settings = UserSettings()
        self.settings = settings
        let streakStore = StreakStore()
        self.streakStore = streakStore

        let ctx = persistence.viewContext
        let bank = QuestionBankService(context: ctx)
        let sr = SpacedRepetitionService(context: ctx)
        let mistakes = MistakeNotebookService(context: ctx, bank: bank, sr: sr)
        let indicators = PerformanceIndicatorService(context: ctx)
        let sessions = PracticeSessionService(context: ctx, bank: bank, sr: sr,
                                              mistakes: mistakes, indicators: indicators)

        self.bank = bank
        self.sr = sr
        self.mistakes = mistakes
        self.indicators = indicators
        self.sessions = sessions
        self.mocks = MockExamService(context: ctx, bank: bank, indicators: indicators, sessions: sessions)
        self.exams = ExamStore(folder: inMemory ? nil : ExamStore.defaultFolder)
        self.recordings = RecordingStore(folder: inMemory
            ? FileManager.default.temporaryDirectory.appendingPathComponent("Recordings-\(UUID().uuidString)", isDirectory: true)
            : RecordingStore.defaultFolder)
        self.streaks = StreakService(context: ctx, store: streakStore)
        self.achievements = AchievementService(context: ctx)
        self.notifications = NotificationService()
        self.importExport = ImportExportService(context: ctx, bank: bank)
        self.ai = FoundationModelFeedbackService()
        self.localModel = LocalModelService()

        self.ai.userEnabled = settings.aiEnabled
        Haptics.enabled = settings.hapticsEnabled
        Haptics.strength = settings.hapticStrength
        SoundEffects.enabled = settings.soundEnabled

        // The seed pass decodes all 15,000 bundled questions before the
        // first frame, so it runs only when there is something to do: a new
        // content version, or a store with no questions in it (a fresh
        // install, or a database the recovery path had to rebuild).
        let needsSeed = settings.seededVersion < QuestionBankService.seedVersion
            || bank.questionCount() == 0
        if needsSeed {
            let isUpgrade = settings.seededVersion > 0
                && settings.seededVersion < QuestionBankService.seedVersion
            if isUpgrade {
                // Before the insert, so it rewrites only the rows the previous
                // version left (600 for a 1.0 student) rather than the new
                // ones as well.
                bank.refreshSampleContent()
            }
            bank.seedIfNeeded()
            settings.seededVersion = max(settings.seededVersion, QuestionBankService.seedVersion)
        }
        repairExamMistakesIfNeeded()
        streaks.reconcile()
        refresh()

        settingsBridge = settings.objectWillChange.sink { [weak self] _ in
            self?.objectWillChange.send()
        }

        // Only the settled states. Progress ticks fire this publisher many
        // times a second during an 808 MB download, and re-running the sync on
        // each one would detach and re-check for no reason.
        localModelBridge = localModel.$state
            .filter { !$0.isBusy }
            .removeDuplicates()
            .sink { [weak self] _ in
                guard let self else { return }
                self.syncLocalCoach()
                self.ai.refreshAvailability()
                self.objectWillChange.send()
            }
    }

    // MARK: - Lifecycle

    func onAppear() {
        ai.userEnabled = settings.aiEnabled
        syncLocalCoach()
        ai.refreshAvailability()
        streaks.reconcile()
        refresh()
        Haptics.prepare()
        SoundEffects.prepare()
        // Also moves a 1.0 install's repeating reminder onto the daily window.
        Task { await syncNotifications() }
        reconcileHomeScreenIcon()
    }

    func onForeground() {
        streaks.reconcile()
        refresh()
        syncLocalCoach()
        ai.refreshAvailability()
        // Rolls the reminder window forward and picks up a change to
        // notifications made in iOS Settings while the app was away.
        Task { await syncNotifications() }
    }

    /// Frees the local model's weights. ~1 GB held across a suspend is the
    /// fastest way to be jetsammed on a 4 GB phone, and the engine reloads
    /// lazily on the next request anyway.
    func onBackground() {
        ai.unloadLocalCoach()
    }

    /// Hands the downloaded model to the AI service, or takes it away again if
    /// the student deleted it. This is what makes the download produce
    /// behaviour; before it, `LocalCoachEngine` had no constructor anywhere in
    /// the app and the 808 MB did nothing at all.
    private func syncLocalCoach() {
        if LocalModelService.isModelPresent {
            ai.attachLocalCoach(modelURL: LocalModelService.modelURL)
        } else {
            ai.detachLocalCoach()
        }
    }

    /// Puts the Home Screen icon back in step with the Shop's selection.
    /// Earlier builds reset the selection on Erase everything and the reset
    /// codes without touching the Home Screen, and an icon change can fail
    /// after the selection is saved. Either way the Shop marks one icon "In
    /// use" while iOS shows another.
    private func reconcileHomeScreenIcon() {
        let app = UIApplication.shared
        guard app.supportsAlternateIcons else { return }
        let id = settings.appIconID
        let expected: String?
        if id == "icon.default" {
            expected = nil
        } else if let item = AppCosmeticCatalogue.item(id: id), item.kind == .icon, !item.isPack {
            expected = id
        } else {
            // Not an icon iOS knows. The Shop repairs the selection itself.
            return
        }
        guard app.alternateIconName != expected else { return }
        // iOS refuses an icon change until the app is active, and launch is
        // still inside that transition.
        DispatchQueue.main.asyncAfter(deadline: .now() + 1) {
            guard app.applicationState == .active, app.alternateIconName != expected else { return }
            app.setAlternateIconName(expected) { _ in }
        }
    }

    // MARK: - Cluster quiz

    /// Applies a finished cluster quiz from Study or Settings. Onboarding
    /// holds its own copy until the student finishes setup, and goes through
    /// the same `ClusterQuiz.outcome`.
    func applyClusterQuiz(cluster: DECACluster, event: DECAEvent?) {
        let result = ClusterQuiz.outcome(cluster: cluster, event: event,
                                         currentEventCode: settings.eventCode)
        settings.track = result.track
        settings.eventCode = result.eventCode
        refresh()
    }

    /// The standalone event quiz either chooses an event or leaves it undecided.
    func applyEventQuiz(cluster: DECACluster, event: DECAEvent?) {
        settings.track = event?.recommendedStudyTrack ?? .cluster(cluster)
        settings.eventCode = event?.code ?? ""
        refresh()
    }

    /// "I haven't decided yet" from Settings. The event goes too: an event
    /// belongs to a cluster, so keeping one would contradict the answer.
    func markClusterUndecided() {
        settings.track = .undecided
        settings.eventCode = ""
        refresh()
    }

    // MARK: - Derived state

    func refresh() {
        var state = DashboardState()
        state.today = streaks.snapshot(goal: settings.dailyGoal)
        state.streak = streakStore.state
        state.dueForReview = bank.reviewableCount(of: sr.dueQuestionIDs(),
                                                  cluster: settings.selectionCluster)
        state.openMistakes = mistakes.openMistakeCount()
        state.mistakesMastered = mistakes.masteredCount()
        state.totalQuestionsAnswered = sr.totalAnswered()
        state.overallAccuracy = sr.overallAccuracy()
        state.questionBankCount = bank.questionCount()
        state.bookmarkedQuestions = bank.bookmarkedCount(cluster: settings.selectionCluster)
        state.mockExamCount = mocks.attemptCount()
        state.lastMockScore = mocks.summaries(limit: 1).first?.scorePercent
        state.roleplayCount = context.count(entity: AppModel.entityNames.roleplayResponse)
        state.quickThinkCount = context.count(entity: AppModel.entityNames.quickThink)
        state.quickThinkToday = quickThinkCountToday()
        state.quickThinkGoal = settings.quickThinkGoal
        state.achievementsUnlocked = achievements.unlockedCount()
        state.weakestIndicator = indicators.weakest(cluster: settings.selectionCluster, limit: 1).first
        dashboard = state

        publishWidgetSnapshot(state)
    }

    private func publishWidgetSnapshot(_ state: DashboardState) {
        // The Quick Think goal is published as 0 when the student's event has
        // no roleplay component, which is how the widget knows to hide that
        // dial entirely rather than draw a permanently-complete 0/0 ring.
        // Same predicate the Study screen uses, so the two cannot disagree.
        let publishesQuickThink = settings.eventHasRoleplay

        WidgetDataService.write(WidgetSnapshot(
            clusterShortName: settings.track.shortName,
            answeredToday: state.today.answered,
            goal: state.today.goal,
            streak: state.streak.current,
            freezes: state.streak.freezes,
            dueForReview: state.dueForReview,
            updatedAt: Date(),
            // A code the catalogue does not know (a removed event, a restored
            // backup) would print on the widget as a bare string.
            eventCode: settings.event?.code ?? "",
            quickThinkToday: state.quickThinkToday,
            quickThinkGoal: publishesQuickThink ? state.quickThinkGoal : 0,
            openMistakes: state.openMistakes,
            accuracy: state.overallAccuracy,
            totalAnswered: state.totalQuestionsAnswered,
            bookmarked: state.bookmarkedQuestions,
            achievements: state.achievementsUnlocked,
            lastMockScore: state.lastMockScore.map { Int($0.rounded()) },
            weakestCode: state.weakestIndicator?.code ?? "",
            weakestText: state.weakestIndicator?.text ?? "",
            // The raw cluster avoids parsing a display name. An install-specific
            // salt gives each student a different tip order.
            clusterKey: settings.track.storageID,
            tipSalt: settings.tipSalt,
            // Lets the widget lapse a streak at midnight the way the app does.
            lastCompletedDayKey: state.streak.lastCompletedDayKey ?? ""
        ))
    }

    // MARK: - The single answer pipeline

    /// Everything that happens when a question is answered anywhere in the app.
    func recordAnswer(question presentedQuestion: QuestionData,
                      selectedIndex presentedSelection: Int,
                      seconds: Double,
                      sessionID: UUID?,
                      mode: PracticeMode,
                      guessed: Bool = false,
                      countsTowardDailyGoal: Bool = true) {
        // Convert the displayed shuffle back to the bank's canonical order.
        let question = presentedQuestion.canonical()
        let selectedIndex = presentedQuestion.canonicalIndex(for: presentedSelection)

        let isCorrect = selectedIndex == question.correctIndex

        // A right answer straight after its own explanation, or one the student
        // says was a guess, is worth asking about again tomorrow. It earns no
        // mastery and stays in the notebook.
        let held = isCorrect && (mode.isRetry || guessed)
        sr.record(questionID: question.id, correct: isCorrect, held: held)
        if !held {
            indicators.recordAnswer(indicators: question.performanceIndicators,
                                    cluster: question.cluster,
                                    correct: isCorrect)
        }

        if held {
            // Nothing: see above.
        } else if isCorrect {
            mistakes.recordCorrect(questionID: question.id)
        } else {
            mistakes.recordMistake(question: question, selectedIndex: selectedIndex)
        }

        if let sessionID {
            sessions.recordAnswer(sessionID: sessionID,
                                  question: question,
                                  selectedIndex: selectedIndex,
                                  isCorrect: isCorrect,
                                  seconds: seconds)
        }

        // Coins are minted here and nowhere else that a student can reach, so
        // the only way to earn is to answer. 1 for the attempt keeps a hard
        // question from paying nothing; 2 more for correct keeps guessing from
        // paying the same as knowing.
        settings.award(isCorrect ? CoinRate.correctAnswer : CoinRate.answer)

        answerRun = isCorrect ? max(0, answerRun) + 1 : min(0, answerRun) - 1
        react(isCorrect ? .correctAnswer(run: answerRun)
                        : .wrongAnswer(run: -answerRun))

        if countsTowardDailyGoal {
            let outcome = streaks.recordAnswers(count: 1,
                                                correct: isCorrect ? 1 : 0,
                                                seconds: seconds,
                                                goal: settings.dailyGoal)
            handle(outcome)
        }
        refresh()
    }

    /// Records a completed session and evaluates achievements.
    func finishPracticeSession(sessionID: UUID?,
                               mode: PracticeMode,
                               questionCount: Int,
                               correctCount: Int,
                               seconds: Double) {
        if let sessionID {
            sessions.finishSession(sessionID: sessionID,
                                   questionCount: questionCount,
                                   correctCount: correctCount,
                                   seconds: seconds)
        }
        // Same ordering rule as `finishMockExam`: the commoner event first so
        // an achievement unlocked by this session overwrites it.
        react(.sessionFinished)
        // Never ask for a rating off the back of a poor session.
        if questionCount > 0, Double(correctCount) / Double(questionCount) < 0.6 { wantsReview = false }
        evaluateAchievements()
        refresh()
    }

    /// A greeting when the app comes forward, so the corner is not static the
    /// moment you open it.
    func greetBunny() { react(.opened) }

    func handle(_ outcome: StreakOutcome) {
        if outcome.streakIncreased {
            // Queued, not celebrated here: the overlay for `goalCompleted`
            // covers this same moment, and two things firing at once would
            // read as one loud event rather than two clear ones. This waits
            // for the student to land back on Study.
            pendingStreakCelebration = outcome.newStreak
            if outcome.newStreak >= 7 { wantsReview = true }
        }
        if outcome.goalJustCompleted {
            settings.award(CoinRate.dailyGoal)
            react(.goalMet)
            enqueue(.goalCompleted(streak: outcome.newStreak))
            // Today's reminder is dropped the moment the work is done.
            Task { await syncNotifications() }
        }
        if outcome.freezeEarned {
            settings.award(CoinRate.streakMilestone)
            react(.streakMilestone)
            enqueue(.freezeEarned(total: streakStore.state.freezes))
        }
    }

    func evaluateAchievements() {
        let life = streaks.lifetime()
        let indicatorStats = indicators.stats()
        let exams = mocks.summaries()

        var context = AchievementContext()
        context.totalQuestionsAnswered = sr.totalAnswered()
        context.overallAccuracy = sr.overallAccuracy()
        context.practiceSessionsCompleted = sessions.completedSessionCount()
        context.currentStreak = streakStore.state.current
        context.longestStreak = streakStore.state.longest
        context.freezesEarned = streakStore.state.freezesEarnedTotal
        context.goalDays = life.goalDays
        let satExams = exams.filter { $0.questionCount >= 25 }
        context.mockExamsCompleted = satExams.count
        context.bestMockScore = satExams.map(\.scorePercent).max() ?? 0
        context.bestFullExamScore = exams.filter { $0.questionCount >= 100 }
            .map(\.scorePercent).max() ?? 0
        context.mistakesMastered = mistakes.masteredCount()
        context.roleplayPracticeCount = self.context.count(entity: AppModel.entityNames.roleplayResponse)
        context.quickThinkCount = self.context.count(entity: AppModel.entityNames.quickThink)
        context.examCramSessions = sessions.completedSessionCount(mode: .examCram)
        context.bestIndicatorMastery = indicatorStats.map(\.masteryScore).max() ?? 0
        context.masteredIndicators = indicatorStats.filter { $0.masteryScore >= 0.85 }.count
        context.clustersPractised = sessions.accuracyByCluster().values.filter { $0.total > 0 }.count

        let unlocked = achievements.evaluate(context)
        for definition in unlocked {
            settings.award(CoinRate.achievement(definition))
        }
        guard !unlocked.isEmpty else { return }
        react(.achievement)

        // A student with history behind them earns several of the new
        // achievements at once, the first time this runs after an update.
        // Every one is paid and recorded; only the two rarest are celebrated,
        // because a queue of eight full-screen badges is a wall, not a
        // reward. The rest are on the Achievements screen.
        let celebrated = unlocked
            .sorted { $0.tier > $1.tier }
            .prefix(2)
        for definition in celebrated {
            enqueue(.achievement(definition))
        }
    }

    func enqueue(_ event: AppEvent) {
        guard !eventQueue.contains(event) else { return }
        eventQueue.append(event)
    }

    func dismissCurrentEvent() {
        if !eventQueue.isEmpty { eventQueue.removeFirst() }
    }

    // MARK: - Roleplay & Quick Think

    @discardableResult
    func saveRoleplayResponse(prompt: RoleplayPromptData,
                              notes: String,
                              transcript: String,
                              scores: [RubricCategory: Int],
                              aiFeedback: String?,
                              prepSeconds: Double,
                              presentSeconds: Double) -> UUID {
        let id = UUID()
        let row = context.insert(CDRoleplayResponse.self, entity: AppModel.entityNames.roleplayResponse)
        row.id = id
        row.promptID = prompt.id
        row.date = Date()
        row.notes = notes
        row.transcript = transcript
        row.aiFeedback = aiFeedback
        row.cluster = prompt.cluster.rawValue
        row.indicators = ListCodec.encode(prompt.performanceIndicators)
        row.prepSeconds = prepSeconds
        row.presentSeconds = presentSeconds
        row.setScores(scores)
        try? context.save()

        indicators.recordRoleplay(indicators: prompt.performanceIndicators, cluster: prompt.cluster)
        evaluateAchievements()
        refresh()
        return id
    }

    func roleplayResponses(promptID: UUID? = nil) -> [CDRoleplayResponse] {
        let predicate = promptID.map { NSPredicate(format: "promptID == %@", $0 as CVarArg) }
        return context.fetchAll(CDRoleplayResponse.self,
                                entity: AppModel.entityNames.roleplayResponse,
                                predicate: predicate,
                                sort: [NSSortDescriptor(key: "date", ascending: false)])
    }

    /// Sessions logged since midnight. Counted with a predicate rather than
    /// a stored daily row: Quick Think has no equivalent of CDDailyProgress,
    /// and the table is small enough that a date filter is cheaper than a new
    /// entity and a migration.
    private func quickThinkCountToday() -> Int {
        let start = Calendar.current.startOfDay(for: Date())
        let request = NSFetchRequest<NSNumber>(entityName: AppModel.entityNames.quickThink)
        request.resultType = .countResultType
        request.predicate = NSPredicate(format: "date >= %@", start as NSDate)
        return (try? context.count(for: request)) ?? 0
    }

    @discardableResult
    func saveQuickThink(scenario: QuickThinkScenario,
                        response: String,
                        feedback: QuickThinkFeedback,
                        seconds: Double,
                        usedAI: Bool) -> UUID {
        let id = UUID()
        let row = context.insert(CDQuickThinkSession.self, entity: AppModel.entityNames.quickThink)
        row.id = id
        row.date = Date()
        row.scenarioID = scenario.id
        row.scenarioText = scenario.prompt
        row.response = response
        row.cluster = scenario.cluster.rawValue
        row.secondsSpent = seconds
        row.usedAI = usedAI
        row.feedback = [feedback.strongest, feedback.weakest, feedback.strongerAnswer]
            .filter { !$0.isEmpty }
            .joined(separator: "\n\n")
        try? context.save()
        // 'First Quick Think' and '25 Quick Thinks' read this row, so they are
        // checked here rather than at the next unrelated practice session.
        evaluateAchievements()
        refresh()
        return id
    }

    // MARK: - Mock exams

    /// 1.0 wrote a cluster exam's mistakes in the shuffled slots the exam
    /// displayed, so the notebook marked the wrong choice as the student's
    /// answer about three times in four. The exam's own results were always
    /// stored in the bank's order, and `finishMockExam` records its mistakes
    /// a moment after saving the attempt, so each affected entry can be
    /// re-pointed from the result of the attempt it came from. Runs once,
    /// and again after a 1.0 backup is restored, since that writes the old
    /// slots back.
    func repairExamMistakesIfNeeded(force: Bool = false) {
        let key = "repairedExamMistakeSlots.v1"
        let defaults = UserDefaults.standard
        guard force || !defaults.bool(forKey: key) else { return }
        defer { defaults.set(true, forKey: key) }

        let names = AppModel.entityNames
        let missed = context.fetchAll(CDMockResult.self, entity: names.mockResult,
                                      predicate: NSPredicate(format: "isCorrect == NO AND selectedIndex >= 0"))
        guard !missed.isEmpty else { return }
        var attemptDates: [UUID: Date] = [:]
        for attempt in context.fetchAll(CDMockAttempt.self, entity: names.mockAttempt) {
            if let id = attempt.id, let date = attempt.date { attemptDates[id] = date }
        }
        var byQuestion: [UUID: [(date: Date, result: CDMockResult)]] = [:]
        for result in missed {
            guard let question = result.questionID, let attempt = result.attemptID,
                  let date = attemptDates[attempt] else { continue }
            byQuestion[question, default: []].append((date, result))
        }

        var changed = false
        for mistake in context.fetchAll(CDMistake.self, entity: names.mistake) {
            guard let question = mistake.questionID, let missedAt = mistake.lastMissedAt,
                  let candidates = byQuestion[question] else { continue }
            let gap = { (entry: (date: Date, result: CDMockResult)) in abs(missedAt.timeIntervalSince(entry.date)) }
            guard let match = candidates.filter({ gap($0) < 120 }).min(by: { gap($0) < gap($1) }) else { continue }
            mistake.selectedIndex = match.result.selectedIndex
            mistake.correctIndex = match.result.correctIndex
            changed = true
        }
        if changed { try? context.save() }
    }

    /// A best score yet on a real-length paper, with an earlier one to beat.
    private func isPersonalBest(_ attemptID: UUID) -> Bool {
        let exams = mocks.summaries().filter { $0.questionCount >= 25 }
        guard let latest = exams.first(where: { $0.id == attemptID }), latest.scorePercent >= 60 else { return false }
        let earlier = exams.filter { $0.id != attemptID }.map(\.scorePercent).max()
        return earlier.map { latest.scorePercent > $0 } ?? false
    }

    func finishMockExam(config: MockExamConfig,
                        questions: [QuestionData],
                        selections: [UUID: Int],
                        flags: Set<UUID>,
                        elapsedSeconds: Double,
                        seconds: [Int] = []) -> UUID {
        let attemptID = mocks.saveAttempt(config: config,
                                          questions: questions,
                                          selections: selections,
                                          flags: flags,
                                          elapsedSeconds: elapsedSeconds)
        exams.save(ExamDetails(code: config.code, seconds: seconds), for: attemptID)
        exams.discardDraft()

        // Feed every answered question through the normal learning pipeline so
        // spaced repetition, indicator mastery and the notebook stay accurate.
        // `questions` are the shuffled copies the exam displayed, and
        // `selections` are keyed to those slots. Everything stored from here
        // on uses the bank's order, as `recordAnswer` does; the notebook
        // re-fetches the question from the bank and would otherwise mark a
        // different choice as the student's answer.
        var correct = 0
        for presented in questions {
            guard let shown = selections[presented.id] else { continue }
            let question = presented.canonical()
            let selected = presented.canonicalIndex(for: shown)
            let isCorrect = selected == question.correctIndex
            if isCorrect { correct += 1 }
            sr.record(questionID: question.id, correct: isCorrect)
            indicators.recordAnswer(indicators: question.performanceIndicators,
                                    cluster: question.cluster,
                                    correct: isCorrect)
            if isCorrect {
                mistakes.recordCorrect(questionID: question.id)
            } else {
                mistakes.recordMistake(question: question, selectedIndex: selected)
            }
        }

        let answered = selections.count
        if answered > 0 {
            let outcome = streaks.recordAnswers(count: answered,
                                                correct: correct,
                                                seconds: elapsedSeconds,
                                                goal: settings.dailyGoal)
            handle(outcome)
        }
        // Before achievements, so a mock that also unlocked one leaves the
        // achievement's face up rather than this one. Reactions overwrite, so
        // the rarer event has to fire last.
        react(.mockFinished(percent: answered > 0
                            ? Int((Double(correct) / Double(answered) * 100).rounded())
                            : 0))
        wantsReview = isPersonalBest(attemptID)
        evaluateAchievements()
        refresh()
        return attemptID
    }

    // MARK: - Notifications

    /// Brings the queued reminders in line with the settings and with today.
    /// Runs on launch, on every return to the app, when the day's goal is
    /// met, and after any change to the reminder or the goal, so the window
    /// of days keeps rolling forward and today drops out once the work is
    /// done. Nothing else ever re-armed the reminder, which is how 1.0's
    /// could stop for good.
    func syncNotifications() async {
        await notifications.refreshAuthorization()
        guard settings.remindersEnabled else {
            notifications.cancelDailyReminder()
            return
        }
        // Read fresh rather than from `dashboard`, which can still hold
        // yesterday when the app has stayed open past midnight.
        let goalMetToday = streaks.snapshot(goal: settings.dailyGoal).goalMet
        await notifications.scheduleDailyReminders(hour: settings.reminderHour,
                                                   minute: settings.reminderMinute,
                                                   goal: settings.dailyGoal,
                                                   style: settings.reminderStyle,
                                                   skipToday: goalMetToday,
                                                   competition: settings.competitionDate,
                                                   stage: settings.competitionStage)
    }

    // MARK: - Reset

    /// The Core Data half of `GLASSUNLOCK`. Remembers what it granted, so
    /// `GLASSRESET` can take back those and only those.
    func applyUnlockCode() {
        let granted = achievements.grantAllLocked()
        settings.promoAchievementCodes = Array(Set(settings.promoAchievementCodes + granted)).sorted()
        refresh()
    }

    /// The Core Data half of `GLASSRESET`.
    func applyResetCode() {
        achievements.revoke(settings.promoAchievementCodes)
        settings.promoAchievementCodes = []
        refresh()
    }

    /// The Core Data half of `GLASSLOCK`: every achievement, not only the
    /// ones the unlock code wrote.
    func applyLockCode() {
        achievements.revokeAll()
        settings.promoAchievementCodes = []
        refresh()
    }

    /// Erases progress, settings, questions and the downloaded model, and
    /// what would otherwise outlive them: queued reminders, the copy of a
    /// database that once failed to open, backups waiting in the temporary
    /// folder, and the widgets' copy of the old event.
    func eraseEverything() {
        resetProgress(keepQuestionBank: false)
        settings.resetToDefaults()
        localModel.deleteModel()
        // Detach immediately so no new request reaches the deleted model.
        ai.detachLocalCoach()
        notifications.cancelAll()
        persistence.discardRecoveryFiles()
        ImportExportService.removeExportFiles()
        // The widgets show their placeholder until setup writes a snapshot of
        // its own, rather than the track and event that were just erased.
        WidgetDataService.clear()
    }

    func resetProgress(keepQuestionBank: Bool) {
        let names = AppModel.entityNames
        persistence.deleteAll(entity: names.srRecord)
        persistence.deleteAll(entity: names.mistake)
        persistence.deleteAll(entity: names.practiceSession)
        persistence.deleteAll(entity: names.practiceAnswer)
        persistence.deleteAll(entity: names.mockAttempt)
        persistence.deleteAll(entity: names.mockResult)
        persistence.deleteAll(entity: names.roleplayResponse)
        persistence.deleteAll(entity: names.quickThink)
        persistence.deleteAll(entity: names.dailyProgress)
        persistence.deleteAll(entity: names.piMastery)
        persistence.deleteAll(entity: names.achievement)
        exams.removeAll()
        recordings.deleteAll()
        // Nothing the unlock code granted survives this, so its list goes too.
        settings.promoAchievementCodes = []
        // What the concept feed has shown and saved is study history too.
        settings.conceptSeenAt = [:]
        settings.savedConceptIDs = []
        settings.againConceptIDs = []
        settings.missedFormulaIDs = []
        settings.likedConceptIDs = []
        // Notes and a prepared event's checklist are the student's own work,
        // so Reset progress keeps them the way it keeps their questions. Erase
        // everything does not.
        if !keepQuestionBank {
            settings.conceptNotes = [:]
            settings.preparedDoneIDs = []
        }

        if !keepQuestionBank {
            persistence.deleteAll(entity: names.question)
            persistence.deleteAll(entity: names.roleplayPrompt)
        }
        persistence.save()

        streakStore.reset()
        bank.seedIfNeeded()
        refresh()
        // Today's goal is no longer met, so a reminder skipped for it returns.
        Task { await syncNotifications() }
    }
}
