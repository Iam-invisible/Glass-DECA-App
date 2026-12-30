//
//  MonthPicker.swift
//  LCVI DECA Study App
//
//  A month to choose one day from, and the page that sets the competition
//  date with it. Drawn here because the system's date picker looks different
//  on every version of iOS.
//

import SwiftUI

struct MonthPicker: View {
    @Binding var date: Date?

    @State private var month: Date
    private let calendar = Calendar.current
    private let today = Calendar.current.startOfDay(for: Date())

    init(date: Binding<Date?>) {
        _date = date
        _month = State(initialValue: date.wrappedValue ?? Date())
    }

    private var first: Date {
        calendar.date(from: calendar.dateComponents([.year, .month], from: month)) ?? month
    }

    /// Nil for the blanks before the 1st.
    private var cells: [Date?] {
        let blanks = (calendar.component(.weekday, from: first) - calendar.firstWeekday + 7) % 7
        let days = calendar.range(of: .day, in: .month, for: first)?.count ?? 30
        return Array(repeating: nil, count: blanks)
            + (0..<days).map { calendar.date(byAdding: .day, value: $0, to: first) }
    }

    private var weekdays: [String] {
        let names = calendar.veryShortStandaloneWeekdaySymbols
        return Array(names[(calendar.firstWeekday - 1)...] + names[..<(calendar.firstWeekday - 1)])
    }

    var body: some View {
        VStack(spacing: 10) {
            HStack {
                Text(first.formatted(.dateTime.month(.wide).year()))
                    .font(.appSectionTitle)
                    .foregroundStyle(Palette.textPrimary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                step(-1, "chevron.left", "Previous month")
                    .disabled(first <= today)
                    .opacity(first <= today ? 0.35 : 1)
                step(1, "chevron.right", "Next month")
            }
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 0), count: 7), spacing: 2) {
                ForEach(Array(weekdays.enumerated()), id: \.offset) { _, name in
                    Text(name)
                        .font(.appFootnote)
                        .foregroundStyle(Palette.textSecondary)
                        .frame(height: 28)
                        .accessibilityHidden(true)
                }
                ForEach(Array(cells.enumerated()), id: \.offset) { _, day in
                    if let day { cell(day) } else { Color.clear.frame(height: 44) }
                }
            }
            // Seven across leaves no room for the largest figures.
            .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        }
    }

    private func step(_ by: Int, _ symbol: String, _ label: String) -> some View {
        RoundButton(symbol: symbol, label: label, fill: Palette.cardSunken) {
            month = calendar.date(byAdding: .month, value: by, to: first) ?? month
        }
    }

    private func cell(_ day: Date) -> some View {
        let picked = date.map { calendar.isDate($0, inSameDayAs: day) } ?? false
        let past = day < today
        return Button {
            Haptics.select()
            date = day
        } label: {
            Text("\(calendar.component(.day, from: day))")
                .font(.appCallout.weight(picked ? .semibold : .medium))
                .monospacedDigit()
                .foregroundStyle(picked ? Palette.markFillInk : past ? Palette.textTertiary : Palette.textPrimary)
                .frame(width: 42, height: 42)
                .background(Circle().fill(picked ? Palette.markFill : .clear))
                .frame(maxWidth: .infinity, minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(past)
        .accessibilityLabel(day.formatted(.dateTime.weekday(.wide).day().month(.wide)))
        .accessibilityAddTraits(picked ? .isSelected : [])
    }
}

/// Sets, changes or clears the day the student competes.
struct CompetitionDateView: View {
    @EnvironmentObject private var store: AppStore
    @State private var date: Date?

    var body: some View {
        ScrollView {
            VStack(spacing: Metrics.tileGap) {
                VStack(alignment: .leading, spacing: 10) {
                    HeroLabel(store.settings.competitionStage.title)
                    figure
                }
                .padding(.horizontal, 24)
                .padding(.top, pinnedBarHeight)
                .blueHero(bottom: 26)

                MonthPicker(date: $date)
                    .appCard()
                    .padding(.horizontal, Metrics.tileGap)

                Text("Ask your chapter advisor for the date. It stays on this phone, and sets the countdown on Today and in your reminders.")
                    .font(.appFootnote)
                    .foregroundStyle(Palette.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 24)
                    .padding(.vertical, 8)

                if date != nil {
                    SecondaryButton(title: "Remove the date") { date = nil }
                        .padding(.horizontal, 16)
                }
            }
            .padding(.bottom, 30)
        }
        .appCanvas()
        .pinnedBar()
        .onAppear { date = store.settings.competitionDate }
        .onChange(of: date) {
            guard store.settings.competitionDate != $0 else { return }
            store.settings.competitionDate = $0
            Task { await store.syncNotifications() }
        }
    }

    @ViewBuilder private var figure: some View {
        if store.settings.daysToCompetition == 0 {
            TwoTone.hero("Today", size: 58)
        } else if let days = store.settings.daysToCompetition {
            TwoTone.hero("\(days)", days == 1 ? "day" : "days", rolls: true)
        } else {
            TwoTone.hero("No date", size: 48)
        }
    }
}
