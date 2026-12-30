// Checks the rules in Models/StudyPlan.swift.
//
//   swiftc -O "LCVI DECA Study App/Models/StudyPlan.swift" Scripts/check_study_plan.swift -o /tmp/plan && /tmp/plan

import Foundation

@main
struct CheckStudyPlan {
    static func main() {
        var failures = 0
        var checks = 0
        func expect(_ condition: Bool, _ message: @autoclosure () -> String) {
            checks += 1
            if !condition { failures += 1; print("FAIL \(message())") }
        }

        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/Toronto")!
        func date(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 15) -> Date {
            calendar.date(from: DateComponents(year: y, month: m, day: d, hour: h))!
        }
        func plan(exam: Bool = true, roleplay: Bool = false, entry: Bool = false, taken: [Date] = [],
                  examDay: Date? = nil, due: Date? = nil) -> StudyPlan {
            StudyPlan(hasExam: exam, hasRoleplay: roleplay, hasPresentation: entry, hasEntry: entry,
                      examDay: examDay, entryDue: due, examDates: taken, calendar: calendar)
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

        // An exam before the competition, and an entry due before that.
        for start in stride(from: 0, to: 420, by: 3) {
            let now = calendar.date(byAdding: .day, value: start, to: date(2027, 9, 1))!
            func after(_ days: Int) -> Date { calendar.date(byAdding: .day, value: days, to: now)! }
            for left in [4, 14, 36, 42] {
                for examIn in [-5, -1, 0, 1, 2, 5, 14, 35, 36, 50] {
                    for dueIn in [nil, -3, 0, 1, 2, 8, 20] as [Int?] {
                        for kind in [(true, true, false), (true, true, true), (true, false, true), (false, false, true)] {
                            let days = plan(exam: kind.0, roleplay: kind.1, entry: kind.2,
                                            examDay: after(examIn), due: dueIn.map(after)).days(from: now, daysLeft: left)
                            let name = "day \(start) left \(left) exam \(examIn) due \(dueIn as Any) \(kind)"
                            // As the plan reads them: a late exam is on the day.
                            let exam = kind.0 ? min(examIn, left) : -1
                            let due = kind.2 ? dueIn ?? .max : .max
                            for (i, day) in days.enumerated() {
                                let written = i > exam
                                let studying: Set<PlanTask> = [.exam, .goOver, .practice, .cram]
                                expect(!(written && studying.contains(day.task)), "\(name): \(day.task) after the exam, day \(i)")
                                expect((day.task == .examDay) == (i == exam && exam < left), "\(name): exam day at \(i)")
                                expect(day.examLeft == (written || exam >= left ? nil : exam - i), "\(name): counts \(day.examLeft as Any) at \(i)")
                                if day.task == .exam { expect(exam - i > 3, "\(name): practice exam \(exam - i) before the real one") }
                                if i == exam - 1 && ![0, 1, 2].contains(due - i) { expect(day.task == .light, "\(name): \(day.task) the day before") }
                                expect((day.task == .handIn) == (i == due && i != exam), "\(name): hand in at \(i)")
                                if i > due { expect(day.task != .entry, "\(name): entry after it is due") }
                                if day.task == .presentation || day.task == .judge { expect(i > due || due == .max, "\(name): the talk before the entry is in") }
                                expect(day.task != .quickThink || kind.1, "\(name): a Quick Think with no roleplay")
                            }
                        }
                    }
                }
            }
        }

        // Provincials 2027, from 30 December: a Marketing student writes the
        // exam at school on 13 January and competes on 4 February.
        let provincials = plan(roleplay: true, examDay: date(2027, 1, 13)).days(from: date(2026, 12, 30), daysLeft: 36)
        expect(provincials.filter { $0.task == .exam }.map(\.date).map { calendar.component(.day, from: $0) } == [2, 9],
               "practice exams on 2 and 9 January only")
        expect(provincials[14].task == .examDay, "the exam on 13 January")
        expect(provincials.dropFirst(15).allSatisfy { [.roleplay, .quickThink, .light].contains($0.task) }, "roleplay after the exam")
        // A written event has no exam there: the entry, then the talk.
        let project = plan(exam: false, entry: true, due: date(2027, 1, 7)).days(from: date(2026, 12, 30), daysLeft: 36)
        expect(project.prefix(8).allSatisfy { $0.task == .entry } && project[8].task == .handIn, "the entry until 7 January")
        expect(project.dropFirst(9).allSatisfy { [.presentation, .judge, .light].contains($0.task) }, "the talk after it")
        // The same event at regionals: an exam, with the entry begun.
        let regional = StudyPlan(hasExam: true, hasEntry: true, calendar: calendar).days(from: date(2027, 10, 1), daysLeft: 30)
        expect(regional.contains { $0.task == .entry } && !regional.contains { $0.task == .presentation }, "the entry at regionals")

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
