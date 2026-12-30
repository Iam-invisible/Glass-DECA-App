//
//  WeekRace.swift
//  LCVI DECA Study App
//
//  This week against last week, for one student on one phone. It counts right
//  answers rather than answers, so tapping through questions gains nothing.
//

import Foundation

struct WeekRace: Equatable {
    let thisWeek: Int
    let lastWeek: Int
    /// Full days after today. 0 on Sunday.
    let daysLeft: Int

    /// `days` ends today, oldest first, as `StreakService.history` gives it.
    /// The week starts on Monday whatever the phone's region says.
    init(days: [DailyProgressSnapshot], now: Date = Date(), calendar: Calendar = .current) {
        let sinceMonday = (calendar.component(.weekday, from: now) + 5) % 7
        let current = days.suffix(sinceMonday + 1)
        let previous = days.dropLast(sinceMonday + 1).suffix(7)
        thisWeek = current.reduce(0) { $0 + $1.correct }
        lastWeek = previous.reduce(0) { $0 + $1.correct }
        daysLeft = 6 - sinceMonday
    }

    var isEmpty: Bool { thisWeek == 0 && lastWeek == 0 }

    var timeLeft: String {
        switch daysLeft {
        case 0:  return "Last day"
        case 1:  return "1 day left"
        default: return "\(daysLeft) days left"
        }
    }

    var line: String {
        if lastWeek == 0 { return "Get as many right as you can. Next week you can try to beat it." }
        let gap = lastWeek - thisWeek
        if gap > 0 { return "\(gap.formatted()) more right to match last week." }
        if gap == 0 { return "Level with last week." }
        return "You have beaten last week by \((-gap).formatted())."
    }
}
