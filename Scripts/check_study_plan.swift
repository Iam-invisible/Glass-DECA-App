// Checks the rules in Models/StudyPlan.swift.
//
//   swiftc "LCVI DECA Study App/Models/StudyPlan.swift" Scripts/check_study_plan.swift -o /tmp/plan && /tmp/plan

import Foundation

@main
struct CheckStudyPlan {
    static func main() {
        var failures = 0
        var checks = 0
        func expect(_ condition: Bool, _ message: String) {
            checks += 1
            if !condition { failures += 1; print("FAIL \(message)") }
        }

        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/Toronto")!
        func date(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 15) -> Date {
            calendar.date(from: DateComponents(year: y, month: m, day: d, hour: h))!
        }
        func plan(exam: Bool = true, roleplay: Bool = false, entry: Bool = false, taken: [Date] = []) -> StudyPlan {
            StudyPlan(hasExam: exam, hasRoleplay: roleplay, hasPresentation: entry, examDates: taken, calendar: calendar)
        }

        // Every start day against every distance, for each kind of event. The
        // range crosses both clock changes and a leap day.
        for start in stride(from: 0, to: 420, by: 1) {
            let now = calendar.date(byAdding: .day, value: start, to: date(2027, 9, 1))!
            for left in [1, 2, 3, 4, 7, 10, 11, 21, 60, 140] {
                for kind in [(true, true, false), (true, false, true), (true, true, true), (false, false, true), (true, false, false)] {
                    let days = plan(exam: kind.0, roleplay: kind.1, entry: kind.2).days(from: now, daysLeft: left)
                    let name = "\(DateFormatter.localizedString(from: now, dateStyle: .short, timeStyle: .none)) \(left) \(kind)"
                    expect(days.count == min(left, StudyPlan.horizon), "\(name): \(days.count) days")
                    expect(Set(days.map(\.date)).count == days.count, "\(name): a repeated date")
                    expect(days.first?.date == calendar.startOfDay(for: now), "\(name): does not start today")
                    if left <= StudyPlan.horizon { expect(days.last?.task == .light, "\(name): last day not light") }
                    let exams = days.filter { $0.task == .exam }
                    expect(kind.0 || exams.isEmpty, "\(name): an exam for an event without one")
                    expect(exams.allSatisfy { $0.daysLeft > 3 }, "\(name): an exam in the last 3 days")
                    for (a, b) in zip(exams, exams.dropFirst()) {
                        expect(a.daysLeft - b.daysLeft >= 6, "\(name): exams \(a.daysLeft) and \(b.daysLeft)")
                    }
                    if kind.0 && left >= 10 {
                        expect(exams.contains { $0.daysLeft <= 10 } || left > StudyPlan.horizon, "\(name): no exam in the last full week")
                    }
                    for (a, b) in zip(days, days.dropFirst()) where a.task == .exam && b.daysLeft > 3 {
                        expect(b.task == .goOver, "\(name): \(b.task) the day after an exam")
                    }
                    expect(!days.contains { $0.task == .roleplay && !kind.1 }, "\(name): a roleplay it does not have")
                    expect(!days.contains { $0.task == .presentation && !kind.2 }, "\(name): an entry it does not have")
                }
            }
        }

        // Saturday 9 January 2027, six days before Friday the 15th.
        let saturday = date(2027, 1, 9)
        expect(plan().days(from: saturday, daysLeft: 6).map(\.task)
               == [.exam, .goOver, .practice, .review, .cram, .light], "the last six days")
        expect(plan(roleplay: true).days(from: date(2027, 1, 4), daysLeft: 11).map(\.task)
               == [.practice, .roleplay, .practice, .roleplay, .practice, .exam, .goOver, .practice, .review, .cram, .light],
               "eleven days with roleplays")
        // Saturday missed: Sunday catches up. Saturday taken: Sunday goes over it.
        expect(plan().days(from: date(2027, 1, 10), daysLeft: 5).first?.task == .exam, "a missed Saturday")
        expect(plan(taken: [saturday]).days(from: date(2027, 1, 10), daysLeft: 5).first?.task == .goOver, "a kept Saturday")
        // Taken today, it still reads as the day's task.
        expect(plan(taken: [date(2027, 1, 6)]).days(from: date(2027, 1, 6), daysLeft: 9).first?.task == .exam, "taken today")
        expect(plan(taken: [date(2027, 1, 6)]).days(from: date(2027, 1, 6), daysLeft: 9)[3].task != .exam, "three days after one")
        expect(plan().days(from: saturday, daysLeft: 0).isEmpty, "the day itself")

        print("\(checks) checks, \(failures) failed")
        exit(failures == 0 ? 0 : 1)
    }
}
