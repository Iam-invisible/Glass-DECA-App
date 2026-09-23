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

/// Semantic colours derived from the supplied blue, slate, and black palette.
/// Green, red, flame orange, and metal highlights are reserved for states or
/// materials that need their familiar meaning. These are app colours, not
/// official DECA brand colours; `PrivacyPolicy.swift` carries the disclaimer.
enum Palette {
    /// Source colours used to build the semantic palette.
    private static let sky   : UInt32 = 0x61A1D7
    private static let royal : UInt32 = 0x2A71B9
    private static let deep  : UInt32 = 0x0F487C
    private static let slate : UInt32 = 0x4C4C4E

    // Surfaces
    static let canvas       = Color(lightHex: 0xDFECF7, darkHex: 0x000000)
    static let card         = Color(lightHex: 0xECF4FA, darkHex: 0x041625)
    static let cardRaised   = Color(lightHex: 0xF6F9FD, darkHex: 0x08243E)
    /// Chips, pills, and recessed controls. It is lighter than `card` in dark mode.
    static let cardSunken   = Color(lightHex: 0xCCE1F2, darkHex: 0x0C3861)
    static let stroke       = Color(lightHex: 0xC0D9EF, darkHex: 0x092D4D)
    static let strokeStrong = Color(lightHex: 0x97C1E5, darkHex: 0x17538D)

    // Text
    static let textPrimary   = Color(lightHex: 0x000000, darkHex: 0xDFECF7)
    /// Increased variants preserve contrast on cards and chips.
    static let textSecondary = Color(lightHex: 0x4C4C4E, darkHex: 0x86A7C3,
                                     lightIncreased: 0x2E2E30, darkIncreased: 0xB4CCE0)

    /// Quiet text; Increase Contrast uses values that clear 4.5:1 on its surfaces.
    static let textTertiary  = Color(lightHex: 0x8497A7, darkHex: 0x53697D,
                                     lightIncreased: 0x50626F, darkIncreased: 0x9AB4C8)

    // Meaningful accents
    /// The student can change the accent. Correct and incorrect colours remain fixed.
    static var accentTheme: AccentTheme = .deca
    static var accent: Color { accentTheme.accent }
    static var accentSoft: Color { accentTheme.accentSoft }
    /// The accent wherever it marks work: a chosen answer before it is marked,
    /// answered cells in an exam, the 65–85% band on a score, and the day's
    /// goal met. Red, Orange, Yellow and Green keep this in the default blue,
    /// because in those themes it would sit on the colours for correct, wrong
    /// and the streak. See `AccentTheme.keepsMarksDefault`.
    static var markAccent: Color {
        accentTheme.keepsMarksDefault ? AccentTheme.deca.accent : accentTheme.accent
    }
    static var markAccentSoft: Color {
        accentTheme.keepsMarksDefault ? AccentTheme.deca.accentSoft : accentTheme.accentSoft
    }
    static let success     = Color(lightHex: 0x1C7A4F, darkHex: 0x4FC78D)
    static let successSoft = Color(lightHex: 0xDCEDE4, darkHex: 0x0F241A)
    static let danger      = Color(lightHex: 0xB33A34, darkHex: 0xEF6F62)
    static let dangerSoft  = Color(lightHex: 0xF3DEDC, darkHex: 0x2A1513)

    /// Student-marked states such as bookmarks, flags, freezes, and running timers.
    /// This role must stay distinct from the accent because several views show both.
    static let emphasis     = Color(lightHex: 0x2A71B9, darkHex: 0x2A71B9)
    static let emphasisSoft = Color(lightHex: 0xDDE8F4, darkHex: 0x0D243B)

    static let inactive    = Color(lightHex: 0x90BDE3, darkHex: 0x3A4B5C)

    /// Unfilled `DayArc` channel. The separate value keeps it visible against
    /// the canvas without reducing fill contrast.
    static let dialTrack = Color(lightHex: 0x97B8DA, darkHex: 0x0C3861)

    /// Decorative streak flame. Separate light and dark values keep it orange
    /// and visually distinct from the incorrect-answer red.
    static let flame     = Color(lightHex: 0xEA580C, darkHex: 0xFF9436)

    /// Hot inner layer, always drawn inside `flame`.
    static let flameCore = Color(lightHex: 0xF79A3C, darkHex: 0xFFD08A)

    static let shadow = Color(lightHex: 0x0F487C, darkHex: 0x000000)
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

/// Instrument Serif handles display text; Manrope handles body text and UI.
/// Both families are OFL licensed. Relative custom fonts preserve Dynamic Type.
enum AppType {
    /// The display serif. One cut, no bold; see above.
    static let display  = "InstrumentSerif-Regular"
    /// Kept as a separate name because call sites ask for two registers, but
    /// the family has one weight so both resolve to it.
    static let displayThin = "InstrumentSerif-Regular"
    static let displayBold = "InstrumentSerif-Regular"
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
    // Display sizes account for Instrument Serif's narrow letterforms.
    static let appLargeTitle = Font.custom(AppType.display, size: 44, relativeTo: .largeTitle)
    static let appTitle      = Font.custom(AppType.display, size: 30, relativeTo: .title2)

    /// Section titles use the display face for a consistent hierarchy.
    static let appSectionTitle = Font.custom(AppType.display, size: 24, relativeTo: .title3)

    /// Titles inside a card or tile. Below this the serif's hairlines start to
    /// disappear, so everything smaller is Manrope.
    static let appTileTitle = Font.custom(AppType.display, size: 19, relativeTo: .callout)

    // Text and UI; Manrope.
    static let appHeadline    = Font.custom(AppType.semibold, size: 17, relativeTo: .headline)
    static let appBody        = Font.custom(AppType.regular,  size: 17, relativeTo: .body)
    static let appBodyMedium  = Font.custom(AppType.medium,   size: 17, relativeTo: .body)
    static let appCallout     = Font.custom(AppType.regular,  size: 16, relativeTo: .callout)
    static let appFootnote    = Font.custom(AppType.regular,  size: 13, relativeTo: .footnote)
    static let appCaption     = Font.custom(AppType.regular,  size: 12, relativeTo: .caption)
    static let appCaptionBold = Font.custom(AppType.semibold, size: 12, relativeTo: .caption)

    /// Questions and scenarios use the sans-serif face for fast reading.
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

    /// Fixed-size display figures. Use `numeric(_:)` when changing digit width matters.
    static func appDisplay(_ size: CGFloat) -> Font {
        Font.custom(AppType.display, fixedSize: size).monospacedDigit()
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
    var soft: Color = Palette.cardSunken
    var icon: String? = nil

    var body: some View {
        HStack(spacing: 4) {
            if let icon {
                Image(systemName: icon).font(.system(size: 10, weight: .bold))
            }
            Text(text)
                .font(.appCaptionBold)
                .lineLimit(1)
        }
        .foregroundStyle(color)
        .padding(.horizontal, 11)
        .padding(.vertical, 6)
        .background(Capsule(style: .continuous).fill(soft))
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
