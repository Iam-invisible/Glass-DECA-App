//
//  StudyCalendar.swift
//  LCVI DECA Study App
//
//  A month of study days, with the streak drawn through them.
//
//  This replaces a seven-bar chart. Seven bars answer "how did this week go";
//  a calendar answers "when do I actually study", which is the question a
//  streak is about — and it is the shape people already read without being
//  taught, because every other calendar they own works this way.
//
//  **The streak is a band, not a number.** The days that make up the current
//  run are joined into a continuous track behind the dates, so a run reads as a
//  run and a gap reads as a gap. The count is said once, in the caption. §5
//  reserves the accent for the streak — "the accent is left almost entirely to
//  the streak, which is the app's answer to the reference's one coloured
//  figure" — and this is that, spent on the one object the streak belongs to.
//
//  **The day states are a shape ladder, not a palette.** Nothing drawn, a ring,
//  a solid fill. Colour agrees with the shape but never carries the meaning
//  alone, which is what a calendar needs when Differentiate Without Color is on
//  and there is no room in a 42pt cell for a glyph beside a date.
//
//  **Freezes are on it.** The app can rescue a missed day and never showed a
//  student where that happened; a run with an unexplained hole in it looks like
//  a bug in the app rather than a feature that saved them.
//
//  One thing the bar chart did that this does not: print the number of
//  questions answered on each day. A calendar cell carries a date. The counts
//  are in the VoiceOver reading of every cell, and the day's own figures are on
//  the hero above.
//

import SwiftUI

struct StudyCalendar: View {
    /// Chronological, back-filled, ending today — `StreakService.history`.
    let days: [DailyProgressSnapshot]
    let streak: StreakState

    @Environment(\.glassDifferentiateWithoutColor) private var differentiateWithoutColor
    @Environment(\.dynamicTypeSize) private var typeSize

    @State private var monthOffset = 0

    private var isAX: Bool { typeSize.isAccessibilitySize }
    private var cellHeight: CGFloat { isAX ? 52 : 42 }
    private var bandHeight: CGFloat { isAX ? 42 : 34 }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            monthBar
            weekdayHeader

            VStack(spacing: 2) {
                ForEach(Array(weeks.enumerated()), id: \.offset) { _, week in
                    weekRow(week)
                }
            }

            ChartKey(items: [
                .init(color: Palette.success, label: "Goal met"),
                .init(color: Palette.cardSunken, label: "Some practice"),
                .init(color: Palette.emphasisSoft, glyph: "snowflake", label: "Freeze used")
            ])
        }
    }

    // MARK: The month

    private var monthBar: some View {
        HStack(spacing: 0) {
            Text(Self.monthTitle.string(from: monthStart))
                .font(.appTileTitle)
                .foregroundStyle(Palette.textPrimary)
                .accessibilityAddTraits(.isHeader)

            Spacer(minLength: 8)

            stepButton("chevron.left", enabled: canStepBack) { step(-1) }
            stepButton("chevron.right", enabled: monthOffset < 0) { step(1) }
        }
    }

    private func stepButton(_ symbol: String, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(enabled ? Palette.textPrimary : Palette.inactive)
                .hitTarget(34)
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
        .accessibilityLabel(symbol == "chevron.left" ? "Previous month" : "Next month")
    }

    private func step(_ delta: Int) {
        Haptics.select()
        withAnimation(Motion.quick) { monthOffset += delta }
    }

    private var weekdayHeader: some View {
        HStack(spacing: 0) {
            ForEach(weekdaySymbols, id: \.self) { symbol in
                Text(symbol)
                    .font(.appSans(10, weight: .medium))
                    .foregroundStyle(Palette.textSecondary)
                    .frame(maxWidth: .infinity)
            }
        }
        .accessibilityHidden(true)
    }

    // MARK: Weeks

    /// `spacing: 0` is load-bearing: the streak band fills each cell's full
    /// width, so neighbouring days in one run meet with no seam and the run
    /// reads as a single track.
    private func weekRow(_ week: [Day]) -> some View {
        HStack(spacing: 0) {
            ForEach(week) { day in
                ZStack {
                    band(for: day, in: week)
                    mark(day)
                }
                .frame(maxWidth: .infinity)
                .frame(height: cellHeight)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(reading(day))
            }
        }
    }

    @ViewBuilder
    private func band(for day: Day, in week: [Day]) -> some View {
        if day.inStreak {
            let index = week.firstIndex(where: { $0.id == day.id }) ?? 0
            let joinsBefore = index > 0 && week[index - 1].inStreak
            let joinsAfter = index < week.count - 1 && week[index + 1].inStreak
            let end = bandHeight / 2

            UnevenRoundedRectangle(topLeadingRadius: joinsBefore ? 0 : end,
                                   bottomLeadingRadius: joinsBefore ? 0 : end,
                                   bottomTrailingRadius: joinsAfter ? 0 : end,
                                   topTrailingRadius: joinsAfter ? 0 : end,
                                   style: .continuous)
                .fill(Palette.accentSoft)
                .frame(height: bandHeight)
        }
    }

    @ViewBuilder
    private func mark(_ day: Day) -> some View {
        if let date = day.date {
            ZStack {
                switch day.state {
                case .met:
                    Circle().fill(Palette.success)
                case .partial:
                    Circle().strokeBorder(Palette.textSecondary, lineWidth: 1.5)
                case .frozen:
                    Circle().fill(Palette.emphasisSoft)
                case .none, .future:
                    Color.clear
                }

                if day.state == .frozen, differentiateWithoutColor {
                    Image(systemName: "snowflake")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundStyle(Palette.emphasis)
                        .offset(y: -11)
                        .decorative()
                }

                Text(Self.dayNumber.string(from: date))
                    .font(.appCaption)
                    .foregroundStyle(numberColor(day))
                    .monospacedDigit()
                    .minimumScaleFactor(0.8)
            }
            .frame(width: bandHeight, height: bandHeight)
            .overlay {
                if day.isToday {
                    Circle().strokeBorder(Palette.accent, lineWidth: 1.5)
                        .frame(width: bandHeight, height: bandHeight)
                }
            }
        }
    }

    private func numberColor(_ day: Day) -> Color {
        switch day.state {
        case .met:     return Palette.canvas
        case .frozen:  return Palette.emphasis
        case .future:  return Palette.inactive
        case .partial: return Palette.textPrimary
        case .none:    return Palette.textSecondary
        }
    }

    private func reading(_ day: Day) -> String {
        guard let date = day.date else { return "" }
        let when = Self.spoken.string(from: date)
        switch day.state {
        case .future:  return "\(when), not yet"
        case .frozen:  return "\(when), streak freeze used"
        case .none:    return "\(when), nothing answered"
        case .partial, .met:
            let met = day.state == .met ? ", goal met" : ""
            return "\(when), \(day.answered) of \(day.goal) questions\(met)"
        }
    }
}

// MARK: - The month's days

extension StudyCalendar {

    enum DayState { case none, partial, met, frozen, future }

    /// Carries its own figures. Reading them back out of a dictionary keyed by
    /// day meant rebuilding a 365-entry dictionary once per cell, per render.
    struct Day: Identifiable {
        let id: Int
        let date: Date?
        let key: String
        let state: DayState
        let inStreak: Bool
        let isToday: Bool
        var answered: Int = 0
        var goal: Int = 0
    }

    private var calendar: Calendar { Calendar.current }

    /// The days of the current run, walked back from the last completed day.
    /// Computed rather than stored so it cannot disagree with the count in the
    /// caption, which comes from the same `StreakState`.
    private var streakKeys: Set<String> {
        guard streak.current > 0,
              let lastKey = streak.lastCompletedDayKey,
              let last = DayKey.date(from: lastKey) else { return [] }
        // A loop rather than a `compactMap`: `DayKey.key(for:)` is main-actor
        // isolated under `SWIFT_DEFAULT_ACTOR_ISOLATION` (§8.21), and handing it
        // to a closure that is inferred nonisolated is a warning — an error
        // under Swift 6.
        var keys: Set<String> = []
        for offset in 0..<streak.current {
            if let date = calendar.date(byAdding: .day, value: -offset, to: last) {
                keys.insert(DayKey.key(for: date))
            }
        }
        return keys
    }

    private var monthStart: Date {
        let today = calendar.startOfDay(for: Date())
        let base = calendar.date(byAdding: .month, value: monthOffset, to: today) ?? today
        return calendar.date(from: calendar.dateComponents([.year, .month], from: base)) ?? base
    }

    /// Stops where the data does. A calendar that scrolls back into empty years
    /// is a calendar that says nothing, slowly.
    private var canStepBack: Bool {
        guard let first = days.first,
              let earliest = DayKey.date(from: first.dayKey),
              let previous = calendar.date(byAdding: .month, value: -1, to: monthStart),
              let earliestMonth = calendar.date(from: calendar.dateComponents([.year, .month], from: earliest))
        else { return false }
        return previous >= earliestMonth
    }

    private var weekdaySymbols: [String] {
        let symbols = calendar.veryShortStandaloneWeekdaySymbols
        let first = calendar.firstWeekday - 1
        return Array(symbols[first...] + symbols[..<first])
    }

    private var weeks: [[Day]] {
        let today = calendar.startOfDay(for: Date())
        let byKey = Dictionary(days.map { ($0.dayKey, $0) }, uniquingKeysWith: { _, latest in latest })
        let frozen = Set(streak.frozenDayKeys)
        let runKeys = streakKeys
        let count = calendar.range(of: .day, in: .month, for: monthStart)?.count ?? 30
        let leading = (calendar.component(.weekday, from: monthStart) - calendar.firstWeekday + 7) % 7

        var cells: [Day] = (0..<leading).map {
            Day(id: -$0 - 1, date: nil, key: "", state: .none, inStreak: false, isToday: false)
        }

        for offset in 0..<count {
            guard let date = calendar.date(byAdding: .day, value: offset, to: monthStart) else { continue }
            let key = DayKey.key(for: date)
            let snapshot = byKey[key]
            let state: DayState
            if date > today {
                state = .future
            } else if frozen.contains(key) {
                state = .frozen
            } else if snapshot?.goalMet == true {
                state = .met
            } else if (snapshot?.answered ?? 0) > 0 {
                state = .partial
            } else {
                state = .none
            }
            cells.append(Day(id: offset, date: date, key: key, state: state,
                             inStreak: runKeys.contains(key),
                             isToday: calendar.isDate(date, inSameDayAs: today),
                             answered: snapshot?.answered ?? 0,
                             goal: snapshot?.goal ?? 0))
        }

        while cells.count % 7 != 0 {
            cells.append(Day(id: 1_000 + cells.count, date: nil, key: "",
                             state: .none, inStreak: false, isToday: false))
        }

        return stride(from: 0, to: cells.count, by: 7).map { Array(cells[$0..<$0 + 7]) }
    }

    fileprivate static let monthTitle: DateFormatter = {
        let formatter = DateFormatter()
        formatter.setLocalizedDateFormatFromTemplate("MMMM yyyy")
        return formatter
    }()

    fileprivate static let dayNumber: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "d"
        return formatter
    }()

    fileprivate static let spoken: DateFormatter = {
        let formatter = DateFormatter()
        formatter.setLocalizedDateFormatFromTemplate("EEEEdMMMM")
        return formatter
    }()
}
