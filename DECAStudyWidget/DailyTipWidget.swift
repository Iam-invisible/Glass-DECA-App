//
//  DailyTipWidget.swift
//  DECAStudyWidget
//
//  Shows one fact a day for the student's cluster on the Home Screen or Lock
//  Screen. Its timeline includes a week of daily entries, so facts change at
//  midnight even when Glass has not been opened.
//

import SwiftUI
import WidgetKit

// MARK: - Timeline

struct TipEntry: TimelineEntry {
    let date: Date
    let tip: String
    let clusterShortName: String
    let clusterKey: String

    /// The track's glyph, mirroring `StudyTrack.symbol`. Duplicated for the
    /// same reason everything else here is: the extension cannot import the app.
    var symbol: String {
        switch clusterKey {
        case "finance":                   return "chart.line.uptrend.xyaxis"
        case "hospitality":               return "fork.knife"
        case "businessManagement":        return "building.2.fill"
        case "entrepreneurship":          return "lightbulb.fill"
        case "personalFinancialLiteracy": return "creditcard.fill"
        case "businessAdministrationCore": return "cube.fill"
        case "ontarioPrepared":           return "doc.text.fill"
        case "undecided", "businessCore": return "square.grid.2x2.fill"
        default:                          return "megaphone.fill"
        }
    }

    /// "Marketing fact of the day". An undecided student's short name is
    /// "All clusters", which does not read as a kind of fact.
    var factTitle: String {
        clusterKey == "undecided" ? "Fact of the day" : "\(clusterShortName) fact of the day"
    }
}

struct TipProvider: TimelineProvider {
    private static let placeholderTip =
        "Price skimming launches high to capture early adopters, then falls. Penetration pricing does the opposite."

    func placeholder(in context: Context) -> TipEntry {
        TipEntry(date: Date(), tip: Self.placeholderTip,
                 clusterShortName: "Marketing", clusterKey: "marketing")
    }

    func getSnapshot(in context: Context, completion: @escaping (TipEntry) -> Void) {
        completion(entry(for: Date()))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<TipEntry>) -> Void) {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())

        // A week of entries keeps the fact changing if WidgetKit does not ask
        // for another timeline during a school break.
        var entries: [TipEntry] = [entry(for: Date())]
        for day in 1...7 {
            guard let start = calendar.date(byAdding: .day, value: day, to: today) else { continue }
            entries.append(entry(for: start))
        }

        let refresh = calendar.date(byAdding: .day, value: 1, to: today) ?? Date().addingTimeInterval(86_400)
        completion(Timeline(entries: entries, policy: .after(refresh)))
    }

    private func entry(for date: Date) -> TipEntry {
        guard let snapshot = WidgetStore.read() else {
            return TipEntry(date: date, tip: Self.placeholderTip,
                            clusterShortName: "Marketing", clusterKey: "marketing")
        }
        return TipEntry(date: date,
                        tip: WidgetTips.tip(clusterKey: snapshot.clusterKey,
                                            salt: snapshot.tipSalt,
                                            on: date),
                        clusterShortName: snapshot.clusterShortName,
                        clusterKey: snapshot.clusterKey)
    }
}

// MARK: - Home screen

struct DailyTipWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "DECADailyTip", provider: TipProvider()) { entry in
            DailyTipView(entry: entry)
        }
        .configurationDisplayName("Daily fact")
        .description("One fact a day from your cluster.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

/// Daily fact with layouts sized separately for small and medium widgets.
struct DailyTipView: View {
    let entry: TipEntry
    @Environment(\.widgetFamily) private var family

    private var isMedium: Bool { family == .systemMedium }

    var body: some View {
        Group {
            if isMedium { medium } else { small }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .widgetURL(WidgetLink.dailyPractice)
        .tipWidgetBackground(symbol: entry.symbol, prominent: isMedium)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(entry.factTitle)
        .accessibilityValue(entry.tip)
    }

    // MARK: Medium

    private var medium: some View {
        VStack(alignment: .leading, spacing: 8) {
            // Keep the cluster and label on one compact header line.
            HStack(spacing: 6) {
                Image(systemName: entry.symbol)
                    .font(.system(size: 11, weight: .bold))
                Text(entry.clusterShortName.uppercased())
                    .font(WidgetType.sans(10, weight: .semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                Spacer(minLength: 4)
                // Page ink: this corner is where the sheen is brightest, and
                // `textSecondary` there fell under 4:1 in dark mode.
                Text("Fact of the day")
                    .font(WidgetType.sans(11, weight: .semibold))
                    .foregroundStyle(WidgetPalette.textPrimary)
                    .lineLimit(1)
            }
            .foregroundStyle(WidgetPalette.accent)

            // Left-align prose while centering its block vertically.
            Text(entry.tip)
                .font(WidgetType.sans(16))
                .foregroundStyle(WidgetPalette.textPrimary)
                .multilineTextAlignment(.leading)
                .lineSpacing(2)
                .minimumScaleFactor(0.62)
                .lineLimit(4)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        }
    }

    // MARK: Small

    private var small: some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack(spacing: 5) {
                Image(systemName: entry.symbol)
                    .font(.system(size: 10, weight: .bold))
                Text(entry.clusterShortName.uppercased())
                    .font(WidgetType.sans(10, weight: .semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .foregroundStyle(WidgetPalette.accent)

            // Twelve points fits six lines; scale down before truncating a fact.
            Text(entry.tip)
                .font(WidgetType.sans(12))
                .foregroundStyle(WidgetPalette.textPrimary)
                .lineSpacing(1)
                .minimumScaleFactor(0.72)
                .lineLimit(7)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
    }
}

private extension View {
    /// Glass background with a low-contrast cluster symbol clipped by the widget.
    @ViewBuilder
    func tipWidgetBackground(symbol: String, prominent: Bool) -> some View {
        let backdrop = ZStack {
            WidgetGlass.containerFill
            if prominent {
                Image(systemName: symbol)
                    .font(.system(size: 150, weight: .semibold))
                    .foregroundStyle(WidgetPalette.accent.opacity(0.09))
                    .rotationEffect(.degrees(-14))
                    .offset(x: 46, y: 30)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
            }
        }

        if #available(iOS 17.0, *) {
            self.containerBackground(for: .widget) { backdrop }
        } else {
            self.padding(12).background(backdrop)
        }
    }
}

// MARK: - Lock screen

struct DailyTipLockWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "DECADailyTipLock", provider: TipProvider()) { entry in
            DailyTipLockView(entry: entry)
        }
        .configurationDisplayName("Daily fact")
        .description("One fact a day from your cluster, on the lock screen.")
        .supportedFamilies([.accessoryRectangular, .accessoryInline])
    }
}

struct DailyTipLockView: View {
    let entry: TipEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        Group {
            switch family {
            case .accessoryInline:
                // One line of about 30 characters, set by the system. No fact
                // fits (the shortest is 54), and a fact cut off mid-word says
                // nothing, so this names the fact and VoiceOver reads it whole.
                ViewThatFits {
                    Label(entry.factTitle, systemImage: entry.symbol)
                    Label("Fact of the day", systemImage: entry.symbol)
                }

            default:
                // The whole fact, never cut off. At 11pt every fact fits five
                // lines of the smallest rectangle (153 by 68, iPhone 8); the
                // cluster name goes on top only when the fact leaves it room,
                // which is most days. 12pt in three lines had fitted 20 of 605.
                ViewThatFits(in: .vertical) {
                    VStack(alignment: .leading, spacing: 1) {
                        Text(entry.clusterShortName.uppercased())
                            .font(.system(size: 11, weight: .semibold))
                            .widgetAccentable()
                        Text(entry.tip)
                            .font(.system(size: 11))
                    }
                    Text(entry.tip)
                        .font(.system(size: 11))
                        .lineLimit(5)
                        .minimumScaleFactor(0.9)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            }
        }
        // Accessory families need an empty container background for vibrancy
        // while still satisfying the iOS 17 container API.
        .accessoryWidgetContainer()
        .widgetURL(WidgetLink.dailyPractice)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(entry.factTitle)
        .accessibilityValue(entry.tip)
    }
}
