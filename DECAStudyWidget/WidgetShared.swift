//
//  WidgetShared.swift
//  DECAStudyWidget
//
//  A self-contained copy of the snapshot the app publishes, plus the widget's
//  glass styling. The widget reads local data only — no account, no network.
//  If the App Group container isn't available it falls back to sample content.
//

import Foundation
import SwiftUI

/// Mirror of the app's `WidgetSnapshot` (Services/WidgetDataService.swift).
/// The extension is its own binary and cannot import the app, so the two are
/// kept in step by hand. Add a field in one and add it to the other in the
/// same change, or it decodes away to its default here and no one notices.
struct WidgetSnapshot: Codable, Equatable {

    // v1 — the daily ring and the streak.
    var clusterShortName: String = "Marketing"
    var answeredToday: Int = 0
    var goal: Int = 10
    var streak: Int = 0
    var freezes: Int = 0
    var dueForReview: Int = 0
    var updatedAt: Date = Date(timeIntervalSince1970: 0)

    // v2 — what the large widget reads.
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

    // v3 — what the daily tip widgets read.
    /// `DECACluster.rawValue`, so the widget picks a tip list without
    /// parsing a display name back into a cluster.
    var clusterKey: String = "marketing"
    /// Per-install, generated once and never changed. It is what stops a
    /// whole class seeing the same tip on the same morning; it identifies
    /// nothing and never leaves the device.
    var tipSalt: UInt64 = 0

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

    enum CodingKeys: String, CodingKey {
        case clusterShortName, answeredToday, goal, streak, freezes, dueForReview, updatedAt
        case eventCode, quickThinkToday, quickThinkGoal, openMistakes, accuracy
        case totalAnswered, bookmarked, achievements, lastMockScore, weakestCode, weakestText
        case clusterKey, tipSalt
    }

    /// Hand-written so a snapshot left behind by the previous build — which
    /// has none of the v2 keys — decodes to defaults instead of throwing.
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
         tipSalt: UInt64 = 0) {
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
    }
}

enum WidgetStore {
    static let appGroupID = "group.com.shailpatel.LCVI-DECA-Study-NewApp"
    static let snapshotKey = "widget.snapshot.v1"

    /// Returns nil — and the widget falls back to sample content — whenever
    /// the group is unreachable. The container check comes first for the same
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

    /// Opaque base, used only on systems with no Liquid Glass of their own.
    ///
    /// Kept in step with `Palette` in the app, which the extension cannot
    /// import — so these move in the *same commit*, every time. The app is
    /// built from five supplied colours and so is this: sky `#61A1D7`, royal
    /// `#2A71B9`, deep `#0F487C`, black, slate `#4C4C4E`. See the note there.
    static let canvas  = dynamic(light: 0xDFECF7, dark: 0x000000)
    static let accent  = dynamic(light: 0x0F487C, dark: 0x61A1D7)
    /// Correct stays green. A widget that marks work has the same obligation
    /// the app does, and green is one of the three agreed carve-outs.
    static let success = dynamic(light: 0x1C7A4F, dark: 0x4FC78D)
    /// What the app calls `emphasis` — the role that used to be gold, and is
    /// now royal, the middle blue. It has to stay distinct from the accent
    /// rather than collapsing into it: measured at 1.86:1 in light and 1.82:1
    /// in dark against the accent above.
    static let emphasis = dynamic(light: 0x2A71B9, dark: 0x2A71B9)

    /// The streak flame, kept byte-for-byte in step with the app's
    /// `Palette.flame`. §5a's five-colour rule has a fourth carve-out and this
    /// is the widget's copy of it; the reasoning and the contrast figures live
    /// on the app's declaration.
    ///
    /// **Only the colour crosses, not the flicker.** WidgetKit renders a static
    /// snapshot, so the app's two-glyph flame has nothing to animate here and
    /// the widget draws the body alone. That is a real difference between the
    /// two and it is deliberate rather than drift (§8.60).
    static let flame = dynamic(light: 0xEA580C, dark: 0xFF9436)

    static let textPrimary   = dynamic(light: 0x000000, dark: 0xDFECF7)
    static let textSecondary = dynamic(light: 0x4C4C4E, dark: 0x86A7C3)
    static let textTertiary  = dynamic(light: 0x8497A7, dark: 0x53697D)

    /// **The ink, for anything that means "lit".**
    ///
    /// Every hairline in this extension was `Color.white` at a low opacity,
    /// which is §8.41's trap: correct on a dark surface and *nothing at all* on
    /// a light one, because there is no headroom above white. The app fixed
    /// this in `TiltCard`, the celebration badge and the achievement badge and
    /// the widget never got it — on a pale wallpaper in light mode these edges
    /// simply were not there.
    ///
    /// Following the ink gives a dark edge in light and the specular it always
    /// was in dark, from one colour.
    static let ink = dynamic(light: 0x000000, dark: 0xFFFFFF)
}

// MARK: - Type

/// The app's own face, bundled with the extension and registered in its
/// Info.plist. One family at two registers, matching the app.
/// `Font.custom` falls back to the system face if a font ever fails to
/// register, so the widget degrades rather than breaks.
enum WidgetType {
    /// Instrument Serif, the app's display face, at a true size.
    ///
    /// **Measured, because two generations of correction here were inherited
    /// rather than re-derived.** Instrument Serif's digits are **0.460 em** —
    /// against Michroma's 0.951, which is what the old comments and a
    /// `minimumScaleFactor(0.6)` at the call site were still guarding against.
    /// Three digits at 30pt measure 36.2pt inside the medium widget's 66pt of
    /// inner ring, and at 20pt measure 24.1 inside the small one's 34. Nothing
    /// needs to shrink, and the guard is gone.
    ///
    /// `monospacedDigit()` is kept although the face carries no `tnum`, for the
    /// same reason the app's `appDisplay(_:)` keeps it: it costs nothing and it
    /// is right the day a cut ships with one.
    static func display(_ size: CGFloat) -> Font {
        .custom("InstrumentSerif-Regular", fixedSize: size).monospacedDigit()
    }

    /// Three weights, matching the app's. Medium was registered in the
    /// extension's Info.plist and **the file was not in its Fonts folder** —
    /// §8.43 exactly, and it fails silently: `Font.custom` falls back to San
    /// Francisco and the widget merely looks slightly wrong. The file is there
    /// now and the weight is reachable.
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

extension View {
    /// The app's eyebrow voice: small tracked uppercase.
    func widgetKicker(_ color: Color) -> some View {
        font(WidgetType.sans(10, weight: .semibold))
            .textCase(.uppercase)
            .tracking(1.1)
            .foregroundStyle(color)
    }
}

// MARK: - Glass

/// Widget glass is a two-part illusion.
///
/// The real refraction is the system's: on iOS 26 the Home Screen paints a
/// Liquid Glass panel *behind* each widget. A widget can't sample the wallpaper
/// itself — it renders out of process — so the trick is simply to stop painting
/// over that panel and let it through.
///
/// Everything drawn inside is then styled to match: translucent fills, hairline
/// light-catching strokes and a specular sheen, all of which render predictably
/// in a widget snapshot.
enum WidgetGlass {

    /// Highlight and brand wash layered over whatever sits behind.
    ///
    /// The light pools are pushed harder than the in-app canvas: a widget is
    /// two inches wide on a busy wallpaper, so the same opacities that read as
    /// atmosphere on a full screen read as nothing at all here.
    static var sheen: some View {
        ZStack {
            // Top-right, per §5a — and it read `.topLeading` while the accent
            // pool three lines below was centred `.topTrailing`, so one
            // function lit the same two inches of glass from both sides.
            LinearGradient(colors: [Color.white.opacity(0.28), Color.white.opacity(0.04), .clear],
                           startPoint: .topTrailing,
                           endPoint: .bottom)
            // The app's ambient light field, in miniature: an accent pool and
            // an `emphasis` one, the same two colours that drift behind every
            // screen. (It said "a gold one" — §5a deleted the gold.)
            RadialGradient(colors: [WidgetPalette.accent.opacity(0.26), .clear],
                           center: .topTrailing,
                           startRadius: 2,
                           endRadius: 190)
            RadialGradient(colors: [WidgetPalette.emphasis.opacity(0.16), .clear],
                           center: .bottomLeading,
                           startRadius: 2,
                           endRadius: 150)
        }
    }

    @ViewBuilder
    static var containerFill: some View {
        if #available(iOS 26.0, *) {
            // The system's glass is already there — only add the sheen on top.
            sheen
        } else {
            // No system glass here, so the widget is the surface. Without an
            // opaque base the text would sit straight on the wallpaper.
            ZStack {
                WidgetPalette.canvas
                sheen
            }
        }
    }
}

extension View {
    /// Background that defers to the system's Liquid Glass where it exists.
    /// `containerBackground` is iOS 17+; older widgets paint their own.
    @ViewBuilder
    func glassWidgetBackground() -> some View {
        if #available(iOS 17.0, *) {
            self.containerBackground(for: .widget) { WidgetGlass.containerFill }
        } else {
            self.padding(12).background(WidgetGlass.containerFill)
        }
    }

    /// For lock-screen (accessory) families.
    ///
    /// They must not *paint* a background — the system renders them as a
    /// vibrancy mask over the wallpaper, so any fill of ours comes out as a
    /// grey slab. But they must still **adopt** the API: a widget view that
    /// never calls `containerBackground` is replaced wholesale on iOS 17 by
    /// the words "Please adopt containerBackground API", which is what the
    /// lock-screen tip widget was showing.
    ///
    /// Declared empty rather than omitted. Those are not the same thing.
    @ViewBuilder
    func accessoryWidgetContainer() -> some View {
        if #available(iOS 17.0, *) {
            self.containerBackground(.clear, for: .widget)
        } else {
            self
        }
    }

    /// A frosted capsule for inline stats.
    /// A tinted capsule. **Do not set the content's text in `tint` as well.**
    ///
    /// The fill is `tint` at 16%, so tinted text on it is a colour on a wash of
    /// itself and the contrast is whatever the alpha makes it — `emphasis`
    /// measures 3.67 light / 2.89 dark and `flame` 2.64 / 5.79, against the 4.5
    /// an 11pt caption wants. `accent` happens to clear it at 6.44 / 4.77,
    /// which is luck rather than design and is one palette change from not.
    ///
    /// The pattern that works: **the glyph keeps the colour and the text takes
    /// `textPrimary`** (15.26–15.55 light, 10.61–12.12 dark). That needs an
    /// `HStack` rather than a `Label`, because `foregroundStyle` on a `Label`
    /// colours its glyph and its text together. A chip with no glyph simply has
    /// its fill carry the tint.
    func glassChip(tint: Color) -> some View {
        self
            .padding(.horizontal, 7)
            .padding(.vertical, 3)
            .background {
                Capsule(style: .continuous)
                    .fill(tint.opacity(0.16))
                    .overlay(
                        Capsule(style: .continuous)
                            .strokeBorder(WidgetPalette.ink.opacity(0.22), lineWidth: 0.5)
                    )
            }
    }

    /// A hero numeral. The gradient is what makes a big number read as glass
    /// rather than as flat text — it is the same top-bright/bottom-dim
    /// modulation the display serif already has built into its strokes.
    func heroNumeral(_ tint: Color) -> some View {
        foregroundStyle(
            LinearGradient(colors: [WidgetPalette.textPrimary,
                                    WidgetPalette.textPrimary.opacity(0.72)],
                           startPoint: .top, endPoint: .bottom)
        )
        .shadow(color: tint.opacity(0.28), radius: 5, y: 1)
    }

    /// A frosted tile, used for the quick-launch targets.
    func glassTile(tint: Color, prominent: Bool) -> some View {
        self.background {
            // 16 is the app's `Metrics.controlRadius`. It was 14, which is not
            // a number the design system has.
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(tint.opacity(prominent ? 0.85 : 0.16))
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(
                            LinearGradient(colors: [Color.white.opacity(0.28), .clear],
                                           startPoint: .top, endPoint: .center)
                        )
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .strokeBorder(WidgetPalette.ink.opacity(prominent ? 0.30 : 0.18),
                                      lineWidth: 0.5)
                )
        }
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

// MARK: - Stat cell

/// One number and its label, on its own frosted panel. The large widget is a
/// grid of these; giving each a panel is what stops the extra information
/// reading as a wall of text.
struct WidgetStat: View {
    var value: String
    var label: String
    var systemImage: String
    /// The plate and the glyph — **not the figure**, which is `textPrimary`.
    ///
    /// The plate is `tint` at 13%, so a value drawn in `tint` would be a colour
    /// on a wash of itself, and the ratio would be fixed by the alpha rather
    /// than by anything anyone chose. Measured on the widget's own materials:
    /// `emphasis` reads **3.82 light / 2.99 dark**, `flame` **2.74 / 6.11**,
    /// `accent` 6.77 / 5.03. Two of the three are under the 4.5 an 11pt caption
    /// wants, and `emphasis` is under 3 even at the large-text threshold this
    /// 21pt figure qualifies for.
    ///
    /// **A lighter wash does not rescue it**, which is worth knowing before
    /// anyone tries: scanned from 0.16 down to 0.04, the worst tint only moves
    /// 2.64 → 3.04. The relationship is bounded, because the plate follows the
    /// colour it is meant to contrast with. `textPrimary` on the same plates is
    /// 15.15–16.14 in light and 11.19–12.56 in dark.
    ///
    /// The glyph keeps the tint: it is hidden from VoiceOver and the figure
    /// beside it carries the fact, so the colour is spent where it costs
    /// nothing to read (§8.62).
    var tint: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 4) {
                Image(systemName: systemImage)
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(tint)
                Text(value)
                    .font(WidgetType.display(21))
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .foregroundStyle(WidgetPalette.textPrimary)
            }

            Text(label)
                .font(WidgetType.sans(10))
                .foregroundStyle(WidgetPalette.textSecondary)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 9)
        .padding(.vertical, 8)
        .background {
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(tint.opacity(0.13))
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .strokeBorder(WidgetPalette.ink.opacity(0.18), lineWidth: 0.5)
                )
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
        .accessibilityValue(value)
    }
}

// MARK: - Ring

/// Progress ring with an etched track, so it reads as cut into the glass
/// rather than painted on top of it.
struct WidgetRing: View {
    var progress: Double
    var lineWidth: CGFloat = 8
    var tint: Color

    var body: some View {
        ZStack {
            Circle()
                .stroke(WidgetPalette.ink.opacity(0.12),
                        style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
            Circle()
                .stroke(WidgetPalette.ink.opacity(0.16),
                        style: StrokeStyle(lineWidth: 0.5))
                .padding(lineWidth / 2)
            Circle()
                .trim(from: 0, to: min(max(progress, 0), 1))
                .stroke(
                    AngularGradient(colors: [tint.opacity(0.65), tint, tint.opacity(0.9)],
                                    center: .center),
                    style: StrokeStyle(lineWidth: lineWidth, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))
                .shadow(color: tint.opacity(0.35), radius: 3)

            // The point of light at the arc's tip — the same motif as the
            // in-app ring. Radius is min/2: the stroke centreline, learned
            // the hard way on the app side.
            if progress > 0.02 {
                GeometryReader { geo in
                    let r = min(geo.size.width, geo.size.height) / 2
                    Circle()
                        .fill(.white)
                        .frame(width: lineWidth * 0.42, height: lineWidth * 0.42)
                        .position(x: geo.size.width / 2, y: geo.size.height / 2 - r)
                        .rotationEffect(.degrees(360 * min(max(progress, 0), 1)))
                        .shadow(color: tint.opacity(0.9), radius: 2.5)
                }
            }
        }
    }
}
