//
//  DesignSystem.swift
//  LCVI DECA Study App
//
//  Colors, typography, spacing and shared view modifiers.
//  Everything here is deliberately semantic so light/dark mode stays consistent.
//

import SwiftUI
import UIKit

// MARK: - Dynamic color helper

extension Color {
    /// Resolves light, dark, and optional Increase Contrast variants from the
    /// current trait collection. High-contrast values should preserve the
    /// distinction between semantic colour roles.
    init(lightHex: UInt32,
         darkHex: UInt32,
         lightIncreased: UInt32? = nil,
         darkIncreased: UInt32? = nil) {
        self.init(uiColor: UIColor { traits in
            let increased = traits.accessibilityContrast == .high
            if traits.userInterfaceStyle == .dark {
                return UIColor(hex: increased ? (darkIncreased ?? darkHex) : darkHex)
            } else {
                return UIColor(hex: increased ? (lightIncreased ?? lightHex) : lightHex)
            }
        })
    }
}

extension UIColor {
    convenience init(hex: UInt32, alpha: CGFloat = 1) {
        self.init(
            red: CGFloat((hex >> 16) & 0xFF) / 255,
            green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255,
            alpha: alpha
        )
    }
}

// MARK: - Palette

/// A palette colour in a theme, the student's by default. Classic returns it
/// untouched; every other theme returns it turned to that theme's hue at the
/// same luminance, from the table `Scripts/make_theme_table.py` generates.
/// Holding luminance is what lets every contrast figure measured on the
/// default hold in every theme. A hex missing from the table comes back
/// unchanged, so a colour added without regenerating stays blue rather than
/// breaking; `check_themes.py` fails until the table is rebuilt.
func themed(_ hex: UInt32, in theme: AccentTheme = Palette.accentTheme) -> UInt32 {
    ThemeTable.full(theme)[hex] ?? hex
}

/// As `themed`, for colours that mark a state of their own: `emphasis`, the
/// coin, and the muted marks. In a theme whose hue sits on correct, wrong or
/// the streak (`AccentTheme.mutesMarks`) these keep the hue at almost no
/// chroma, so a flag in the red theme is never wrong-answer red.
func themedQuiet(_ hex: UInt32, in theme: AccentTheme = Palette.accentTheme) -> UInt32 {
    ThemeTable.quiet(theme)[hex] ?? hex
}

/// The palette in one theme. `Palette` reads these for the student's theme;
/// the Shop's preview reads them for the theme it is showing. The hexes are
/// Classic's.
extension AccentTheme {
    // Surfaces
    var canvas: Color       { Color(lightHex: themed(0xDFECF7, in: self), darkHex: themed(0x000000, in: self)) }
    var card: Color         { Color(lightHex: themed(0xECF4FA, in: self), darkHex: themed(0x041625, in: self)) }
    var cardRaised: Color   { Color(lightHex: themed(0xF6F9FD, in: self), darkHex: themed(0x08243E, in: self)) }
    var cardSunken: Color   { Color(lightHex: themed(0xCCE1F2, in: self), darkHex: themed(0x0C3861, in: self)) }
    var stroke: Color       { Color(lightHex: themed(0xC0D9EF, in: self), darkHex: themed(0x092D4D, in: self)) }
    var strokeStrong: Color { Color(lightHex: themed(0x97C1E5, in: self), darkHex: themed(0x17538D, in: self)) }

    // Text
    var textPrimary: Color { Color(lightHex: themed(0x000000, in: self), darkHex: themed(0xDFECF7, in: self)) }
    var textSecondary: Color {
        Color(lightHex: themed(0x4C4C4E, in: self), darkHex: themed(0x86A7C3, in: self),
              lightIncreased: themed(0x2E2E30, in: self), darkIncreased: themed(0xB4CCE0, in: self))
    }
    var textTertiary: Color {
        Color(lightHex: themed(0x8497A7, in: self), darkHex: themed(0x53697D, in: self),
              lightIncreased: themed(0x50626F, in: self), darkIncreased: themed(0x9AB4C8, in: self))
    }

    // States
    var markAccent: Color {
        mutesMarks
            ? Color(lightHex: themedQuiet(0x0F487C, in: self), darkHex: themedQuiet(0x61A1D7, in: self))
            : accent
    }
    var markAccentSoft: Color {
        mutesMarks
            ? Color(lightHex: themedQuiet(0xD4DEE7, in: self), darkHex: themedQuiet(0x092D4D, in: self))
            : accentSoft
    }
    var emphasis: Color     { Color(lightHex: themedQuiet(0x2A71B9, in: self), darkHex: themedQuiet(0x2A71B9, in: self)) }
    var emphasisSoft: Color { Color(lightHex: themedQuiet(0xDDE8F4, in: self), darkHex: themedQuiet(0x0D243B, in: self)) }

    // Furniture
    var inactive: Color  { Color(lightHex: themed(0x90BDE3, in: self), darkHex: themed(0x3A4B5C, in: self)) }
    var dialTrack: Color { Color(lightHex: themed(0x97B8DA, in: self), darkHex: themed(0x0C3861, in: self)) }
    var shadow: Color    { Color(lightHex: themed(0x0F487C, in: self), darkHex: themed(0x000000, in: self)) }

    // Study's card. The same in light and dark, because it is one lit object
    // on either page. White reads 4.91 on the brightest stop and more on the
    // rest; `heroQuiet` is for the large figure only, at 4.59 and 3.56 on the
    // two stops it sits between.
    var heroTop: Color { Color(lightHex: themed(0x000722, in: self), darkHex: themed(0x000722, in: self)) }
    var heroDeep: Color { Color(lightHex: themed(0x0A256C, in: self), darkHex: themed(0x0A256C, in: self)) }
    var heroMid: Color { Color(lightHex: themed(0x1340B3, in: self), darkHex: themed(0x1340B3, in: self)) }
    var heroBright: Color { Color(lightHex: themed(0x1850D1, in: self), darkHex: themed(0x1850D1, in: self)) }
    var heroBase: Color { Color(lightHex: themed(0x306CD9, in: self), darkHex: themed(0x306CD9, in: self)) }
    var heroQuiet: Color { Color(lightHex: themed(0x9DBCFF, in: self), darkHex: themed(0x9DBCFF, in: self)) }
}

/// Semantic colours derived from the supplied blue, slate, and black palette.
/// Green, red, flame orange, and metal highlights are reserved for states or
/// materials that need their familiar meaning. These are app colours, not
/// official DECA brand colours; `PrivacyPolicy.swift` carries the disclaimer.
///
/// **Every role but the state colours follows the theme**, so a theme is a
/// whole palette in one hue family, as Classic is in blue, rather than one
/// accent on blue surfaces. The values live on `AccentTheme` above.
enum Palette {
    /// The student's theme. Set at launch and on every change from settings.
    static var accentTheme: AccentTheme = .deca

    // Surfaces
    static var canvas: Color       { accentTheme.canvas }
    static var card: Color         { accentTheme.card }
    static var cardRaised: Color   { accentTheme.cardRaised }
    /// Chips, pills, and recessed controls. It is lighter than `card` in dark mode.
    static var cardSunken: Color   { accentTheme.cardSunken }
    static var stroke: Color       { accentTheme.stroke }
    static var strokeStrong: Color { accentTheme.strokeStrong }

    // Text
    static var textPrimary: Color   { accentTheme.textPrimary }
    /// Increased variants preserve contrast on cards and chips.
    static var textSecondary: Color { accentTheme.textSecondary }
    /// Quiet text; Increase Contrast uses values that clear 4.5:1 on its surfaces.
    static var textTertiary: Color  { accentTheme.textTertiary }

    // Meaningful accents
    /// The student can change the accent. Correct and incorrect colours remain fixed.
    static var accent: Color { accentTheme.accent }
    static var accentSoft: Color { accentTheme.accentSoft }
    /// The accent wherever it marks work: a chosen answer before it is marked,
    /// answered cells in an exam, the 65–85% band on a score, and the day's
    /// goal met. Red, Orange, Yellow and Green mark in a muted version of
    /// their own hue instead, because at full strength it would sit on the
    /// colours for correct, wrong and the streak. See `AccentTheme.mutesMarks`.
    static var markAccent: Color { accentTheme.markAccent }
    static var markAccentSoft: Color { accentTheme.markAccentSoft }
    /// A chosen answer, filled. Cobalt, except in the four themes whose hue
    /// sits on correct, wrong or the streak, which fill with their muted mark.
    static var markFill: Color { accentTheme.mutesMarks ? markAccent : accentTheme.heroBright }
    static var markFillInk: Color { accentTheme.mutesMarks ? canvas : .white }
    static let success     = Color(lightHex: 0x1C7A4F, darkHex: 0x4FC78D)
    static let successSoft = Color(lightHex: 0xDCEDE4, darkHex: 0x0F241A)
    static let danger      = Color(lightHex: 0xB33A34, darkHex: 0xEF6F62)
    static let dangerSoft  = Color(lightHex: 0xF3DEDC, darkHex: 0x2A1513)

    /// Student-marked states such as bookmarks, flags, freezes, and running timers.
    /// This role must stay distinct from the accent because several views show both.
    static var emphasis: Color     { accentTheme.emphasis }
    static var emphasisSoft: Color { accentTheme.emphasisSoft }

    static var inactive: Color { accentTheme.inactive }

    /// Unfilled `DayArc` channel. The separate value keeps it visible against
    /// the canvas without reducing fill contrast.
    static var dialTrack: Color { accentTheme.dialTrack }

    /// Decorative streak flame. Separate light and dark values keep it orange
    /// and visually distinct from the incorrect-answer red.
    static let flame     = Color(lightHex: 0xEA580C, darkHex: 0xFF9436)

    /// Hot inner layer, always drawn inside `flame`.
    static let flameCore = Color(lightHex: 0xF79A3C, darkHex: 0xFFD08A)

    /// The concept feed's liked heart: a reel's red, asked for by name. Not
    /// themed, like the flame. 1.6 from `danger` in light, and it only ever
    /// sits on the feed's rail, never beside a marked answer.
    static let liked     = Color(lightHex: 0xFE2C55, darkHex: 0xFE2C55)

    /// The concept feed's saved bookmark: a reel's yellow. A true yellow is
    /// 1.26 on the light canvas, so light mode takes a deep gold (2.04); the
    /// "Saved" label beside it carries the fact either way.
    static let savedMark = Color(lightHex: 0xD99A00, darkHex: 0xFACE15)

    static var shadow: Color { accentTheme.shadow }

    /// Study's card, dark at the top and bright at the foot.
    static var heroGradient: LinearGradient {
        let t = accentTheme
        return LinearGradient(stops: [.init(color: t.heroTop, location: 0),
                                      .init(color: t.heroDeep, location: 0.18),
                                      .init(color: t.heroMid, location: 0.46),
                                      .init(color: t.heroBright, location: 0.72),
                                      .init(color: t.heroBase, location: 1)],
                              startPoint: .top, endPoint: .bottom)
    }
    /// The goal beside today's count. Large figures only.
    static var heroQuiet: Color { accentTheme.heroQuiet }
    /// The front of the wallet's pocket. White reads 6.76 on it.
    static var heroPocket: Color { accentTheme.heroBright }
    /// Words on the white button that sits on the card, in either scheme.
    static let heroInk = Color(lightHex: 0x06070B, darkHex: 0x06070B)
}

// MARK: - Spacing / radius

/// Shared layout measurements. Keep header, peer, and section gaps distinct so
/// related content stays grouped.
enum Metrics {
    static let gutter: CGFloat = 20
    /// The larger radius separates borderless cards from the canvas.
    static let cardRadius: CGFloat = 24
    static let controlRadius: CGFloat = 16
    static let rowMinHeight: CGFloat = 56
    static let headerGap: CGFloat = 10
    static let stackSpacing: CGFloat = 14
    static let sectionSpacing: CGFloat = 32
}

// MARK: - Typography

/// Manrope throughout; the other faces belong to the launch intros and the G.
/// All are OFL licensed. Relative custom fonts preserve Dynamic Type.
enum AppType {
    /// The word in the Serif intro, and nothing else now.
    static let display  = "InstrumentSerif-Regular"
    /// Intro wordmark only; a monoline script whose letters can be written
    /// out along a pen path. Not a UI face.
    static let script   = "Sacramento-Regular"
    /// The intro's traced wordmark, and nothing else. Pinned to Michroma: the
    /// letterform drawn on the launch screen is the app's mark, so it does not
    /// move when the interface typeface does.
    static let wordmark = "Michroma-Regular"
    static let regular  = "Manrope-Regular"
    static let medium   = "Manrope-Medium"
    static let semibold = "Manrope-SemiBold"
}

extension Font {
    // Headings are Manrope Medium, one family with the text under them. They
    // were Instrument Serif, which is a third narrower, so each size came down
    // to keep a heading within about 30% of the width it had (measured
    // on the strings the app shows).
    static let appLargeTitle = Font.custom(AppType.medium, size: 32, relativeTo: .largeTitle)
    /// A screen's own title.
    static let appPlainTitle = Font.custom(AppType.medium, size: 36, relativeTo: .largeTitle)
    static let appTitle      = Font.custom(AppType.medium, size: 24, relativeTo: .title2)

    static let appSectionTitle = Font.custom(AppType.medium, size: 20, relativeTo: .title3)

    /// Titles inside a card or tile.
    static let appTileTitle = Font.custom(AppType.medium, size: 17, relativeTo: .callout)

    // Text and UI; Manrope.
    static let appHeadline    = Font.custom(AppType.semibold, size: 17, relativeTo: .headline)
    static let appBody        = Font.custom(AppType.regular,  size: 17, relativeTo: .body)
    static let appBodyMedium  = Font.custom(AppType.medium,   size: 17, relativeTo: .body)
    static let appCallout     = Font.custom(AppType.regular,  size: 16, relativeTo: .callout)
    static let appFootnote    = Font.custom(AppType.regular,  size: 13, relativeTo: .footnote)
    static let appCaption     = Font.custom(AppType.regular,  size: 12, relativeTo: .caption)
    static let appCaptionBold = Font.custom(AppType.semibold, size: 12, relativeTo: .caption)

    /// Questions and scenarios use the sans-serif face for fast reading.
    static let appStem = Font.custom(AppType.medium, size: 20, relativeTo: .title3)
    static let appQuestion = Font.custom(AppType.semibold, size: 20, relativeTo: .title3)

    /// A text weight at a fixed size, for labels inside fixed-height chrome
    /// where Dynamic Type growth would break the layout.
    static func appSans(_ size: CGFloat, weight: Font.Weight = .regular) -> Font {
        Font.custom(name(for: weight), fixedSize: size)
    }

    /// Counters, timers and scores. Manrope carries `tnum`, so
    /// `monospacedDigit()` stops digits jittering as they change.
    static func numeric(_ size: CGFloat, weight: Font.Weight = .bold) -> Font {
        Font.custom(name(for: weight), fixedSize: size).monospacedDigit()
    }

    /// Fixed-size display figures, at the size the serif was asked for; Manrope
    /// is drawn at 0.78 of it, which is about the same width. Use `numeric(_:)` when changing digit width matters.
    static func appDisplay(_ size: CGFloat) -> Font {
        Font.custom(AppType.medium, fixedSize: size * 0.78).monospacedDigit()
    }

    private static func name(for weight: Font.Weight) -> String {
        switch weight {
        case .bold, .heavy, .black, .semibold: return AppType.semibold
        case .medium:                          return AppType.medium
        default:                               return AppType.regular
        }
    }
}

// MARK: - Card styling

struct CardBackground: ViewModifier {
    var padding: CGFloat = 16
    var radius: CGFloat = Metrics.cardRadius
    var fill: Color = Palette.card

    func body(content: Content) -> some View {
        content
            .padding(padding)
            .background(
                // Shadow only the opaque shape to avoid an offscreen render of
                // the card's full contents. Fill and shadow provide elevation.
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .fill(fill)
                    .shadow(color: Palette.shadow.opacity(0.06), radius: 18, x: 0, y: 8)
            )
    }
}

// MARK: - Bottom bar inset

/// Tab-bar height published so screens can reserve space inside navigation stacks.
private struct BottomBarInsetKey: EnvironmentKey {
    static let defaultValue: CGFloat = 0
}

extension EnvironmentValues {
    var bottomBarInset: CGFloat {
        get { self[BottomBarInsetKey.self] }
        set { self[BottomBarInsetKey.self] = newValue }
    }
}

/// Adds the shared background, grain and bottom-bar clearance.
struct AppCanvas: ViewModifier {
    @Environment(\.bottomBarInset) private var bottomBarInset
    /// Drives the ambient parallax. Read from the same `ScrollOffsetKey`
    /// preference the status bar scrim uses; preferences travel *up*, so a
    /// probe inside the screen's `ScrollView` reaches this without any screen
    /// having to pass anything down. A screen with no probe simply stays at 0.
    @State private var scroll: CGFloat = 0

    func body(content: Content) -> some View {
        content
            .safeAreaInset(edge: .bottom, spacing: 0) {
                Color.clear.frame(height: bottomBarInset)
            }
            .background(AmbientTexture(scroll: scroll))
            // Overlay grain here so full-screen covers receive it too.
            .overlay(GrainOverlay())
            // Observe the content's scroll preference outside the background.
            .onPreferenceChange(ScrollOffsetKey.self) { scroll = $0 ?? 0 }
            // Every screen in the app goes through here, so this is the one
            // place that can count them. `transformPreference` rather than
            // `preference`, because `preference` *sets* and would discard a
            // pushed screen's own tally when the push happens to sit inside
            // this screen's subtree rather than beside it.
            .transformPreference(ScreenChromeKey.self) { $0.screens += 1 }
    }
}

extension View {
    func appCard(padding: CGFloat = 16,
                 radius: CGFloat = Metrics.cardRadius,
                 fill: Color = Palette.card) -> some View {
        modifier(CardBackground(padding: padding, radius: radius, fill: fill))
    }

    /// Applies the app canvas colour behind a scrolling screen, and reserves
    /// room for the tab bar when one is present.
    func appCanvas() -> some View {
        modifier(AppCanvas())
    }

    @ViewBuilder
    func hidden(_ shouldHide: Bool) -> some View {
        if shouldHide { self.hidden() } else { self }
    }
}

// MARK: - Pill / tag

/// A neutral capsule label. Pass a color when the label carries status.
struct TagPill: View {
    let text: String
    var color: Color = Palette.textSecondary
    /// A wash of `color`, or nil for the neutral chip on `cardSunken`.
    var soft: Color? = nil
    var icon: String? = nil

    var body: some View {
        HStack(spacing: 4) {
            if let icon {
                Image(systemName: icon).font(.system(size: 10, weight: .bold))
                    .foregroundStyle(color)
            }
            Text(text)
                .font(.appCaptionBold)
                .lineLimit(1)
                // A chip filled from its own colour cannot also use that
                // colour for its words (§8.62): emphasis on its own wash is
                // 4.07:1 in light and 3.12 in dark. The wash and the icon
                // carry the colour; the words take the ink.
                .foregroundStyle(soft == nil ? color : Palette.textPrimary)
        }
        .padding(.horizontal, 11)
        .padding(.vertical, 6)
        .background(Capsule(style: .continuous).fill(soft ?? Palette.cardSunken))
        .accessibilityLabel(text)
    }
}

// MARK: - Appearance preference

enum AppearanceMode: String, CaseIterable, Codable {
    case system, light, dark

    var title: String {
        switch self {
        case .system: return "System"
        case .light:  return "Light"
        case .dark:   return "Dark"
        }
    }

    var colorScheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .light:  return .light
        case .dark:   return .dark
        }
    }
}
