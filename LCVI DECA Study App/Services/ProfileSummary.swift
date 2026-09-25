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
    /// The track's glyph, drawn large into the ticket's band.
    var trackSymbol = "book"
    /// The weekday with the most questions answered (`Calendar` weekday, 1 is
    /// Sunday). Nil until there is a week of history and one day clearly leads.
    var busiestWeekday: Int?
    /// The topic tag with the best accuracy, over at least
    /// `strongestTopicMinimum` answers.
    var strongestTopic: String?

    static let strongestTopicMinimum = 5

    /// A line about how this student studies, built only from facts the
    /// record holds. Nil when it does not hold enough of either yet.
    var habitLine: String? {
        var parts: [String] = []
        if let day = busiestWeekday {
            let name = Calendar.current.weekdaySymbols[(day - 1) % 7]
            parts.append("Most active on \(name)s")
        }
        if let topic = strongestTopic {
            parts.append("Strongest in \(topic)")
        }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }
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
    static let launchDay = DayKey.date(from: "2026-09-01") ?? Date()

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
        p.trackSymbol = settings.track.symbol

        // A week of history before naming a day, and a clear lead over the
        // next one, so a single long session does not decide it.
        let byDay = streaks.questionsByWeekday().sorted { $0.value > $1.value }
        if life.daysStudied >= 7, let top = byDay.first,
           byDay.count < 2 || top.value > byDay[1].value {
            p.busiestWeekday = top.key
        }

        // Selection reads the selection cluster (§4), so a combined-exam
        // student's strongest topic is drawn from every cluster.
        p.strongestTopic = sessions.accuracyByTag(cluster: settings.selectionCluster)
            .filter { $0.total >= ProfileSummary.strongestTopicMinimum }
            .max {
                let a = Double($0.correct) / Double($0.total)
                let b = Double($1.correct) / Double($1.total)
                return a != b ? a < b : $0.total < $1.total
            }?
            .tag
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
