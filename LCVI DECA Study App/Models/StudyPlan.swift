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
    /// A full practice exam against the clock.
    case exam
    /// The mistakes from yesterday's exam.
    case goOver
    /// Questions from the area costing the most marks.
    case practice
    case roleplay
    /// A two-minute answer, on the days between roleplays.
    case quickThink
    /// The student's own written entry or pitch deck, until it is handed in.
    case entry
    /// The talk that goes with it.
    case presentation
    /// The questions that come after the talk.
    case judge
    case review
    case cram
    /// The day before. Nothing new.
    case light
    /// The day the entry is due.
    case handIn
    /// The real exam, when it is written before the competition.
    case examDay
}

struct PlanDay: Identifiable, Hashable {
    let date: Date
    let daysLeft: Int
    let task: PlanTask
    /// Days to an exam written before the competition. Nil once it is over, and
    /// when it is on the competition day.
    var examLeft: Int? = nil

    var id: Int { daysLeft }
}

/// What to do up to a competition. The exam can be weeks before the roleplay or
/// the presentation, so its last days are counted from its own date, and once
/// it is written the plan holds only speaking.
struct StudyPlan {
    var hasExam = true
    var hasRoleplay = false
    var hasPresentation = false
    /// An entry handed in ahead of the day.
    var hasEntry = false
    /// The day of the real exam. Nil when it is on the competition day.
    var examDay: Date? = nil
    var entryDue: Date? = nil
    /// Days on which an exam long enough to count was taken.
    var examDates: [Date] = []
    var calendar = Calendar.current

    /// How far ahead the plan is shown.
    static let horizon = 42
    /// The last days before the exam, which hold no practice exam.
    private static let taper = 3
    /// Beyond this many weeks out, an exam every second week is enough.
    private static let weeklyFrom = 6

    /// Every day from today to the one before the competition, in order.
    func days(from now: Date, daysLeft: Int) -> [PlanDay] {
        guard daysLeft > 0 else { return [] }
        let today = calendar.startOfDay(for: now)
        // A date after the competition is a slip, so it counts as the same day.
        let examLeft = !hasExam ? nil : min(daysLeft, examDay.map { days(today, to: $0) } ?? daysLeft)
        let dueLeft = hasEntry ? entryDue.map { days(today, to: $0) } : nil
        let taken = Set(examDates.map { calendar.startOfDay(for: $0) })
        let last = max(1, daysLeft - Self.horizon + 1)
        // An exam planned ahead counts as taken, for the days after it.
        var examDays = taken
        var plan: [PlanDay] = []
        for left in stride(from: daysLeft, through: last, by: -1) {
            let passed = daysLeft - left
            guard let date = calendar.date(byAdding: .day, value: passed, to: today) else { break }
            let exam = examLeft.map { $0 - passed }.flatMap { $0 >= 0 ? $0 : nil }
            let due = dueLeft.map { $0 - passed }
            let task = task(on: date, left: left, exam: exam, due: due, examDays: examDays)
            if task == .exam { examDays.insert(date) }
            plan.append(PlanDay(date: date, daysLeft: left, task: task, examLeft: exam == left ? nil : exam))
        }
        return plan
    }

    /// `exam` is the days to the real exam and nil once it is written. `due` is
    /// the days to the entry's deadline, negative once it has gone.
    private func task(on date: Date, left: Int, exam: Int?, due: Int?, examDays: Set<Date>) -> PlanTask {
        if exam == 0 { return .examDay }
        // A deadline cannot be moved, so it comes before studying.
        if due == 0 { return .handIn }
        if due == 1 || due == 2 { return .entry }
        // Taken today already, so the day has done its job.
        if exam != nil && examDays.contains(date) { return .exam }
        if left == 1 || exam == 1 { return .light }

        let weekday = calendar.component(.weekday, from: date)
        guard let exam else {
            // Nothing left to write. Speaking on Tuesday, Thursday and Saturday
            // and two days out, with something shorter in between.
            let speaks = left == 2 || weekday == 3 || weekday == 5 || weekday == 7
            return (speaks ? speaking(weekday, due: due) : between(due: due)) ?? .review
        }
        if exam == 2 { return .cram }
        if exam <= Self.taper { return .review }
        if isExamDay(date, left: exam, examDays: examDays) { return .exam }
        if let yesterday = day(date, -1), examDays.contains(yesterday) { return .goOver }
        if weekday == 3 || weekday == 5 { return speaking(weekday, due: due) ?? .practice }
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

    /// A roleplay on Tuesdays and the entry or its talk on the other days, for
    /// an event with both.
    private func speaking(_ weekday: Int, due: Int?) -> PlanTask? {
        guard let prepared = prepared(due: due) else { return hasRoleplay ? .roleplay : nil }
        return hasRoleplay && weekday == 3 ? .roleplay : prepared
    }

    /// The entry while it can still change, then the talk.
    private func prepared(due: Int?) -> PlanTask? {
        if let due, due > 0 { return .entry }
        if hasPresentation { return .presentation }
        return hasEntry && due == nil ? .entry : nil
    }

    private func between(due: Int?) -> PlanTask? {
        if let due, due > 0 { return .entry }
        if hasRoleplay { return .quickThink }
        return hasPresentation ? .judge : nil
    }

    private func day(_ date: Date, _ offset: Int) -> Date? {
        calendar.date(byAdding: .day, value: offset, to: date)
    }

    private func days(_ from: Date, to date: Date) -> Int {
        calendar.dateComponents([.day], from: from, to: calendar.startOfDay(for: date)).day ?? 0
    }
}
