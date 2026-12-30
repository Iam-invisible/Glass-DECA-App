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

/// The day's fact on the blue. The small one shrinks its words before it cuts
/// anything off.
struct DailyTipView: View {
    let entry: TipEntry
    @Environment(\.widgetFamily) private var family

    private var isMedium: Bool { family == .systemMedium }

    var body: some View {
        VStack(alignment: .leading, spacing: isMedium ? 8 : 6) {
            HStack(spacing: 6) {
                Text(entry.clusterShortName)
                    .font(WidgetType.sans(isMedium ? 15 : 13, weight: .medium))
                    .minimumScaleFactor(0.75)
                Spacer(minLength: 0)
                if isMedium {
                    Text("Fact of the day")
                        .font(WidgetType.sans(13))
                        .foregroundStyle(WidgetPalette.quiet)
                } else {
                    Image(systemName: entry.symbol)
                        .font(.system(size: 12, weight: .semibold))
                        .widgetAccentable()
                }
            }
            .lineLimit(1)

            Text(entry.tip)
                .font(WidgetType.sans(isMedium ? 17 : 13, weight: .medium))
                .multilineTextAlignment(.leading)
                .lineSpacing(isMedium ? 2 : 1)
                .minimumScaleFactor(isMedium ? 0.62 : 0.7)
                .lineLimit(isMedium ? 4 : 7)
                .frame(maxWidth: .infinity, maxHeight: .infinity,
                       alignment: isMedium ? .bottomLeading : .topLeading)
        }
        .foregroundStyle(.white)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .widgetURL(WidgetLink.dailyPractice)
        .blueWidget()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(entry.factTitle)
        .accessibilityValue(entry.tip)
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
