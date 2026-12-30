//
//  StudyPlan.swift
//  LCVI DECA Study App
//
//  What to do on each day up to a competition. Worked out from the date every
//  time and never stored, so moving the date or missing a day needs no repair.
//
//  `Scripts/check_study_plan.swift` checks the rules.
//

import Foundation

enum PlanTask: Hashable {
    /// A full exam against the clock.
    case exam
    /// The mistakes from yesterday's exam.
    case goOver
    /// Questions from the area costing the most marks.
    case practice
    case roleplay
    /// The student's own written entry or pitch.
    case presentation
    case review
    case cram
    /// The day before. Nothing new.
    case light
}

struct PlanDay: Identifiable, Hashable {
    let date: Date
    let daysLeft: Int
    let task: PlanTask

    var id: Int { daysLeft }
}

struct StudyPlan {
    var hasExam = true
    var hasRoleplay = false
    var hasPresentation = false
    /// Days on which an exam long enough to count was taken.
    var examDates: [Date] = []
    var calendar = Calendar.current

    /// How far ahead the plan is shown.
    static let horizon = 42
    /// The last days, which hold no exam.
    private static let taper = 3
    /// Beyond this many weeks out, an exam every second week is enough.
    private static let weeklyFrom = 6

    /// Every day from today to the one before the competition, in order.
    func days(from now: Date, daysLeft: Int) -> [PlanDay] {
        guard daysLeft > 0 else { return [] }
        let today = calendar.startOfDay(for: now)
        let taken = Set(examDates.map { calendar.startOfDay(for: $0) })
        let last = max(1, daysLeft - Self.horizon + 1)
        // An exam planned ahead counts as taken, for the days after it.
        var examDays = taken
        var plan: [PlanDay] = []
        for left in stride(from: daysLeft, through: last, by: -1) {
            guard let date = calendar.date(byAdding: .day, value: daysLeft - left, to: today) else { break }
            let task = task(on: date, left: left, examDays: examDays)
            if task == .exam { examDays.insert(date) }
            plan.append(PlanDay(date: date, daysLeft: left, task: task))
        }
        return plan
    }

    private func task(on date: Date, left: Int, examDays: Set<Date>) -> PlanTask {
        // Taken today already, so the day has done its job.
        if examDays.contains(date) { return .exam }
        if left == 1 { return .light }
        if left == 2 { return hasExam ? .cram : speaking(on: date) ?? .review }
        if left <= Self.taper { return .review }

        if hasExam {
            if isExamDay(date, left: left, examDays: examDays) { return .exam }
            if let yesterday = day(date, -1), examDays.contains(yesterday) { return .goOver }
        }
        // Tuesday and Thursday. Without an exam to sit, Saturday as well.
        let weekday = calendar.component(.weekday, from: date)
        if weekday == 3 || weekday == 5 || (weekday == 7 && !hasExam) {
            return speaking(on: date) ?? .practice
        }
        return .practice
    }

    /// Saturday, or the Sunday after one that was missed. An exam in the four
    /// days before stands in for it.
    private func isExamDay(_ date: Date, left: Int, examDays: Set<Date>) -> Bool {
        let weekday = calendar.component(.weekday, from: date)
        guard weekday == 7 || weekday == 1 else { return false }
        for back in 1...4 where day(date, -back).map(examDays.contains) == true { return false }
        let saturdayLeft = weekday == 7 ? left : left + 1
        let week = (saturdayLeft - Self.taper - 1) / 7
        return week < Self.weeklyFrom || week.isMultiple(of: 2)
    }

    /// A roleplay on some days and the entry on others, for an event with both.
    private func speaking(on date: Date) -> PlanTask? {
        switch (hasRoleplay, hasPresentation) {
        case (true, true): return calendar.component(.weekday, from: date) == 3 ? .roleplay : .presentation
        case (true, false): return .roleplay
        case (false, true): return .presentation
        case (false, false): return nil
        }
    }

    private func day(_ date: Date, _ offset: Int) -> Date? {
        calendar.date(byAdding: .day, value: offset, to: date)
    }
}
