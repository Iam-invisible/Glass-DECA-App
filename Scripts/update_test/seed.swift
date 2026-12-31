// Makes a test student with an old release's own code. Built and run by Scripts/check_update.py.
// It is compiled into every release in that script's list, so it may only call what they all have.
// V10 is set for 1.0, whose Shop and exam setup were different.
import Foundation
import CoreData
@main struct Seed {
    @MainActor static func main() {
        let store = AppStore()
        let s = store.settings
        // The answer really picked for each question last got wrong, in the bank's order.
        var truth: [String: Int] = [:]
        func note(_ q: QuestionData, _ pick: Int) {
            guard pick != q.correctIndex, let bank = store.bank.question(for: q.id) else { return }
            truth[q.id.uuidString] = bank.choices.firstIndex(of: q.choices[pick])!
        }
        // Setup, as onboarding writes it. The 1.0 student never touched the look.
        s.cluster = .finance; s.eventCode = "ACT"; s.dailyGoal = 12; s.quickThinkGoal = 2
        s.reminderHour = 18; s.reminderMinute = 45; s.remindersEnabled = true
        s.aiAutoExplain = false; s.soundEnabled = false
        s.acceptedPrivacyVersion = 1; s.acceptedPrivacyAt = Date().addingTimeInterval(-86400 * 20)
        s.hasSeenGuide = true; s.hasOnboarded = true
        s.coins = 4000
        #if V10
        s.ownedAppItemIDs = ["pack.icon.pastel", "AppIconRose", "AppIconMint", "AppIconLilac", "AppIconRainbow", "theme.clay", "theme.teal", "intro.script", "sound.chime"]
        s.appIconID = "AppIconMint"; s.themeID = "theme.clay"; s.soundPackID = "sound.chime"; s.introStyleRaw = "script"
        #else
        s.ownedAppItemIDs = ["AppIconMichromaRuby", "theme.plum", "intro.script", "sound.chime"]
        s.themeID = "theme.plum"; s.soundPackID = "sound.chime"
        #endif
        // Eleven earlier days, then today comes from real answers.
        let ctx = store.persistence.viewContext
        for back in 1...11 {
            let row = ctx.insert(CDDailyProgress.self, entity: AppModel.entityNames.dailyProgress)
            let day = Calendar.current.date(byAdding: .day, value: -back, to: Date())!
            row.dayKey = day.dayKey; row.date = Calendar.current.startOfDay(for: day)
            row.questionsAnswered = 12; row.correctCount = 9; row.goal = 12; row.goalMet = true; row.secondsStudied = 600
        }
        try! ctx.save()
        let yesterday = Calendar.current.date(byAdding: .day, value: -1, to: Date())!.dayKey
        store.streakStore.replace(with: StreakState(current: 11, longest: 17, freezes: 1, freezesEarnedTotal: 2, lastCompletedDayKey: yesterday, frozenDayKeys: []))

        // Three practice sessions, choices shuffled as the app deals them.
        for round in 0..<3 {
            let id = store.sessions.createSession(mode: round == 2 ? .examCram : .daily, cluster: .finance)
            let qs = Array(store.bank.questions(in: .finance).sorted { $0.id.uuidString < $1.id.uuidString }.dropFirst(round * 12).prefix(12)).presented()
            var right = 0
            for (i, q) in qs.enumerated() {
                let pick = i % 3 == 0 ? (q.correctIndex + 1) % 4 : q.correctIndex
                if pick == q.correctIndex { right += 1 }
                note(q, pick)
                store.recordAnswer(question: q, selectedIndex: pick, seconds: 20, sessionID: id, mode: .daily)
            }
            store.finishPracticeSession(sessionID: id, mode: round == 2 ? .examCram : .daily, questionCount: 12, correctCount: right, seconds: 240)
        }
        // Two exams, with wrong, skipped and flagged questions.
        for _ in 0..<2 {
            #if V10
            let config = MockExamConfig(cluster: .finance, questionCount: 25)
            #else
            let config = MockExamConfig(track: .cluster(.finance), questionCount: 25, timeLimitMinutes: 30)
            #endif
            let qs = store.mocks.buildExam(config)
            var picks: [UUID: Int] = [:]
            for (i, q) in qs.enumerated() where i % 10 != 9 {
                let pick = i % 4 == 0 ? (q.correctIndex + 1 + i % 3) % 4 : q.correctIndex
                picks[q.id] = pick
                note(q, pick)
            }
            _ = store.finishMockExam(config: config, questions: qs, selections: picks, flags: [qs[3].id, qs[7].id], elapsedSeconds: 1300)
        }
        for p in store.bank.roleplays(for: .finance).prefix(2) {
            _ = store.saveRoleplayResponse(prompt: p, notes: "Open with the numbers", transcript: "Café plan \u{1F4C8}", scores: [.clarity: 4, .indicators: 3], aiFeedback: "Good opening", prepSeconds: 300, presentSeconds: 400)
        }
        for q in SeedQuickThink.scenarios(for: .finance).prefix(3) {
            let f = QuickThinkFeedback(strongest: "a", weakest: "b", conceptUsedWell: "c", conceptMissing: "d", moreProfessional: "e", strongerAnswer: "f")
            _ = store.saveQuickThink(scenario: q, response: "Offer a refund", feedback: f, seconds: 50, usedAI: false)
        }
        // Two questions of their own, one bookmarked; bookmarks on bundled ones; one bundled question reworded.
        for i in 1...2 {
            _ = store.bank.add(QuestionData(text: "My own question \(i)?", choices: ["One", "Two", "Three", "Four"], correctIndex: i, explanation: "Because", cluster: .finance, examType: "Mine", difficulty: .easy, tags: ["mine"], performanceIndicators: [], isSample: false, isBookmarked: i == 1))
        }
        let mine = store.bank.questions(in: .marketing).sorted { $0.id.uuidString < $1.id.uuidString }
        for q in mine.prefix(5) { _ = store.bank.setBookmarked(true, questionID: q.id) }
        var edited = mine[6]; edited.text = "REWORDED BY THE STUDENT?"; edited.choiceRationales = []
        #if !V10
        edited.isSample = false
        #endif
        _ = store.bank.update(edited)
        try? ctx.save(); UserDefaults.standard.synchronize(); SharedDefaults.suite.synchronize()
        let facts: [String: Any] = ["truth": truth, "streak": store.streakStore.state.current, "longest": store.streakStore.state.longest,
                                    "coins": s.coins, "answered": store.sr.totalAnswered(), "exams": store.mocks.attemptCount(),
                                    "questions": store.bank.questionCount()]
        try! JSONSerialization.data(withJSONObject: facts).write(to: URL(fileURLWithPath: ProcessInfo.processInfo.environment["UPDATE_TEST_OUT"]!))
        exit(0)
    }
}
