//
//  StudyPlanView.swift
//  LCVI DECA Study App
//
//  The plan up to a competition: today's part of it on the Today screen, and a
//  page with the rest.
//

import SwiftUI

extension PlanTask {
    var symbol: String {
        switch self {
        case .exam:         return "timer"
        case .goOver:       return "arrow.counterclockwise"
        case .practice:     return "target"
        case .roleplay:     return "bubble.left.and.bubble.right"
        case .quickThink:   return "bolt"
        case .entry:        return "doc.text"
        case .presentation: return "person.wave.2"
        case .judge:        return "questionmark.bubble"
        case .review:       return "arrow.counterclockwise"
        case .cram:         return "bolt.horizontal"
        case .light:        return "moon"
        case .handIn:       return "paperplane"
        case .examDay:      return "flag"
        }
    }

    /// `area` is the one costing the most marks now, so it is only named for
    /// today: it will have moved by next week.
    func title(area: String? = nil) -> String {
        switch self {
        case .exam:         return "Take a cluster exam"
        case .goOver:       return "Go over your exam mistakes"
        case .practice:     return area.map { "Practise \($0)" } ?? "Practise your weakest area"
        case .roleplay:     return "Practise a roleplay"
        case .quickThink:   return "Do a Quick Think"
        case .entry:        return "Work on your entry"
        case .presentation: return "Practise your presentation"
        case .judge:        return "Practise judge questions"
        case .review:       return "Review what is due"
        case .cram:         return "Do an Exam Cram"
        case .light:        return "Keep it light"
        case .handIn:       return "Hand in your entry"
        case .examDay:      return "Write your exam"
        }
    }

    var detail: String {
        switch self {
        case .exam:         return "100 questions in 70 minutes."
        case .goOver:       return "They are in your Mistake Notebook."
        case .practice:     return "This is the area costing you the most marks."
        case .roleplay:     return "Time the preparation as you would on the day."
        case .quickThink:   return "Two minutes to answer one situation out loud."
        case .entry:        return "The outline and checklist are in the guide for your event."
        case .presentation: return "Time yourself giving the whole talk."
        case .judge:        return "They come after the talk in Practise presenting."
        case .review:       return "Nothing new from here. Go back over what you have studied."
        case .cram:         return "A short timed session on what you miss most."
        case .light:        return "Read a few concepts, pack what you need, then stop early."
        case .handIn:       return "It is due today. Check the format before you send it."
        case .examDay:      return "Today is the real one. There is nothing else to do in Glass."
        }
    }
}

/// What the plan holds today, on the Today screen.
struct PlanTodayCard: View {
    let day: PlanDay
    let area: ExamAreaStat?
    let isDone: Bool
    let onStart: () -> Void
    let onOpen: () -> Void

    var body: some View {
        PageSection(title: "Today's plan",
                    note: note) {
            PlainRowButton(row: PlainRow(title: day.task.title(area: day.task == .practice ? area?.area.name : nil),
                                         value: isDone ? "Done" : "",
                                         detail: detail,
                                         symbol: isDone ? "checkmark" : day.task.symbol,
                                         action: onStart))
            RowLine()
            PlainRowButton(row: PlainRow(title: "See the whole plan", value: "", action: onOpen))
        }
    }

    /// The exam is what the days are counted to until it is written.
    private var note: String {
        switch day.examLeft {
        case 0:          return "Exam day"
        case let left?:  return "\(left) day\(left == 1 ? "" : "s") to your exam"
        case nil:        return "\(day.daysLeft) day\(day.daysLeft == 1 ? "" : "s") left"
        }
    }

    private var detail: String {
        guard day.task == .practice else { return day.task.detail }
        guard let area, area.isJudged else { return "Your daily questions, with more from the biggest areas of the exam." }
        return area.detail
    }
}

struct StudyPlanView: View {
    let days: [PlanDay]
    let stage: CompetitionStage
    @State private var pushDates = false

    private struct Week: Identifiable {
        let start: Date
        var days: [PlanDay]
        var id: Date { start }
    }

    private var weeks: [Week] {
        let calendar = Calendar.current
        var weeks: [Week] = []
        for day in days {
            let start = calendar.dateInterval(of: .weekOfYear, for: day.date)?.start ?? day.date
            if weeks.last?.start == start { weeks[weeks.count - 1].days.append(day) } else { weeks.append(Week(start: start, days: [day])) }
        }
        return weeks
    }

    /// The competition itself, when the plan reaches it.
    private var end: Date? {
        guard let last = days.last, last.daysLeft == 1 else { return nil }
        return Calendar.current.date(byAdding: .day, value: 1, to: last.date)
    }

    var body: some View {
        ScrollView {
            LazyVStack(spacing: Metrics.tileGap) {
                ForEach(Array(weeks.enumerated()), id: \.element.id) { index, week in
                    PageSection(title: index == 0 ? "This week" : index == 1 ? "Next week"
                                : "Week of \(week.start.formatted(.dateTime.day().month(.wide)))") {
                        ForEach(Array(week.days.enumerated()), id: \.element.id) { row, day in
                            if row > 0 { RowLine() }
                            line(date: day.date, title: day.task.title(), detail: index == 0 ? day.task.detail : nil,
                                 symbol: day.task.symbol)
                        }
                    }
                }
                if let end {
                    PageSection {
                        line(date: end, title: stage.title, detail: nil, symbol: "flag")
                    }
                }
                PlainList(rows: [PlainRow(title: "Change your dates", value: "", symbol: "calendar") { pushDates = true }])
                PageNote(note)
            }
            .padding(Metrics.tileGap)
            .padding(.bottom, 24)
        }
        .appCanvas()
        .bluePage("Your plan")
        .navigationDestination(isPresented: $pushDates) { CompetitionDateView() }
    }

    private func line(date: Date, title: String, detail: String?, symbol: String) -> some View {
        HStack(alignment: .center, spacing: 12) {
            IconWell(symbol: symbol)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.appBodyMedium)
                    .foregroundStyle(Palette.textPrimary)
                Text(Calendar.current.isDateInToday(date) ? "Today"
                     : date.formatted(.dateTime.weekday(.wide).day().month(.abbreviated)))
                    .font(.appFootnote)
                    .foregroundStyle(Palette.textSecondary)
                if let detail {
                    Text(detail)
                        .font(.appFootnote)
                        .foregroundStyle(Palette.textSecondary)
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(.vertical, 12)
        .accessibilityElement(children: .combine)
    }

    private var note: String {
        let base = "Your daily questions carry on alongside this. The plan is worked out again each day, so a missed day needs no catching up."
        return end == nil ? "This is the next \(StudyPlan.horizon / 7) weeks. " + base : base
    }
}
