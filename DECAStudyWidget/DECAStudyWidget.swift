//
//  DECAStudyWidget.swift
//  DECAStudyWidget
//
//  Home-screen widgets: daily progress, streak, questions remaining, quick
//  launch and a full overview. All data is read from the app's local snapshot.
//
//  Home Screen widgets use `WidgetPalette` to match the app. Lock Screen
//  families use system colours because WidgetKit renders them as a vibrancy
//  mask. Each root frame sets an explicit alignment.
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
    private var tint: Color { snapshot.goalMet ? WidgetPalette.success : WidgetPalette.accent }

    var body: some View {
        Group {
            switch family {
            case .systemMedium: medium
            default:            small
            }
        }
        .widgetURL(WidgetLink.dailyPractice)
        .glassWidgetBackground()
    }

    private var small: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 4) {
                Image(systemName: "graduationcap.fill")
                    .font(.system(size: 9, weight: .bold))
                    .foregroundStyle(WidgetPalette.accent)
                    .accessibilityHidden(true)
                Text(snapshot.clusterShortName)
                    .widgetKicker(WidgetPalette.accent)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }

            Spacer(minLength: 0)

            HStack(alignment: .center, spacing: 10) {
                ZStack {
                    WidgetRing(progress: snapshot.fraction, lineWidth: 7, tint: tint)
                        .frame(width: 48, height: 48)
                    Text("\(snapshot.answeredToday)")
                        .font(WidgetType.display(20))
                        .heroNumeral(tint)
                }
                VStack(alignment: .leading, spacing: 3) {
                    Text("of \(snapshot.goal)")
                        .font(WidgetType.sans(12))
                        .foregroundStyle(WidgetPalette.textSecondary)
                    if snapshot.streak > 0 {
                        HStack(spacing: 3) {
                            Image(systemName: "flame.fill").font(.system(size: 9, weight: .bold))
                                .foregroundStyle(WidgetPalette.flame)
                                .accessibilityHidden(true)
                            Text("\(snapshot.streak)")
                                .font(WidgetType.sans(11, weight: .semibold))
                                .foregroundStyle(WidgetPalette.textPrimary)
                        }
                        .glassChip(tint: WidgetPalette.flame)
                    }
                }
            }

            Spacer(minLength: 0)

            // A met goal is page ink beside a green tick, not green text:
            // `success` on the light canvas is 4.43:1 before the sheen lands
            // on it, which is under what an 11pt line needs.
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                if showsDoneTick {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(WidgetPalette.success)
                        .accessibilityHidden(true)
                }
                Text(statusLine)
                    .font(WidgetType.sans(11))
                    .foregroundStyle(showsDoneTick ? WidgetPalette.textPrimary : WidgetPalette.textSecondary)
                    .lineLimit(2)
                    .minimumScaleFactor(0.85)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Glass daily goal")
        .accessibilityValue(accessibilityValue)
    }

    /// Medium layout with a larger ring beside the daily status.
    private var medium: some View {
        HStack(spacing: 16) {
            ZStack {
                WidgetRing(progress: snapshot.fraction, lineWidth: 11, tint: tint)
                    .frame(width: 88, height: 88)
                VStack(spacing: -2) {
                    Text("\(snapshot.answeredToday)")
                        .font(WidgetType.display(30))
                        .heroNumeral(tint)
                        // No shrink floor. That guard was sized for Michroma's
                        // 0.951 em digits; Instrument Serif's are 0.460, so
                        // "999" here measures 36.2pt inside 66pt of ring.
                        .lineLimit(1)
                    Text("of \(snapshot.goal)")
                        .font(WidgetType.sans(11))
                        .foregroundStyle(WidgetPalette.textSecondary)
                }
                .padding(.horizontal, 6)
            }

            VStack(alignment: .center, spacing: 9) {
                Text(snapshot.clusterShortName)
                    .widgetKicker(WidgetPalette.accent)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)

                Text(statusLine)
                    .font(WidgetType.display(20))
                    .foregroundStyle(WidgetPalette.textPrimary)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .minimumScaleFactor(0.75)
                    .fixedSize(horizontal: false, vertical: true)

                HStack(spacing: 7) {
                    // Not a `Label`: `foregroundStyle` colours its glyph and
                    // its text together, and these two want different roles.
                    HStack(spacing: 4) {
                        Image(systemName: "flame.fill")
                            .foregroundStyle(WidgetPalette.flame)
                        Text("\(snapshot.streak)")
                            .foregroundStyle(WidgetPalette.textPrimary)
                    }
                    .glassChip(tint: WidgetPalette.flame)
                    .accessibilityElement(children: .combine)
                    .accessibilityLabel("\(snapshot.streak) day streak")
                    if snapshot.freezes > 0 {
                        HStack(spacing: 4) {
                            Image(systemName: "snowflake")
                                .foregroundStyle(WidgetPalette.emphasis)
                            Text("\(snapshot.freezes)")
                                .foregroundStyle(WidgetPalette.textPrimary)
                        }
                        .glassChip(tint: WidgetPalette.emphasis)
                        .accessibilityElement(children: .combine)
                        .accessibilityLabel("\(snapshot.freezes) streak freeze\(snapshot.freezes == 1 ? "" : "s")")
                    }
                    if snapshot.dueForReview > 0 {
                        HStack(spacing: 4) {
                            Image(systemName: "arrow.triangle.2.circlepath")
                                .foregroundStyle(WidgetPalette.accent)
                            Text("\(snapshot.dueForReview)")
                                .foregroundStyle(WidgetPalette.textPrimary)
                        }
                        .glassChip(tint: WidgetPalette.accent)
                        .accessibilityElement(children: .combine)
                        .accessibilityLabel("\(snapshot.dueForReview) due for review")
                    }
                }
                .font(WidgetType.sans(12, weight: .semibold))
            }
            // Greedy, so the column takes the width the old layout wasted.
            .frame(maxWidth: .infinity)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Glass daily goal")
        .accessibilityValue(accessibilityValue)
    }

    private var showsDoneTick: Bool { snapshot.goalMet && !entry.isPlaceholder }

    private var statusLine: String {
        if entry.isPlaceholder { return "Open Glass to start tracking" }
        if snapshot.goalMet { return "Goal complete for today" }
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
        VStack(alignment: .leading, spacing: 6) {
            Image(systemName: "flame.fill")
                .font(.system(size: 22, weight: .semibold))
                .foregroundStyle(WidgetPalette.flame)
                .shadow(color: WidgetPalette.flame.opacity(0.45), radius: 7)
                .accessibilityHidden(true)

            Spacer(minLength: 0)

            Text("\(snapshot.streak)")
                .font(WidgetType.display(46))
                .heroNumeral(WidgetPalette.emphasis)
                .minimumScaleFactor(0.6)
                .lineLimit(1)

            Text("day streak")
                .font(WidgetType.sans(12))
                .foregroundStyle(WidgetPalette.textSecondary)

            if snapshot.freezes > 0 {
                HStack(spacing: 4) {
                    Image(systemName: "snowflake")
                        .foregroundStyle(WidgetPalette.emphasis)
                    Text("\(snapshot.freezes) freeze\(snapshot.freezes == 1 ? "" : "s")")
                        .foregroundStyle(WidgetPalette.textPrimary)
                }
                .font(WidgetType.sans(11, weight: .semibold))
                .glassChip(tint: WidgetPalette.emphasis)
                .accessibilityElement(children: .combine)
            } else {
                Text(entry.isPlaceholder
                     ? "Open Glass to start tracking"
                     : "\(daysToFreeze) day\(daysToFreeze == 1 ? "" : "s") to a freeze")
                    .font(WidgetType.sans(11))
                    .foregroundStyle(WidgetPalette.textSecondary)
                    .lineLimit(2)
                    .minimumScaleFactor(0.85)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .widgetURL(WidgetLink.dailyPractice)
        .glassWidgetBackground()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Glass streak")
        .accessibilityValue(spokenValue)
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
    private var tint: Color { snapshot.goalMet ? WidgetPalette.success : WidgetPalette.accent }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Image(systemName: snapshot.goalMet ? "checkmark.circle.fill" : "target")
                .font(.system(size: 20, weight: .semibold))
                .foregroundStyle(tint)
                .shadow(color: tint.opacity(0.4), radius: 7)
                .accessibilityHidden(true)

            Spacer(minLength: 0)

            Text(hero)
                .font(WidgetType.display(showsWord ? 30 : 48))
                .heroNumeral(tint)
                .minimumScaleFactor(0.5)
                .lineLimit(1)

            Text(caption)
                .font(WidgetType.sans(12))
                .foregroundStyle(WidgetPalette.textSecondary)
                .lineLimit(2)
                .minimumScaleFactor(0.85)

            if snapshot.dueForReview > 0 {
                HStack(spacing: 4) {
                    Image(systemName: "arrow.triangle.2.circlepath")
                        .foregroundStyle(WidgetPalette.accent)
                    Text("\(snapshot.dueForReview) due")
                        .foregroundStyle(WidgetPalette.textPrimary)
                }
                .font(WidgetType.sans(11, weight: .semibold))
                .glassChip(tint: WidgetPalette.accent)
                .accessibilityElement(children: .combine)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .widgetURL(WidgetLink.dailyPractice)
        .glassWidgetBackground()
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
            ? "Goal complete today"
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
    @Environment(\.widgetRenderingMode) private var renderingMode
    private var snapshot: WidgetSnapshot { entry.snapshot }

    var body: some View {
        VStack(spacing: 9) {
            HStack {
                Text(snapshot.clusterShortName)
                    .widgetKicker(WidgetPalette.accent)
                    .lineLimit(1)
                Spacer(minLength: 4)
                // Page ink: this corner is where the sheen is brightest, and
                // `success` or `textSecondary` there read 3.4:1. The tick
                // carries "done" instead of the text colour.
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    if snapshot.goalMet && !entry.isPlaceholder {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(WidgetPalette.success)
                            .accessibilityHidden(true)
                    }
                    Text(headline)
                        .font(WidgetType.sans(12))
                        .foregroundStyle(WidgetPalette.textPrimary)
                }
            }

            HStack(spacing: 10) {
                Link(destination: WidgetLink.dailyPractice) {
                    tile(title: "Daily practice",
                         symbol: "play.fill",
                         tint: WidgetPalette.accent,
                         prominent: true)
                }
                Link(destination: WidgetLink.examCram) {
                    tile(title: "Exam Cram",
                         symbol: "bolt.fill",
                         tint: WidgetPalette.emphasis,
                         prominent: false)
                }
            }
        }
        // Explicit `.top`: without it this frame centres the stack and the
        // header floats away from the widget's top edge.
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        // Give non-link regions and VoiceOver users a predictable destination.
        .widgetURL(WidgetLink.dailyPractice)
        .glassWidgetBackground()
    }

    private var headline: String {
        if entry.isPlaceholder { return "Open Glass" }
        return snapshot.goalMet
            ? "Goal complete"
            : "\(snapshot.answeredToday)/\(snapshot.goal) today"
    }

    private func tile(title: String, symbol: String, tint: Color, prominent: Bool) -> some View {
        // Tinted and clear Home Screens flatten a filled tile and its title to
        // one colour, so the title vanished; there the tile is drawn quiet.
        let filled = prominent && renderingMode == .fullColor
        return VStack(spacing: 5) {
            Image(systemName: symbol)
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(filled ? WidgetPalette.canvas : tint)
                .widgetAccentable()
            Text(title)
                .font(WidgetType.display(15))
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                // `canvas`, not white. On a filled tile the accent is sky in
                // dark mode, and white on sky is 2.68:1; the app uses
                // `Palette.canvas` against a prominent fill for exactly this
                // reason, and it reads 7.72:1 here. A quiet tile's title is
                // page ink, because its fill is its own tint (§8.62).
                .foregroundStyle(filled ? WidgetPalette.canvas : WidgetPalette.textPrimary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .glassTile(tint: tint, prominent: filled)
        .accessibilityLabel(title)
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
    @Environment(\.widgetRenderingMode) private var renderingMode

    private var snapshot: WidgetSnapshot { entry.snapshot }
    private var tint: Color { snapshot.goalMet ? WidgetPalette.success : WidgetPalette.accent }
    private var isExtraLarge: Bool { family == .systemExtraLarge }

    var body: some View {
        // About 281pt with a two-line weakest indicator, against 292 on the
        // smallest phone's large widget. The stats in two rows and the gap on
        // both sides of the spacer made it 361, which cropped the launchers.
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 12) {
                header
                dials
                stats
                if !snapshot.weakestText.isEmpty { weakest }
            }
            Spacer(minLength: 12)
            launchers
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        // Give non-link regions and VoiceOver users a predictable destination.
        .widgetURL(WidgetLink.dailyPractice)
        .glassWidgetBackground()
    }

    // MARK: Header

    private var header: some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Image(systemName: "graduationcap.fill")
                .font(.system(size: 10, weight: .bold))
                .foregroundStyle(WidgetPalette.accent)
                .accessibilityHidden(true)
            Text(snapshot.clusterShortName)
                .widgetKicker(WidgetPalette.accent)
                .lineLimit(1)
            if !snapshot.eventCode.isEmpty {
                // No glyph on this one, so nothing keeps the tint but the chip
                // itself, which is the honest answer: the fill is what says
                // "emphasis", and the code is what has to be read.
                Text(snapshot.eventCode)
                    .font(WidgetType.sans(10, weight: .semibold))
                    .foregroundStyle(WidgetPalette.textPrimary)
                    .glassChip(tint: WidgetPalette.emphasis)
            }
            Spacer(minLength: 0)
            // Page ink with a tick, as on Quick launch: the sheen is brightest
            // in this corner and took the coloured text under 3.5:1.
            if snapshot.goalMet && !entry.isPlaceholder {
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 9, weight: .bold))
                    .foregroundStyle(WidgetPalette.success)
                    .accessibilityHidden(true)
            }
            Text(entry.isPlaceholder ? "Open Glass" : headline)
                .font(WidgetType.sans(11))
                .foregroundStyle(WidgetPalette.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
    }

    private var headline: String {
        snapshot.goalMet
            ? "Goal complete"
            : "\(snapshot.remaining) to go"
    }

    // MARK: Dials

    /// Both daily goals, matching Study. The Quick Think dial disappears for
    /// events with no roleplay component; the app publishes a goal of 0 to
    /// say so, rather than the widget trying to know the catalogue.
    private var dials: some View {
        HStack(spacing: 14) {
            Link(destination: WidgetLink.dailyPractice) {
                dial(progress: snapshot.fraction,
                     value: "\(snapshot.answeredToday)",
                     of: "of \(snapshot.goal)",
                     caption: "Questions",
                     tint: tint)
            }
            if snapshot.showsQuickThink {
                Link(destination: WidgetLink.quickThink) {
                    dial(progress: snapshot.quickThinkFraction,
                         value: "\(snapshot.quickThinkToday)",
                         of: "of \(snapshot.quickThinkGoal)",
                         caption: "Quick Think",
                         tint: snapshot.quickThinkGoalMet ? WidgetPalette.success : WidgetPalette.emphasis)
                }
            }
            Spacer(minLength: 0)
        }
    }

    private func dial(progress: Double,
                      value: String,
                      of: String,
                      caption: String,
                      tint: Color) -> some View {
        HStack(spacing: 10) {
            ZStack {
                WidgetRing(progress: progress, lineWidth: 8, tint: tint)
                    .frame(width: 62, height: 62)
                VStack(spacing: -2) {
                    Text(value)
                        .font(WidgetType.display(23))
                        .heroNumeral(tint)
                    Text(of)
                        .font(WidgetType.sans(11))
                        .foregroundStyle(WidgetPalette.textSecondary)
                }
            }
            Text(caption)
                .font(WidgetType.sans(11, weight: .semibold))
                .foregroundStyle(WidgetPalette.textSecondary)
                .lineLimit(2)
                .minimumScaleFactor(0.8)
                .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(caption)
        .accessibilityValue("\(value) \(of)")
    }

    // MARK: Stats

    /// Four on a large, six on an iPad's extra large; the extra width is real
    /// estate for more numbers, not for stretching the same four. The large
    /// takes one row: a second one is 68pt the large widget does not have.
    private var stats: some View {
        let cells = statCells
        return VStack(spacing: 8) {
            HStack(spacing: 8) {
                ForEach(cells.prefix(isExtraLarge ? 3 : 4), id: \.label) { $0.view }
            }
            // An `if`, not an empty row: an empty stack still collects the
            // spacing on both sides of it.
            if isExtraLarge {
                HStack(spacing: 8) {
                    ForEach(cells.dropFirst(3), id: \.label) { $0.view }
                }
            }
        }
    }

    private struct StatCell {
        let label: String
        let view: WidgetStat
    }

    private var statCells: [StatCell] {
        // Four across a large leaves about 48pt inside each cell, so the
        // printed labels are the short ones and VoiceOver keeps the long.
        var cells: [StatCell] = [
            StatCell(label: "Streak",
                     view: WidgetStat(value: "\(snapshot.streak)",
                                      label: isExtraLarge ? "Day streak" : "Streak",
                                      systemImage: "flame.fill",
                                      tint: WidgetPalette.flame,
                                      spokenLabel: "Day streak")),
            StatCell(label: "Accuracy",
                     view: WidgetStat(value: "\(snapshot.accuracyPercent)%",
                                      label: "Accuracy",
                                      systemImage: "target",
                                      tint: WidgetPalette.success)),
            StatCell(label: "Due",
                     view: WidgetStat(value: "\(snapshot.dueForReview)",
                                      label: isExtraLarge ? "Due to review" : "Due",
                                      systemImage: "arrow.triangle.2.circlepath",
                                      tint: WidgetPalette.accent,
                                      spokenLabel: "Due to review")),
            StatCell(label: "Mistakes",
                     view: WidgetStat(value: "\(snapshot.openMistakes)",
                                      label: isExtraLarge ? "Open mistakes" : "Mistakes",
                                      systemImage: "exclamationmark.triangle.fill",
                                      tint: WidgetPalette.emphasis,
                                      spokenLabel: "Open mistakes"))
        ]
        if isExtraLarge {
            cells.append(StatCell(label: "Answered",
                                  view: WidgetStat(value: "\(snapshot.totalAnswered)",
                                                   label: "Answered",
                                                   systemImage: "checkmark.circle.fill",
                                                   tint: WidgetPalette.success)))
            cells.append(StatCell(label: "Badges",
                                  view: WidgetStat(value: "\(snapshot.achievements)",
                                                   label: "Badges",
                                                   systemImage: "rosette",
                                                   tint: WidgetPalette.emphasis)))
        }
        return cells
    }

    // MARK: Weakest indicator

    private var weakest: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 5) {
                Image(systemName: "chart.line.downtrend.xyaxis")
                    .font(.system(size: 9, weight: .bold))
                    .accessibilityHidden(true)
                Text("Weakest indicator")
                    .widgetKicker(WidgetPalette.accent)
            }
            .foregroundStyle(WidgetPalette.accent)

            Text(snapshot.weakestCode.isEmpty
                 ? snapshot.weakestText
                 : "\(snapshot.weakestCode) · \(snapshot.weakestText)")
                .font(WidgetType.sans(11))
                .foregroundStyle(WidgetPalette.textPrimary)
                .lineLimit(2)
                .minimumScaleFactor(0.8)
                // Not `fixedSize`: this is the one block that may give way if
                // the widget is short, rather than pushing the launchers off.
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    // MARK: Launchers

    private var launchers: some View {
        HStack(spacing: 8) {
            Link(destination: WidgetLink.dailyPractice) {
                launchTile(title: "Practice", symbol: "play.fill",
                           tint: WidgetPalette.accent, prominent: true)
            }
            Link(destination: snapshot.dueForReview > 0 ? WidgetLink.reviewDue : WidgetLink.examCram) {
                launchTile(title: snapshot.dueForReview > 0 ? "Review" : "Cram",
                           symbol: snapshot.dueForReview > 0 ? "arrow.triangle.2.circlepath" : "bolt.fill",
                           tint: WidgetPalette.emphasis, prominent: false)
            }
            Link(destination: WidgetLink.mistakes) {
                launchTile(title: "Mistakes", symbol: "exclamationmark.triangle.fill",
                           tint: WidgetPalette.accent, prominent: false)
            }
        }
        .frame(height: 46)
    }

    private func launchTile(title: String, symbol: String, tint: Color, prominent: Bool) -> some View {
        // Same rules as Quick launch's tiles: filled only in full colour, and
        // a quiet tile's title in page ink.
        let filled = prominent && renderingMode == .fullColor
        return HStack(spacing: 5) {
            Image(systemName: symbol)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(filled ? WidgetPalette.canvas : tint)
                .widgetAccentable()
            Text(title)
                .font(WidgetType.display(15))
                .lineLimit(1)
                .minimumScaleFactor(0.75)
                // `canvas`, not white, on a filled tile: white on dark mode's
                // sky accent is 2.68:1 and canvas reads 7.72:1.
                .foregroundStyle(filled ? WidgetPalette.canvas : WidgetPalette.textPrimary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .glassTile(tint: tint, prominent: filled)
        .accessibilityLabel(title)
    }
}
