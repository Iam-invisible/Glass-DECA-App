//
//  WidgetShared.swift
//  DECAStudyWidget
//
//  A self-contained copy of the snapshot the app publishes, plus the widget's
//  copy of the app's colours and type. The widget reads local data only; no account, no network.
//  If the App Group container isn't available, a placed widget shows empty
//  figures and asks for Glass to be opened; only the gallery shows sample content.
//

import Foundation
import SwiftUI
import WidgetKit

/// Mirror of the app's `WidgetSnapshot`. Keep both definitions in sync because
/// the widget extension cannot import the app target.
struct WidgetSnapshot: Codable, Equatable {

    // v1; the daily ring and the streak.
    var clusterShortName: String = "Marketing"
    var answeredToday: Int = 0
    var goal: Int = 10
    var streak: Int = 0
    var freezes: Int = 0
    var dueForReview: Int = 0
    var updatedAt: Date = Date(timeIntervalSince1970: 0)

    // v2; what the large widget reads.
    var eventCode: String = ""
    var quickThinkToday: Int = 0
    /// Zero means the student's event has no roleplay component, so the Quick
    /// Think dial is hidden rather than shown permanently complete at 0/0.
    var quickThinkGoal: Int = 0
    var openMistakes: Int = 0
    var accuracy: Double = 0
    var totalAnswered: Int = 0
    var bookmarked: Int = 0
    var achievements: Int = 0
    var lastMockScore: Int? = nil
    var weakestCode: String = ""
    var weakestText: String = ""

    // v3; what the daily tip widgets read.
    /// `DECACluster.rawValue`, so the widget picks a tip list without
    /// parsing a display name back into a cluster.
    var clusterKey: String = "marketing"
    /// Per-install, generated once and never changed. It is what stops a
    /// whole class seeing the same tip on the same morning; it identifies
    /// nothing and never leaves the device.
    var tipSalt: UInt64 = 0

    // v4; what lets the widget roll the day over on its own.
    /// `StreakState.lastCompletedDayKey` (yyyy-MM-dd), or empty when there is
    /// none or the payload is older than this key.
    var lastCompletedDayKey: String = ""

    var remaining: Int { max(0, goal - answeredToday) }
    var fraction: Double { goal <= 0 ? 1 : min(1, Double(answeredToday) / Double(goal)) }
    var goalMet: Bool { answeredToday >= goal }

    var showsQuickThink: Bool { quickThinkGoal > 0 }
    var quickThinkFraction: Double {
        quickThinkGoal <= 0 ? 1 : min(1, Double(quickThinkToday) / Double(quickThinkGoal))
    }
    var quickThinkGoalMet: Bool { quickThinkGoal > 0 && quickThinkToday >= quickThinkGoal }

    var accuracyPercent: Int { Int((accuracy * 100).rounded()) }

    static let sample = WidgetSnapshot(clusterShortName: "Marketing",
                                       answeredToday: 6,
                                       goal: 10,
                                       streak: 4,
                                       freezes: 0,
                                       dueForReview: 3,
                                       updatedAt: Date(timeIntervalSince1970: 0),
                                       eventCode: "PMK",
                                       quickThinkToday: 1,
                                       quickThinkGoal: 2,
                                       openMistakes: 5,
                                       accuracy: 0.78,
                                       totalAnswered: 214,
                                       bookmarked: 9,
                                       achievements: 7,
                                       lastMockScore: 82,
                                       weakestCode: "MK:006",
                                       weakestText: "Explain the concept of market segmentation")

    /// A Home Screen widget placed before Glass has ever written anything.
    /// Zeros, and no cluster, rather than `.sample`: the sample's streak and
    /// counts would read as the student's own.
    static let empty = WidgetSnapshot(clusterShortName: "Glass")

    enum CodingKeys: String, CodingKey {
        case clusterShortName, answeredToday, goal, streak, freezes, dueForReview, updatedAt
        case eventCode, quickThinkToday, quickThinkGoal, openMistakes, accuracy
        case totalAnswered, bookmarked, achievements, lastMockScore, weakestCode, weakestText
        case clusterKey, tipSalt
        case lastCompletedDayKey
    }

    /// Hand-written so a snapshot left behind by the previous build; which
    /// has none of the v2 keys; decodes to defaults instead of throwing.
    /// Throwing here would blank every widget until the app next foregrounded.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        clusterShortName = try c.decodeIfPresent(String.self, forKey: .clusterShortName) ?? "Marketing"
        answeredToday    = try c.decodeIfPresent(Int.self,    forKey: .answeredToday) ?? 0
        goal             = try c.decodeIfPresent(Int.self,    forKey: .goal) ?? 10
        streak           = try c.decodeIfPresent(Int.self,    forKey: .streak) ?? 0
        freezes          = try c.decodeIfPresent(Int.self,    forKey: .freezes) ?? 0
        dueForReview     = try c.decodeIfPresent(Int.self,    forKey: .dueForReview) ?? 0
        updatedAt        = try c.decodeIfPresent(Date.self,   forKey: .updatedAt) ?? Date(timeIntervalSince1970: 0)
        eventCode        = try c.decodeIfPresent(String.self, forKey: .eventCode) ?? ""
        quickThinkToday  = try c.decodeIfPresent(Int.self,    forKey: .quickThinkToday) ?? 0
        quickThinkGoal   = try c.decodeIfPresent(Int.self,    forKey: .quickThinkGoal) ?? 0
        openMistakes     = try c.decodeIfPresent(Int.self,    forKey: .openMistakes) ?? 0
        accuracy         = try c.decodeIfPresent(Double.self, forKey: .accuracy) ?? 0
        totalAnswered    = try c.decodeIfPresent(Int.self,    forKey: .totalAnswered) ?? 0
        bookmarked       = try c.decodeIfPresent(Int.self,    forKey: .bookmarked) ?? 0
        achievements     = try c.decodeIfPresent(Int.self,    forKey: .achievements) ?? 0
        lastMockScore    = try c.decodeIfPresent(Int.self,    forKey: .lastMockScore)
        weakestCode      = try c.decodeIfPresent(String.self, forKey: .weakestCode) ?? ""
        weakestText      = try c.decodeIfPresent(String.self, forKey: .weakestText) ?? ""
        clusterKey       = try c.decodeIfPresent(String.self, forKey: .clusterKey) ?? "marketing"
        tipSalt          = try c.decodeIfPresent(UInt64.self, forKey: .tipSalt) ?? 0
        lastCompletedDayKey = try c.decodeIfPresent(String.self, forKey: .lastCompletedDayKey) ?? ""
    }

    /// Declaring `init(from:)` suppresses the memberwise initialiser.
    init(clusterShortName: String = "Marketing",
         answeredToday: Int = 0,
         goal: Int = 10,
         streak: Int = 0,
         freezes: Int = 0,
         dueForReview: Int = 0,
         updatedAt: Date = Date(timeIntervalSince1970: 0),
         eventCode: String = "",
         quickThinkToday: Int = 0,
         quickThinkGoal: Int = 0,
         openMistakes: Int = 0,
         accuracy: Double = 0,
         totalAnswered: Int = 0,
         bookmarked: Int = 0,
         achievements: Int = 0,
         lastMockScore: Int? = nil,
         weakestCode: String = "",
         weakestText: String = "",
         clusterKey: String = "marketing",
         tipSalt: UInt64 = 0,
         lastCompletedDayKey: String = "") {
        self.clusterShortName = clusterShortName
        self.answeredToday = answeredToday
        self.goal = goal
        self.streak = streak
        self.freezes = freezes
        self.dueForReview = dueForReview
        self.updatedAt = updatedAt
        self.eventCode = eventCode
        self.quickThinkToday = quickThinkToday
        self.quickThinkGoal = quickThinkGoal
        self.openMistakes = openMistakes
        self.accuracy = accuracy
        self.totalAnswered = totalAnswered
        self.bookmarked = bookmarked
        self.achievements = achievements
        self.lastMockScore = lastMockScore
        self.weakestCode = weakestCode
        self.weakestText = weakestText
        self.clusterKey = clusterKey
        self.tipSalt = tipSalt
        self.lastCompletedDayKey = lastCompletedDayKey
    }

    // MARK: Rollover

    /// What the app would show at `date` if it has not been opened since it
    /// wrote this. The snapshot only changes while the app runs, so without
    /// this a goal met at 9 PM still read "Goal complete" all the next day.
    /// Today's counts belong to the day they were written; a streak whose
    /// last completed day has passed spends its freezes on the missed days
    /// if they cover all of them and resets if not, the same way `StreakService.reconcile` does.
    func asOf(_ date: Date, calendar: Calendar = .current) -> WidgetSnapshot {
        // `.sample`, `.empty` and payloads with no timestamp have no day.
        guard updatedAt > Date(timeIntervalSince1970: 0) else { return self }
        let written = calendar.startOfDay(for: updatedAt)
        let today = calendar.startOfDay(for: date)

        var rolled = self
        if today > written {
            rolled.answeredToday = 0
            rolled.quickThinkToday = 0
        }

        // The streak check runs even on the day written: a Quick Think or
        // roleplay saved just after midnight publishes without reconciling
        // first, so a lapsed streak can arrive stamped with today's date. On
        // a reconciled snapshot the gap is 0 or 1 and this changes nothing.

        // Older payloads carry no completed day. The app reconciles before it
        // writes, so a live streak then last completed on the day written if
        // the goal was met, and on the day before if not.
        let lastCompleted = Self.day(fromKey: lastCompletedDayKey, calendar: calendar)
            ?? calendar.date(byAdding: .day, value: goalMet ? 0 : -1, to: written)
        if streak > 0, let lastCompleted,
           let gap = calendar.dateComponents([.day],
                                             from: calendar.startOfDay(for: lastCompleted),
                                             to: today).day {
            let missed = gap - 1
            if missed > 0 {
                // Spent only when they cover every missed day, as in the app.
                if missed <= freezes {
                    rolled.freezes = freezes - missed
                } else {
                    rolled.streak = 0
                }
            }
        }
        return rolled
    }

    /// Reads the app's `DayKey` format. Gregorian whatever the phone's own
    /// calendar is, because that is what the app writes.
    private static func day(fromKey key: String, calendar: Calendar) -> Date? {
        let parts = key.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return nil }
        var gregorian = Calendar(identifier: .gregorian)
        gregorian.timeZone = calendar.timeZone
        return gregorian.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2]))
    }
}

enum WidgetStore {
    static let appGroupID = "group.com.shailpatel.LCVI-DECA-Study-NewApp"
    static let snapshotKey = "widget.snapshot.v1"

    /// Returns nil whenever the group is unreachable; the provider then shows
    /// `.empty` (or `.sample` in the gallery). The container check comes first for the same
    /// reason as in the app: an unentitled `UserDefaults(suiteName:)` is
    /// non-nil but broken, and touching it logs an initialisation failure on
    /// every timeline refresh.
    static func read() -> WidgetSnapshot? {
        guard FileManager.default
                .containerURL(forSecurityApplicationGroupIdentifier: appGroupID) != nil,
              let defaults = UserDefaults(suiteName: appGroupID),
              let data = defaults.data(forKey: snapshotKey) else { return nil }
        return try? JSONDecoder().decode(WidgetSnapshot.self, from: data)
    }
}

// MARK: - Palette

enum WidgetPalette {
    static func dynamic(light: UInt32, dark: UInt32) -> Color {
        Color(uiColor: UIColor { traits in
            let hex = traits.userInterfaceStyle == .dark ? dark : light
            return UIColor(red: CGFloat((hex >> 16) & 0xFF) / 255,
                           green: CGFloat((hex >> 8) & 0xFF) / 255,
                           blue: CGFloat(hex & 0xFF) / 255,
                           alpha: 1)
        })
    }

    // The app's default colours. Keep them in step with the app target; the
    // widget does not follow the student's theme.
    static let card    = dynamic(light: 0xFFFFFF, dark: 0x121A2F)
    static let well    = dynamic(light: 0xE4E9F5, dark: 0x263250)
    static let lit     = dynamic(light: 0x1B57E6, dark: 0x5C8AF5)
    /// Behind white words, in both schemes.
    static let solid   = dynamic(light: 0x1B57E6, dark: 0x1B57E6)
    static let success = dynamic(light: 0x0B7A53, dark: 0x4FC78D)
    static let flame   = dynamic(light: 0xEA580C, dark: 0xFF9436)

    static let textPrimary   = dynamic(light: 0x06070B, dark: 0xF2F5FF)
    static let textSecondary = dynamic(light: 0x5A6278, dark: 0xA3AEC8)
    static let textTertiary  = dynamic(light: 0x6B7286, dark: 0x96A2BF)

    /// The blue is the same in both schemes, and so is what is drawn on it.
    static let quiet = fixed(0xA9C4FF)
    static let heroInk = fixed(0x06070B)

    private static func fixed(_ hex: UInt32) -> Color { dynamic(light: hex, dark: hex) }

    static var blue: some View {
        LinearGradient(stops: [.init(color: fixed(0x020A2E), location: 0),
                               .init(color: fixed(0x061B63), location: 0.22),
                               .init(color: fixed(0x0E3DBE), location: 0.62),
                               .init(color: fixed(0x2A66EE), location: 1)],
                       startPoint: .top, endPoint: .bottom)
    }
}

// MARK: - Type

/// Manrope, bundled with the extension. SwiftUI falls back to the system face
/// if a font fails to register.
enum WidgetType {
    static func sans(_ size: CGFloat, weight: Font.Weight = .regular) -> Font {
        let name: String
        switch weight {
        case .semibold, .bold, .heavy, .black: name = "Manrope-SemiBold"
        case .medium:                          name = "Manrope-Medium"
        default:                               name = "Manrope-Regular"
        }
        return .custom(name, fixedSize: size)
    }
}

/// A figure with its unit in a quieter tone, as `TwoTone` in the app.
struct WidgetFigure: View {
    let value: String
    var unit = ""
    let size: CGFloat
    var ink: Color = WidgetPalette.textPrimary
    var quiet: Color = WidgetPalette.textTertiary

    var body: some View {
        (Text(value).foregroundColor(ink) + Text(unit).foregroundColor(quiet))
            .font(WidgetType.sans(size, weight: .medium))
            .tracking(-size * 0.045)
            .lineLimit(1)
            .minimumScaleFactor(0.5)
    }
}

/// A row of blocks, one for each question in the goal. Past twenty they would
/// be too fine to tell apart, so the row becomes one bar.
struct WidgetBlocks: View {
    let done: Int
    let total: Int
    var height: CGFloat = 12
    var lit: Color = .white
    var unlit: Color = .white.opacity(0.26)

    var body: some View {
        if total > 20 {
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(unlit)
                    Capsule().fill(lit)
                        .frame(width: geo.size.width * min(1, CGFloat(done) / CGFloat(max(1, total))))
                        .widgetAccentable()
                }
            }
            .frame(height: height)
        } else {
            HStack(spacing: total > 10 ? 2 : 3) {
                ForEach(0..<max(1, total), id: \.self) { i in
                    RoundedRectangle(cornerRadius: min(4, height / 2), style: .continuous)
                        .fill(i < done ? lit : unlit)
                        .frame(height: height)
                        .widgetAccentable(i < done)
                }
            }
        }
    }
}

// MARK: - Surfaces

extension View {
    /// The widget's ground. `containerBackground` is iOS 17 and later; older
    /// widgets paint and pad their own.
    @ViewBuilder
    func widgetGround<Ground: View>(@ViewBuilder _ ground: () -> Ground) -> some View {
        if #available(iOS 17.0, *) {
            let fill = ground()
            self.containerBackground(for: .widget) { fill }
        } else {
            self.padding(16).background(ground())
        }
    }

    func blueWidget() -> some View { widgetGround { WidgetPalette.blue } }
    func cardWidget() -> some View { widgetGround { WidgetPalette.card } }

    /// Adopts the widget container API without painting over lock-screen vibrancy.
    @ViewBuilder
    func accessoryWidgetContainer() -> some View {
        if #available(iOS 17.0, *) {
            self.containerBackground(.clear, for: .widget)
        } else {
            self
        }
    }
}

/// A place to tap inside a widget. A filled one only exists in full colour:
/// tinted and clear Home Screens flatten the fill and the title to one colour,
/// so there it is drawn quiet.
struct WidgetTap: View {
    let title: String
    let symbol: String
    var filled = false
    /// True on the blue, false on a white widget.
    var onBlue = true
    @Environment(\.widgetRenderingMode) private var mode

    var body: some View {
        let solid = filled && mode == .fullColor
        HStack(spacing: 6) {
            Image(systemName: symbol)
                .font(.system(size: 13, weight: .semibold))
                .widgetAccentable()
            Text(title)
                .font(WidgetType.sans(14, weight: .semibold))
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
        .foregroundStyle(solid ? (onBlue ? WidgetPalette.heroInk : .white)
                               : (onBlue ? .white : WidgetPalette.textPrimary))
        .padding(.horizontal, 8)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Capsule(style: .continuous)
            .fill(solid ? (onBlue ? Color.white : WidgetPalette.solid)
                        : (onBlue ? Color.white.opacity(0.18) : WidgetPalette.well)))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title)
        .accessibilityAddTraits(.isButton)
    }
}

// MARK: - Deep links

/// Keep in step with the `onOpenURL` switch in LCVI_DECA_Study_AppApp.swift,
/// which is the only thing that reads these.
enum WidgetLink {
    static let dailyPractice = URL(string: "decastudy://practice")!
    static let examCram = URL(string: "decastudy://cram")!
    static let reviewDue = URL(string: "decastudy://review")!
    static let mistakes = URL(string: "decastudy://mistakes")!
    static let quickThink = URL(string: "decastudy://quickthink")!
}

// MARK: - The flame

/// The app's flame. A copy of `FlameOutline` in FlameMark.swift; change both.
struct WidgetFlameOutline: Shape {
    func path(in r: CGRect) -> Path {
        func at(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            CGPoint(x: r.minX + x * r.width, y: r.minY + y * r.height)
        }
        var p = Path()
        p.move(to: at(0.5, 0))
        p.addCurve(to: at(0.80, 0.47), control1: at(0.49, 0.17), control2: at(0.77, 0.27))
        p.addCurve(to: at(0.87, 0.345), control1: at(0.84, 0.44), control2: at(0.865, 0.40))
        p.addCurve(to: at(1, 0.665), control1: at(0.96, 0.44), control2: at(1, 0.55))
        p.addCurve(to: at(0.5, 1), control1: at(1, 0.86), control2: at(0.78, 1))
        p.addCurve(to: at(0, 0.655), control1: at(0.22, 1), control2: at(0, 0.86))
        p.addCurve(to: at(0.155, 0.275), control1: at(0, 0.51), control2: at(0.06, 0.39))
        p.addCurve(to: at(0.235, 0.435), control1: at(0.16, 0.35), control2: at(0.18, 0.40))
        p.addCurve(to: at(0.5, 0), control1: at(0.25, 0.26), control2: at(0.47, 0.19))
        p.closeSubpath()
        // The gap at its heart, left open by the even-odd fill.
        p.move(to: at(0.5, 0.56))
        p.addCurve(to: at(0.69, 0.815), control1: at(0.51, 0.67), control2: at(0.69, 0.71))
        p.addCurve(to: at(0.5, 0.93), control1: at(0.69, 0.905), control2: at(0.61, 0.93))
        p.addCurve(to: at(0.31, 0.815), control1: at(0.39, 0.93), control2: at(0.31, 0.905))
        p.addCurve(to: at(0.5, 0.56), control1: at(0.31, 0.71), control2: at(0.49, 0.67))
        p.closeSubpath()
        return p
    }
}

struct WidgetFlame: View {
    /// The point size an SF Symbol beside it would take.
    var size: CGFloat = 12

    var body: some View {
        WidgetFlameOutline()
            .fill(style: FillStyle(eoFill: true))
            .frame(width: size * 0.92, height: size * 1.21)
    }
}
