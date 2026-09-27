//
//  PreviewSeed.swift
//  LCVI DECA Study App
//
//  Debug-only data for App Store screenshots. It uses the same answer-recording
//  paths as a real session so derived progress stays consistent. Release builds
//  exclude it because applying the seed resets existing progress.
//

#if DEBUG

import CoreData
import Foundation

extension AppStore {

    /// The launch argument the capture script passes.
    ///
    /// Redeeming `GLASSPREVIEW` in the Shop needs three touches and a focused
    /// text field, and injected touches on a headless simulator do not focus a
    /// `TextField` reliably. This reaches the same seed with one `simctl launch`
    /// flag, so a re-shoot cannot land on a half-seeded phone.
    static var captureLaunchFlag: String { "GLASS_PREVIEW_SEED" }
    static var captureQuestionFlag: String { "GLASS_PREVIEW_QUESTION" }

    /// Applies the seed when the process was launched with `captureLaunchFlag`.
    /// No argument means this does nothing at all.
    func applyPreviewSeedIfLaunchedForCapture() {
        let arguments = ProcessInfo.processInfo.arguments
        guard arguments.contains(Self.captureLaunchFlag) else { return }
        applyPreviewSeed()
        if let flagIndex = arguments.firstIndex(of: Self.captureQuestionFlag),
           arguments.indices.contains(flagIndex + 1) {
            let key = arguments[flagIndex + 1]
            if !sessions.buildPreviewQuestion(key: key).questions.isEmpty {
                previewQuestionKey = key
            }
        }
    }

    /// Wipes progress and rebuilds a fortnight of plausible study history.
    func applyPreviewSeed() {
        resetProgress(keepQuestionBank: true)

        settings.track = .cluster(.marketing)
        settings.eventCode = "MCS"
        settings.dailyGoal = 10
        settings.quickThinkGoal = 1
        // The companion is charming and wrong for a screenshot: it sits in the
        // bottom-right of every screen and would land on top of the tab bar in
        // the one corner the preview frames crop tightest.
        settings.companionEnabled = false
        // A prompt over the home screen is not a screenshot.
        settings.seenWhatsNewVersion = WhatsNew.version
        settings.hasOnboarded = true
        settings.hasSeenGuide = true
        settings.acceptPrivacyPolicy()
        showIntro = false
        showGuide = false

        let pool = bank.questions(in: .marketing)
        guard !pool.isEmpty else { return }

        seedPastDays()
        seedAnswers(from: pool)
        seedMockAttempts()
        seedRoleplays()
        seedQuickThinks()

        settings.coins = Self.previewCoins
        evaluateAchievements()

        // Achievements queue celebration overlays, and a seeded phone would
        // open with a stack of them covering the screen being photographed.
        // One is kept on purpose: the celebration is a screenshot in its own
        // right and there is no other way to reach it without earning a badge
        // live. Keep the streak badge rather than whichever landed first, so
        // the shot matches the copy beside it.
        let keeper = eventQueue.first { event in
            if case let .achievement(definition) = event { return definition.code == "streak_7" }
            return false
        }
        eventQueue = keeper.map { [$0] } ?? []
        pendingStreakCelebration = nil
        refresh()
    }

    /// A balance that reads as earned. Enough to afford the dearest pack
    /// without looking like a cheat.
    private static var previewCoins: Int { 1_240 }

    /// Eleven completed days before today, oldest first so the streak logic
    /// chains day keys the way it would have in real use. Today is left to
    /// `seedAnswers`, which completes the goal through the live path and so
    /// lands the streak on twelve.
    private func seedPastDays() {
        let calendar = Calendar.current
        for offset in stride(from: 11, through: 1, by: -1) {
            guard let day = calendar.date(byAdding: .day, value: -offset, to: Date()) else { continue }
            // Varied rather than flat: an identical bar every day reads as
            // fabricated in the week chart, which is the one place it shows.
            let answered = 10 + (offset * 3) % 5
            let correct = Int((Double(answered) * 0.86).rounded())
            _ = streaks.recordAnswers(count: answered,
                                      correct: correct,
                                      seconds: Double(answered) * 24,
                                      goal: settings.dailyGoal,
                                      now: day)
        }
    }

    /// Real questions through the real funnel, so indicator mastery, the
    /// notebook and the review queue all agree with the accuracy on Progress.
    private func seedAnswers(from pool: [QuestionData]) {
        // Deterministic: the same phone every time the code is redeemed, so a
        // re-shoot matches the previous set rather than drifting.
        let ordered = pool.enumerated()
            .sorted { $0.element.id.uuidString < $1.element.id.uuidString }
            .map(\.element)

        // Answers go through real sessions rather than loose. `recordAnswer`
        // only writes a CDPracticeAnswer when it is given a session id, and
        // that row is what Progress reads for accuracy by cluster and by
        // topic. Seeding without one left the whole Accuracy group missing
        // from a phone that otherwise looked fully used.
        let history = Array(ordered.prefix(48))
        for chunk in stride(from: 0, to: history.count, by: 8) {
            let slice = Array(history[chunk ..< min(chunk + 8, history.count)])
            let sessionID = sessions.createSession(mode: .daily, cluster: .marketing)
            var correctCount = 0
            for (offset, question) in slice.enumerated() {
                let correct = (chunk + offset) % 7 != 3
                if correct { correctCount += 1 }
                record(question, correct: correct,
                       countsTowardDailyGoal: false, sessionID: sessionID)
            }
            sessions.finishSession(sessionID: sessionID,
                                   questionCount: slice.count,
                                   correctCount: correctCount,
                                   seconds: Double(slice.count) * 24)
        }

        // Seven of today's ten. Deliberately short of the goal: a finished day
        // turns the arc flat green, renames the button "Practise anyway" and
        // empties the review pill, so the home screen has no action left in it.
        // Seven leaves the arc part filled in `emphasis`, the button reading
        // "Practise", and the queue showing what is due.
        let todays = Array(ordered.dropFirst(48).prefix(7))
        let todaySession = sessions.createSession(mode: .daily, cluster: .marketing)
        for (index, question) in todays.enumerated() {
            record(question, correct: index != 5,
                   countsTowardDailyGoal: true, sessionID: todaySession)
        }
        sessions.finishSession(sessionID: todaySession,
                               questionCount: todays.count,
                               correctCount: todays.count - 1,
                               seconds: Double(todays.count) * 26)
    }

    private func record(_ question: QuestionData,
                        correct: Bool,
                        countsTowardDailyGoal: Bool,
                        sessionID: UUID) {
        let selected = correct
            ? question.correctIndex
            : (question.correctIndex + 1) % max(1, question.choices.count)
        recordAnswer(question: question,
                     selectedIndex: selected,
                     seconds: Double(18 + (question.choices.count * 3)),
                     sessionID: sessionID,
                     mode: .daily,
                     countsTowardDailyGoal: countsTowardDailyGoal)
    }

    /// Three sat cluster exams, rising. Without these the Accuracy group has
    /// only one card, the exam screen opens on an empty score history, and the
    /// three exam badges stay locked on a phone with twelve days behind it.
    ///
    /// `saveAttempt` stamps the row with `Date()`, so each one is backdated
    /// afterwards. A trend chart whose three points share a day is not a trend.
    private func seedMockAttempts() {
        let calendar = Calendar.current
        let plan: [(daysAgo: Int, score: Double)] = [(10, 0.68), (5, 0.79), (2, 0.88)]

        for (daysAgo, score) in plan {
            var config = MockExamConfig(track: settings.track)
            config.apply(.quick)
            let questions = mocks.buildExam(config)
            guard !questions.isEmpty else { continue }

            var selections: [UUID: Int] = [:]
            let target = Int((Double(questions.count) * score).rounded())
            for (index, presented) in questions.enumerated() {
                let correct = index < target
                selections[presented.id] = correct
                    ? presented.correctIndex
                    : (presented.correctIndex + 1) % max(1, presented.choices.count)
            }

            let attemptID = mocks.saveAttempt(config: config,
                                              questions: questions,
                                              selections: selections,
                                              flags: [],
                                              elapsedSeconds: Double(config.timeLimitMinutes * 60) * 0.82)
            guard let day = calendar.date(byAdding: .day, value: -daysAgo, to: Date()) else { continue }
            backdateAttempt(attemptID, to: day)
        }
    }

    private func backdateAttempt(_ id: UUID, to date: Date) {
        let context = persistence.viewContext
        let rows = context.fetchAll(CDMockAttempt.self,
                                    entity: AppModel.entityNames.mockAttempt,
                                    predicate: NSPredicate(format: "id == %@", id as CVarArg),
                                    limit: 1)
        rows.first?.date = date
        try? context.save()
    }

    private func seedRoleplays() {
        let prompts = bank.roleplays(for: .marketing).prefix(3)
        for (index, prompt) in prompts.enumerated() {
            var scores: [RubricCategory: Int] = [:]
            for (offset, category) in RubricCategory.allCases.enumerated() {
                scores[category] = 3 + ((index + offset) % 3 == 0 ? 1 : 0)
            }
            _ = saveRoleplayResponse(prompt: prompt,
                                     notes: "Led with the recommendation, then the two reasons behind it.",
                                     transcript: "",
                                     scores: scores,
                                     aiFeedback: nil,
                                     prepSeconds: 600,
                                     presentSeconds: 540)
        }
    }

    /// Seeds one current-day Quick Think so the preview matches its daily goal.
    private func seedQuickThinks() {
        let scenarios = SeedQuickThink.scenarios(for: .marketing).prefix(1)
        let feedback = QuickThinkFeedback(
            strongest: "You gave a clear recommendation before the reasoning.",
            weakest: "The close could name the next step.",
            conceptUsedWell: "Channel strategy",
            conceptMissing: "Risk to existing accounts",
            moreProfessional: "Open with the recommendation, then support it in two points.",
            strongerAnswer: "I would pilot a single region for six months against a sales target.")
        for scenario in scenarios {
            _ = saveQuickThink(scenario: scenario,
                               response: "I would not grant province-wide exclusivity yet.",
                               feedback: feedback,
                               seconds: 96,
                               usedAI: false)
        }
    }
}

#endif
