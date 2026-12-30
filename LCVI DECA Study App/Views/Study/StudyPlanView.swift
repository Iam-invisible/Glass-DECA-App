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
        case .presentation: return "doc.text"
        case .review:       return "arrow.counterclockwise"
        case .cram:         return "bolt.horizontal"
        case .light:        return "moon"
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
        case .presentation: return "Work on your presentation"
        case .review:       return "Review what is due"
        case .cram:         return "Do an Exam Cram"
        case .light:        return "Keep it light"
        }
    }

    var detail: String {
        switch self {
        case .exam:         return "100 questions in 70 minutes."
        case .goOver:       return "They are in your Mistake Notebook."
        case .practice:     return "This is the area costing you the most marks."
        case .roleplay:     return "Time the preparation as you would on the day."
        case .presentation: return "Tick off your checklist, or time yourself presenting."
        case .review:       return "Nothing new from here. Go back over what you have studied."
        case .cram:         return "A short timed session on what you miss most."
        case .light:        return "Read a few concepts, pack what you need, then stop early."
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
                    note: day.daysLeft == 1 ? "1 day left" : "\(day.daysLeft) days left") {
            PlainRowButton(row: PlainRow(title: day.task.title(area: day.task == .practice ? area?.area.name : nil),
                                         value: isDone ? "Done" : "",
                                         detail: detail,
                                         symbol: isDone ? "checkmark" : day.task.symbol,
                                         action: onStart))
            RowLine()
            PlainRowButton(row: PlainRow(title: "See the whole plan", value: "", action: onOpen))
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
                PageNote(note)
            }
            .padding(Metrics.tileGap)
            .padding(.bottom, 24)
        }
        .appCanvas()
        .bluePage("Your plan")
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
