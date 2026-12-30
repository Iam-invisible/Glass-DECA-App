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
    /// Days after this cannot be chosen.
    var latest: Date?

    @State private var month: Date
    private let calendar = Calendar.current
    private let today = Calendar.current.startOfDay(for: Date())

    init(date: Binding<Date?>, latest: Date? = nil) {
        _date = date
        self.latest = latest
        _month = State(initialValue: date.wrappedValue ?? Date())
    }

    private var first: Date {
        calendar.date(from: calendar.dateComponents([.year, .month], from: month)) ?? month
    }

    private var isLastMonth: Bool {
        guard let latest, let next = calendar.date(byAdding: .month, value: 1, to: first) else { return false }
        return next > latest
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
                    .disabled(isLastMonth)
                    .opacity(isLastMonth ? 0.35 : 1)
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
        // A page can fill in the date after this has opened on today's month.
        .onChange(of: date) {
            guard let day = $0, !calendar.isDate(day, equalTo: month, toGranularity: .month) else { return }
            month = day
        }
    }

    private func step(_ by: Int, _ symbol: String, _ label: String) -> some View {
        RoundButton(symbol: symbol, label: label, fill: Palette.cardSunken) {
            month = calendar.date(byAdding: .month, value: by, to: first) ?? month
        }
    }

    private func cell(_ day: Date) -> some View {
        let picked = date.map { calendar.isDate($0, inSameDayAs: day) } ?? false
        let past = day < today || latest.map { day > $0 } == true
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

/// Sets the round and its dates, or clears them.
struct CompetitionDateView: View {
    @EnvironmentObject private var store: AppStore
    @State private var date: Date?
    @State private var examDate: Date?
    @State private var entryDate: Date?
    /// Which of the other dates has its month open.
    @State private var open: Other?

    private enum Other { case exam, entry }

    private var settings: UserSettings { store.settings }
    private var stage: CompetitionStage { settings.competitionStage }
    private var round: EventComponents { settings.roundComponents }
    private var stageChoice: Binding<CompetitionStage> {
        Binding(get: { stage }, set: { settings.competitionStage = $0; open = nil; sync() })
    }

    var body: some View {
        ScrollView {
            VStack(spacing: Metrics.tileGap) {
                VStack(alignment: .leading, spacing: 10) {
                    HeroLabel(settings.daysToCompetition == nil ? stage.title : "Days to \(stage.name)")
                    figure
                    HeroChoice(title: "Round", selection: stageChoice,
                               options: CompetitionStage.allCases) { $0.title }
                        .padding(.horizontal, -8)
                        .padding(.top, 8)
                }
                .padding(.horizontal, 24)
                .padding(.top, pinnedBarHeight)
                .blueHero(bottom: 26)

                VStack(spacing: Metrics.tileGap) {
                    PageSection(title: round.isExamOnly ? "Exam day" : "Competition day") {
                        MonthPicker(date: $date).padding(.vertical, 8)
                    }
                    if date != nil { others }
                }
                .padding(.horizontal, Metrics.tileGap)

                Text("Ask your chapter advisor for the dates. They stay on this phone. Today counts down to them and plans each day before.")
                    .font(.appFootnote)
                    .foregroundStyle(Palette.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 24)
                    .padding(.vertical, 8)

                if date != nil {
                    SecondaryButton(title: "Remove the dates") { date = nil }
                        .padding(.horizontal, 16)
                }
            }
            .padding(.bottom, 30)
        }
        .appCanvas()
        .pinnedBar()
        .onAppear {
            date = settings.competitionDate
            examDate = settings.competitionExamDate
            entryDate = settings.entryDueDate
        }
        .onChange(of: date) {
            guard settings.competitionDate != $0 else { return }
            // The round shown is the one the date is for, chosen or not.
            settings.competitionStage = stage
            settings.competitionDate = $0
            if $0 == nil {
                examDate = nil
                entryDate = nil
                open = nil
            }
            sync()
        }
        .onChange(of: examDate) {
            guard settings.competitionExamDate != $0 else { return }
            settings.competitionExamDate = $0
            sync()
        }
        .onChange(of: entryDate) {
            guard settings.entryDueDate != $0 else { return }
            settings.entryDueDate = $0
            sync()
        }
    }

    private func sync() {
        Task { await store.syncNotifications() }
    }

    /// The dates that can come before the competition, for a round with them.
    @ViewBuilder private var others: some View {
        let hasExam = round.hasExam && !round.isExamOnly
        if hasExam || round.hasWrittenSubmission {
            PageSection {
                if hasExam {
                    row(.exam, title: "Exam", symbol: "timer",
                        value: settings.earlyExamDate.map(short) ?? "Same day",
                        detail: "It can be weeks before, at school.",
                        date: $examDate, clear: "It is on the same day")
                }
                if hasExam && round.hasWrittenSubmission { RowLine() }
                if round.hasWrittenSubmission {
                    row(.entry, title: "Entry due", symbol: "paperplane",
                        value: settings.roundEntryDate.map(short) ?? "Add a date",
                        detail: "The last day to hand in your entry or slides.",
                        date: $entryDate, clear: "Remove this date")
                }
            }
        }
    }

    @ViewBuilder
    private func row(_ other: Other, title: String, symbol: String, value: String, detail: String,
                     date chosen: Binding<Date?>, clear: String) -> some View {
        PlainRowButton(row: PlainRow(title: title, value: value, detail: detail, symbol: symbol) {
            open = open == other ? nil : other
        })
        .accessibilityHint(open == other ? "Closes the calendar" : "Opens a calendar")
        if open == other {
            VStack(spacing: 10) {
                MonthPicker(date: chosen, latest: date)
                if chosen.wrappedValue != nil {
                    PageNoteButton(title: clear) {
                        chosen.wrappedValue = nil
                        open = nil
                    }
                }
            }
            .padding(.bottom, 14)
        }
    }

    private func short(_ date: Date) -> String {
        date.formatted(.dateTime.day().month(.abbreviated))
    }

    @ViewBuilder private var figure: some View {
        if settings.daysToCompetition == 0 {
            TwoTone.hero("Today", size: 58)
        } else if let days = settings.daysToCompetition {
            TwoTone.hero("\(days)", days == 1 ? "day" : "days", rolls: true)
        } else {
            TwoTone.hero("No date", size: 48)
        }
    }
}
