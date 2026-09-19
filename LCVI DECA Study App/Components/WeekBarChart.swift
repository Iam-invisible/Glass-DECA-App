//
//  WeekBarChart.swift
//  LCVI DECA Study App
//
//  The last seven days, with its numbers on it.
//
//  This was inline in `ProgressDashboardView` and it showed **no figures at
//  all** — seven bars, seven single letters, no scale, no goal, no key. The
//  counts existed and were handed to VoiceOver and to nobody else, so a
//  sighted student could see that Tuesday was taller than Monday and could not
//  learn either number, or whether either day had met the goal.
//
//  Four things were added and only one of them costs height:
//
//  • **The count sits above its own bar.** Above rather than inside, which also
//    fixes a defect: the goal-met checkmark used to draw *inside* the bar, and
//    a goal-met day next to a day with five times the answers has a bar a few
//    points tall with no room for a glyph.
//  • **The goal line is free.** `barFraction`'s peak is already
//    `max(answered, goal)`, so a rule at the goal is always inside the plot.
//  • **The weekday labels are three letters**, not one. `"EEEEE"` gives
//    `M T W T F S S` — two Ts and two Ss, which names nothing.
//  • **The key** is the only new height, and the group gap it now sits in pays
//    for it.
//
//  The bars lose 15pt of their height to the headroom the counts sit in, which
//  is taken off every bar equally, so nothing about the comparison changes.
//  Above AX1 the headroom collapses and the counts go away — they are
//  `appSans(10)` by design, matching the weekday labels, and 10pt is the wrong
//  answer for someone who asked for 310%. VoiceOver carries the figures there,
//  as it always did.
//

import SwiftUI

struct WeekBarChart: View {
    let days: [DailyProgressSnapshot]
    let goal: Int
    var plotHeight: CGFloat = 66

    @Environment(\.accessibilityDifferentiateWithoutColor) private var differentiateWithoutColor
    @Environment(\.dynamicTypeSize) private var typeSize

    private var isAX: Bool { typeSize.isAccessibilitySize }

    /// Headroom above the tallest bar, where the counts live.
    private var markHeight: CGFloat { isAX ? 0 : 15 }

    /// The scale every bar is measured against. The goal is inside it, which is
    /// what guarantees the goal rule lands within the plot.
    private var peak: Int { max(1, days.map(\.answered).max() ?? 1, goal) }

    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            ZStack(alignment: .topLeading) {
                goalRule
                HStack(alignment: .bottom, spacing: 7) {
                    ForEach(days, id: \.dayKey) { column($0) }
                }
            }

            ChartKey(items: [
                .init(color: Palette.success, glyph: "checkmark", label: "Goal met"),
                .init(color: Palette.emphasis, label: "Some practice"),
                .init(color: Palette.cardSunken, label: "Nothing")
            ])
        }
    }

    // MARK: Columns

    private func column(_ day: DailyProgressSnapshot) -> some View {
        VStack(spacing: 6) {
            VStack(spacing: 0) {
                Spacer(minLength: 0)
                marks(day)
                RoundedRectangle(cornerRadius: 5, style: .continuous)
                    .fill(fill(day))
                    .frame(height: max(6, (plotHeight - markHeight) * fraction(day)))
            }
            .frame(height: plotHeight)

            Text(Self.shortWeekday.string(from: date(day)))
                .font(.appSans(10, weight: .medium))
                .foregroundStyle(Palette.textSecondary)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(Self.fullWeekday.string(from: date(day))): \(day.answered) of \(day.goal) questions")
        .accessibilityValue(day.goalMet ? "Goal met" : "")
    }

    /// The count, and the goal-met mark when colour cannot be relied on. Keeps
    /// its height even when it draws nothing, so every bar is on one scale.
    @ViewBuilder
    private func marks(_ day: DailyProgressSnapshot) -> some View {
        if !isAX {
            HStack(spacing: 3) {
                if differentiateWithoutColor, day.goalMet {
                    Image(systemName: "checkmark")
                        .font(.system(size: 7, weight: .black))
                        .foregroundStyle(Palette.success)
                }
                if day.answered > 0 {
                    Text("\(day.answered)")
                        .font(.appSans(10, weight: .semibold))
                        .foregroundStyle(Palette.textSecondary)
                        .monospacedDigit()
                }
            }
            .frame(height: markHeight)
            .decorative()
        }
    }

    private func fill(_ day: DailyProgressSnapshot) -> Color {
        if day.goalMet { return Palette.success }
        return day.answered > 0 ? Palette.emphasis : Palette.cardSunken
    }

    private func fraction(_ day: DailyProgressSnapshot) -> Double {
        min(1, Double(day.answered) / Double(peak))
    }

    // MARK: The goal line

    /// Sits at the goal's height on the same scale as the bars, behind them.
    /// Dashed and in `strokeStrong` so it reads as a rule rather than as an
    /// eighth bar.
    private var goalRule: some View {
        HStack(spacing: 5) {
            DashedRule()
                .stroke(Palette.strokeStrong, style: StrokeStyle(lineWidth: 1, dash: [3, 3]))
                .frame(height: 1)
            Text("Goal")
                .font(.appSans(9, weight: .medium))
                .foregroundStyle(Palette.textSecondary)
        }
        .offset(y: markHeight + (plotHeight - markHeight) * (1 - min(1, Double(goal) / Double(peak))))
        .decorative()
    }

    // MARK: Dates

    private func date(_ day: DailyProgressSnapshot) -> Date {
        DayKey.date(from: day.dayKey) ?? Date()
    }

    private static let shortWeekday: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "EEE"
        return formatter
    }()

    /// VoiceOver gets the whole word. "Mon" is a label, not a reading.
    private static let fullWeekday: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "EEEE"
        return formatter
    }()
}

/// A horizontal line through the middle of its rect, so a dash pattern has
/// something to run along. `Rectangle().stroke(dash:)` at one point tall draws
/// four dashed edges on top of each other, which is nearly the same picture and
/// not the same thing.
private struct DashedRule: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.midY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
        return path
    }
}
