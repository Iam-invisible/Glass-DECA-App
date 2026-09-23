//
//  ProfileSummary.swift
//  LCVI DECA Study App
//
//  Everything the profile ticket shows, gathered in one pass.
//
//  Derived, never stored. Every figure is read from rows and settings an
//  existing install already has — spaced-repetition records, daily progress,
//  exam attempts, achievements, the streak — so the profile arrives with a
//  student's whole history on it, and there is no new field, no schema change
//  and no migration that could fail and lose anything.
//

import Foundation

struct ProfileSummary: Equatable {
    var answered = 0
    var correct = 0
    var wrong: Int { max(0, answered - correct) }
    var accuracy: Double { answered == 0 ? 0 : Double(correct) / Double(answered) }

    var currentStreak = 0
    var longestStreak = 0
    var daysStudied = 0
    var firstDay: Date?
    var secondsStudied: Double = 0

    var examCount = 0
    var bestExamScore: Double?
    var roleplays = 0
    var quickThinks = 0
    var mistakesFixed = 0
    var mistakesOpen = 0
    var achievementsUnlocked = 0
    var achievementsTotal = 0

    var trackTitle = ""
    var trackCode = ""
    var eventName: String?
    /// The day the student joined, counted from launch day: someone who
    /// started on launch day is No. 1. See `ProfileSummary.launchDay`.
    var ticketNumber = 1
    var joinedOn = Date()
    /// Seeds the barcode, so two students with the same number still carry
    /// different stubs.
    var barcodeSeed: UInt64 = 1

    /// Glass has no server, so it cannot know install order. The number is
    /// the day the student joined instead, counted from here.
    static let launchDay = DayKey.date(from: "2026-08-30") ?? Date()

    static func ticketNumber(joined: Date, calendar: Calendar = .current) -> Int {
        let days = calendar.dateComponents([.day],
                                           from: calendar.startOfDay(for: launchDay),
                                           to: calendar.startOfDay(for: joined)).day ?? 0
        // Anyone who joined before launch (TestFlight, a dev build) is No. 1.
        return max(1, days + 1)
    }
}

extension AppStore {
    func profileSummary() -> ProfileSummary {
        var p = ProfileSummary()
        p.answered = sr.totalAnswered()
        p.correct = min(sr.totalCorrect(), p.answered)

        let streak = streakStore.state
        p.currentStreak = streak.current
        p.longestStreak = max(streak.longest, streak.current)
        let life = streaks.lifetime()
        p.daysStudied = life.daysStudied
        p.firstDay = life.firstDay
        p.secondsStudied = life.seconds

        let exams = mocks.summaries()
        p.examCount = exams.count
        p.bestExamScore = exams.map(\.scorePercent).max()
        p.roleplays = context.count(entity: AppModel.entityNames.roleplayResponse)
        p.quickThinks = context.count(entity: AppModel.entityNames.quickThink)
        p.mistakesFixed = mistakes.masteredCount()
        p.mistakesOpen = mistakes.openMistakeCount()
        p.achievementsUnlocked = achievements.unlockedCount()
        p.achievementsTotal = AchievementService.definitions.count

        if let event = settings.event {
            p.trackCode = event.code
            p.eventName = event.name
        } else {
            p.trackCode = settings.track.shortName
        }
        p.trackTitle = settings.track.displayName
        // Joined = the earliest thing the install remembers: accepting the
        // privacy notice (the first screen after the intro) or the first day
        // of study. Both are already stored, so nothing has to be migrated;
        // the minimum covers a notice re-accepted after a policy update.
        let joined = [settings.acceptedPrivacyAt, life.firstDay].compactMap { $0 }.min() ?? Date()
        p.joinedOn = joined
        p.ticketNumber = ProfileSummary.ticketNumber(joined: joined)
        var mix = SplitMix64(seed: settings.tipSalt ^ 0x7469_636B_6574)
        p.barcodeSeed = mix.next()
        return p
    }
}
