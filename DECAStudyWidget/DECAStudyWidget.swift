//
//  DECAStudyWidget.swift
//  DECAStudyWidget
//
//  Home-screen widgets: daily progress, streak, questions remaining, quick
//  launch and a full overview. All data is read from the app's local snapshot.
//
//  A widget is the app's blue or the app's white card. Each root frame sets an
//  explicit alignment.
//

import SwiftUI
import WidgetKit

// MARK: - Timeline

struct DECAEntry: TimelineEntry {
    let date: Date
    let snapshot: WidgetSnapshot
    let isPlaceholder: Bool
}

struct DECAProvider: TimelineProvider {
    func placeholder(in context: Context) -> DECAEntry {
        DECAEntry(date: Date(), snapshot: .sample, isPlaceholder: true)
    }

    func getSnapshot(in context: Context, completion: @escaping (DECAEntry) -> Void) {
        completion(entry(at: Date(), stored: WidgetStore.read(), isPreview: context.isPreview))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<DECAEntry>) -> Void) {
        let stored = WidgetStore.read()
        let calendar = Calendar.current
        let now = Date()
        let today = calendar.startOfDay(for: now)

        // The app reloads timelines whenever progress changes, but only while
        // it runs. Each midnight gets its own entry, so today's counts go back
        // to zero and a lapsed streak shows as lapsed on a phone that has not
        // opened Glass since. A week of them, as the daily fact has, in case
        // WidgetKit is slow to ask again.
        var entries = [entry(at: now, stored: stored, isPreview: false)]
        for day in 1...7 {
            guard let midnight = calendar.date(byAdding: .day, value: day, to: today) else { continue }
            entries.append(entry(at: midnight, stored: stored, isPreview: false))
        }
        let refresh = calendar.date(byAdding: .day, value: 1, to: today) ?? now.addingTimeInterval(86_400)
        completion(Timeline(entries: entries, policy: .after(refresh)))
    }

    /// The stored snapshot as it stands at `date`. With nothing stored yet the
    /// gallery shows the sample, and a placed widget shows zeros and asks for
    /// Glass to be opened, so it never passes the sample's streak off as the
    /// student's.
    private func entry(at date: Date, stored: WidgetSnapshot?, isPreview: Bool) -> DECAEntry {
        guard let stored else {
            return DECAEntry(date: date,
                             snapshot: isPreview ? .sample : .empty,
                             isPlaceholder: !isPreview)
        }
        return DECAEntry(date: date, snapshot: stored.asOf(date), isPlaceholder: false)
    }
}

// MARK: - Daily progress

struct DailyProgressWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "DECADailyProgress", provider: DECAProvider()) { entry in
            DailyProgressWidgetView(entry: entry)
        }
        .configurationDisplayName("Daily progress")
        .description("Your daily question goal and how many are left today.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

struct DailyProgressWidgetView: View {
    let entry: DECAEntry
    @Environment(\.widgetFamily) private var family

    private var snapshot: WidgetSnapshot { entry.snapshot }

    var body: some View {
        Group {
            if family == .systemMedium { medium } else { small }
        }
        .foregroundStyle(.white)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .widgetURL(WidgetLink.dailyPractice)
        .blueWidget()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Glass daily goal")
        .accessibilityValue(accessibilityValue)
    }

    private var figure: some View {
        WidgetFigure(value: "\(snapshot.answeredToday)", unit: "/\(snapshot.goal)",
                     size: 46, ink: .white, quiet: WidgetPalette.quiet)
    }

    private var small: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Today").font(WidgetType.sans(15, weight: .medium))
            Spacer(minLength: 0)
            figure
            WidgetBlocks(done: snapshot.answeredToday, total: snapshot.goal)
                .padding(.top, 2)
            Text(statusLine)
                .font(WidgetType.sans(13))
                .lineLimit(2)
                .minimumScaleFactor(0.8)
                .padding(.top, 9)
        }
    }

    private var medium: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Text("Today").font(WidgetType.sans(15, weight: .medium))
                Spacer(minLength: 0)
                if snapshot.streak > 0 { fact("flame.fill", "\(snapshot.streak) day\(snapshot.streak == 1 ? "" : "s")") }
                if snapshot.dueForReview > 0 { fact("arrow.counterclockwise", "\(snapshot.dueForReview) due") }
            }
            Spacer(minLength: 0)
            HStack(alignment: .lastTextBaseline, spacing: 12) {
                figure
                Spacer(minLength: 0)
                Text(statusLine)
                    .font(WidgetType.sans(14))
                    .multilineTextAlignment(.trailing)
                    .lineLimit(2)
                    .minimumScaleFactor(0.8)
            }
            WidgetBlocks(done: snapshot.answeredToday, total: snapshot.goal, height: 22)
                .padding(.top, 4)
        }
    }

    private func fact(_ symbol: String, _ text: String) -> some View {
        HStack(spacing: 4) {
            if symbol == "flame.fill" {
                WidgetFlame(size: 11)
            } else {
                Image(systemName: symbol).font(.system(size: 11, weight: .semibold))
            }
            Text(text).font(WidgetType.sans(13, weight: .medium))
        }
        .lineLimit(1)
        .padding(.horizontal, 9)
        .padding(.vertical, 4)
        .background(Capsule(style: .continuous).fill(Color.white.opacity(0.16)))
    }

    private var statusLine: String {
        if entry.isPlaceholder { return "Open Glass to start tracking" }
        if snapshot.goalMet { return "Goal met today" }
        return "\(snapshot.remaining) question\(snapshot.remaining == 1 ? "" : "s") to go"
    }

    private var accessibilityValue: String {
        entry.isPlaceholder
            ? statusLine
            : "\(snapshot.answeredToday) of \(snapshot.goal) questions answered, \(snapshot.streak) day streak"
    }
}

// MARK: - Streak

struct StreakWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "DECAStreak", provider: DECAProvider()) { entry in
            StreakWidgetView(entry: entry)
        }
        .configurationDisplayName("Streak")
        .description("Your current streak and streak freezes.")
        .supportedFamilies([.systemSmall])
    }
}

struct StreakWidgetView: View {
    let entry: DECAEntry
    private var snapshot: WidgetSnapshot { entry.snapshot }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 5) {
                Text("Streak")
                    .font(WidgetType.sans(15, weight: .medium))
                    .foregroundStyle(WidgetPalette.textPrimary)
                Spacer(minLength: 0)
                WidgetFlame(size: 16)
                    .foregroundStyle(snapshot.streak > 0 ? WidgetPalette.flame : WidgetPalette.textTertiary)
                    .widgetAccentable()
            }

            Spacer(minLength: 0)

            WidgetFigure(value: "\(snapshot.streak)", unit: snapshot.streak == 1 ? " day" : " days", size: 46)

            // Ten blocks, because every tenth day of a run earns a freeze.
            WidgetBlocks(done: snapshot.streak % 10, total: 10,
                         lit: WidgetPalette.lit, unlit: WidgetPalette.well)
                .padding(.top, 2)

            Text(note)
                .font(WidgetType.sans(13))
                .foregroundStyle(WidgetPalette.textSecondary)
                .lineLimit(2)
                .minimumScaleFactor(0.8)
                .padding(.top, 9)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .widgetURL(WidgetLink.dailyPractice)
        .cardWidget()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Glass streak")
        .accessibilityValue(spokenValue)
    }

    private var note: String {
        if entry.isPlaceholder { return "Open Glass to start tracking" }
        if snapshot.freezes > 0 { return "\(snapshot.freezes) freeze\(snapshot.freezes == 1 ? "" : "s") ready" }
        return "\(daysToFreeze) day\(daysToFreeze == 1 ? "" : "s") to a freeze"
    }

    /// A freeze is earned every tenth day of a run, so this is 1 to 10.
    private var daysToFreeze: Int { 10 - snapshot.streak % 10 }

    private var spokenValue: String {
        if entry.isPlaceholder { return "Open Glass to start tracking" }
        let days = "\(snapshot.streak) day\(snapshot.streak == 1 ? "" : "s")"
        return "\(days), \(snapshot.freezes) freeze\(snapshot.freezes == 1 ? "" : "s")"
    }
}

// MARK: - Questions remaining

struct RemainingWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "DECARemaining", provider: DECAProvider()) { entry in
            RemainingWidgetView(entry: entry)
        }
        .configurationDisplayName("Questions remaining")
        .description("How many questions are left in today's goal.")
        .supportedFamilies([.systemSmall])
    }
}

struct RemainingWidgetView: View {
    let entry: DECAEntry
    private var snapshot: WidgetSnapshot { entry.snapshot }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 5) {
                Text("Up next")
                    .font(WidgetType.sans(15, weight: .medium))
                    .foregroundStyle(WidgetPalette.textPrimary)
                Spacer(minLength: 0)
                Image(systemName: snapshot.goalMet && !entry.isPlaceholder ? "checkmark.circle.fill" : "target")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(snapshot.goalMet && !entry.isPlaceholder ? WidgetPalette.success : WidgetPalette.textSecondary)
                    .widgetAccentable()
            }

            Spacer(minLength: 0)

            WidgetFigure(value: hero, size: showsWord ? 36 : 58)

            Text(caption)
                .font(WidgetType.sans(13))
                .foregroundStyle(WidgetPalette.textSecondary)
                .lineLimit(2)
                .minimumScaleFactor(0.8)

            if snapshot.dueForReview > 0 {
                Text("\(snapshot.dueForReview) to review")
                    .font(WidgetType.sans(13, weight: .medium))
                    .foregroundStyle(WidgetPalette.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .padding(.top, 5)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .widgetURL(WidgetLink.dailyPractice)
        .cardWidget()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Questions remaining today")
        .accessibilityValue(entry.isPlaceholder ? caption : "\(snapshot.remaining)")
    }

    /// Before Glass has written anything there is no goal to count down, so
    /// the figure would be the default goal passed off as the student's.
    private var showsWord: Bool { entry.isPlaceholder || snapshot.goalMet }

    private var hero: String {
        if entry.isPlaceholder { return "Start" }
        return snapshot.goalMet ? "Done" : "\(snapshot.remaining)"
    }

    private var caption: String {
        if entry.isPlaceholder { return "Open Glass to set your goal" }
        return snapshot.goalMet
            ? "Goal met today"
            : "question\(snapshot.remaining == 1 ? "" : "s") left today"
    }
}

// MARK: - Quick launch

struct QuickLaunchWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "DECAQuickLaunch", provider: DECAProvider()) { entry in
            QuickLaunchWidgetView(entry: entry)
        }
        .configurationDisplayName("Quick launch")
        .description("Open Daily practice or Exam Cram.")
        .supportedFamilies([.systemMedium])
    }
}

struct QuickLaunchWidgetView: View {
    let entry: DECAEntry
    private var snapshot: WidgetSnapshot { entry.snapshot }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline) {
                Text("Today").font(WidgetType.sans(15, weight: .medium))
                Spacer(minLength: 4)
                Text(headline).font(WidgetType.sans(14))
            }
            .foregroundStyle(.white)
            .lineLimit(1)

            WidgetBlocks(done: snapshot.answeredToday, total: snapshot.goal, height: 14)
                .padding(.top, 10)
                .accessibilityHidden(true)

            Spacer(minLength: 10)

            HStack(spacing: 8) {
                Link(destination: WidgetLink.dailyPractice) {
                    WidgetTap(title: "Practise", symbol: "play.fill", filled: true)
                }
                Link(destination: WidgetLink.examCram) {
                    WidgetTap(title: "Exam Cram", symbol: "bolt.fill")
                }
            }
            .frame(height: 50)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        // Give non-link regions and VoiceOver users a predictable destination.
        .widgetURL(WidgetLink.dailyPractice)
        .blueWidget()
    }

    private var headline: String {
        if entry.isPlaceholder { return "Open Glass" }
        return snapshot.goalMet ? "Goal met" : "\(snapshot.answeredToday) of \(snapshot.goal)"
    }
}

// MARK: - Overview

/// The large widget with daily goals, progress details, and study shortcuts.
struct OverviewWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "DECAOverview", provider: DECAProvider()) { entry in
            OverviewWidgetView(entry: entry)
        }
        .configurationDisplayName("Study overview")
        .description("Both daily goals, your accuracy, review queue, mistakes and weakest indicator.")
        .supportedFamilies(OverviewWidget.families)
    }

    /// `systemExtraLarge` exists only on iPad; listing it is harmless on
    /// iPhone, where the system simply never offers that size.
    static var families: [WidgetFamily] {
        [.systemLarge, .systemExtraLarge]
    }
}

struct OverviewWidgetView: View {
    let entry: DECAEntry
    @Environment(\.widgetFamily) private var family

    private var snapshot: WidgetSnapshot { entry.snapshot }
    private var isExtraLarge: Bool { family == .systemExtraLarge }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline) {
                Text("Today").font(WidgetType.sans(16, weight: .medium))
                Spacer(minLength: 4)
                Text(headline).font(WidgetType.sans(14))
            }
            .lineLimit(1)

            HStack(alignment: .lastTextBaseline) {
                WidgetFigure(value: "\(snapshot.answeredToday)", unit: "/\(snapshot.goal)",
                             size: 52, ink: .white, quiet: WidgetPalette.quiet)
                Spacer(minLength: 8)
                if snapshot.showsQuickThink {
                    Link(destination: WidgetLink.quickThink) {
                        Text("Quick Think \(snapshot.quickThinkToday)/\(snapshot.quickThinkGoal)")
                            .font(WidgetType.sans(14, weight: .medium))
                            .lineLimit(1)
                    }
                }
            }
            WidgetBlocks(done: snapshot.answeredToday, total: snapshot.goal, height: 18)
                .padding(.top, 2)
                .accessibilityHidden(true)

            Spacer(minLength: 10)

            HStack(spacing: 6) {
                ForEach(cells, id: \.label) { cell in
                    VStack(alignment: .leading, spacing: 1) {
                        WidgetFigure(value: cell.value, size: 24, ink: .white)
                        Text(cell.label)
                            .font(WidgetType.sans(12))
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(cell.spoken)
                    .accessibilityValue(cell.value)
                }
            }

            if !snapshot.weakestText.isEmpty {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Practise next").font(WidgetType.sans(12))
                        .foregroundStyle(WidgetPalette.quiet)
                    Text(snapshot.weakestText)
                        .font(WidgetType.sans(14, weight: .medium))
                        .lineLimit(2)
                        .minimumScaleFactor(0.8)
                }
                .padding(.top, 10)
                .accessibilityElement(children: .combine)
            }

            Spacer(minLength: 10)

            HStack(spacing: 8) {
                Link(destination: WidgetLink.dailyPractice) {
                    WidgetTap(title: "Practise", symbol: "play.fill", filled: true)
                }
                Link(destination: snapshot.dueForReview > 0 ? WidgetLink.reviewDue : WidgetLink.examCram) {
                    WidgetTap(title: snapshot.dueForReview > 0 ? "Review" : "Cram",
                              symbol: snapshot.dueForReview > 0 ? "arrow.counterclockwise" : "bolt.fill")
                }
                Link(destination: WidgetLink.mistakes) {
                    WidgetTap(title: "Mistakes", symbol: "book.closed")
                }
            }
            .frame(height: 46)
        }
        .foregroundStyle(.white)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        // Give non-link regions and VoiceOver users a predictable destination.
        .widgetURL(WidgetLink.dailyPractice)
        .blueWidget()
    }

    private var headline: String {
        if entry.isPlaceholder { return "Open Glass" }
        return snapshot.goalMet ? "Goal met" : "\(snapshot.remaining) to go"
    }

    private var cells: [(value: String, label: String, spoken: String)] {
        var all = [("\(snapshot.streak)", "Day streak", "Day streak"),
                   ("\(snapshot.accuracyPercent)%", "Accuracy", "Accuracy"),
                   ("\(snapshot.dueForReview)", "Due", "Due to review"),
                   ("\(snapshot.openMistakes)", "Mistakes", "Open mistakes")]
        if isExtraLarge {
            all += [(snapshot.totalAnswered.formatted(), "Answered", "Answered"),
                    ("\(snapshot.achievements)", "Badges", "Badges")]
        }
        return all.map { (value: $0.0, label: $0.1, spoken: $0.2) }
    }
}
