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
    init(lightHex: UInt32, darkHex: UInt32) {
        self.init(uiColor: UIColor { traits in
            traits.userInterfaceStyle == .dark
                ? UIColor(hex: darkHex)
                : UIColor(hex: lightHex)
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

/// DECA blue and gold on a dark, near-neutral ground.
///
/// **Dark is the primary scheme** — the reference is a black app with a light
/// variant, not the other way round. Ground #000000, cards #141414, pills
/// #2C2C2C, all sampled from it.
///
/// **On black, "sunken" is lighter than "card".** `cardSunken` is a role — the
/// recessed control surface, chips and plates — not a luminance. Against black
/// every surface steps *up*; in light mode the relationship inverts. The name
/// describes what a thing is for, not which way it moves.
///
/// **The ramp is navy, not grey.** It was neutral, and neutral is what made
/// the app read as a premium study app that happened to be painted blue: the
/// only blue on screen was the accent, so every surface underneath it was
/// arguing for a different app. The surfaces now carry the accent's own hue.
///
/// **Every step was re-derived at held luminance**, by mixing the old grey
/// toward `#0B3C91` and then rescaling in linear light until the relative
/// luminance matched the value it replaced. That is what makes this safe to do
/// wholesale — no contrast ratio in the app moved by more than 0.2 (measured:
/// textPrimary on card 15.71 → 15.67 light, 16.59 → 16.55 dark; textSecondary
/// on card 4.92 → 4.93 light, which is the one that has to clear 4.5).
///
/// **Light and dark take different strengths, and they have to.** Light mode
/// sits near white, where there is headroom for saturation, so the same 30%
/// mix that gives dark mode `#091427` gives light mode a pastel baby blue.
/// Light is mixed at 10–15% and reads as cool paper; dark at 30–32% and reads
/// as navy. One strength for both was tried first and light was the one that
/// broke.
///
/// **The dark ground stays pure black.** Tinting it to `#05080F` was measured
/// and rejected: the card-on-canvas step in dark is already only 1.13:1, the
/// fill carries it alone because a shadow does nothing on black, and lifting
/// the ground drops it to 1.09. Four percent of the only elevation signal dark
/// mode has, spent on tinting the one surface `GrainOverlay` already tints.
///
/// The earlier warm pass — a red cast under a coral accent — is the opposite
/// move and stays rejected: it sent the blue violet and the gold orange.
///
/// **On the two brand colours.** These are tuned for this palette rather than
/// lifted from a brand guide: DECA's identity is a royal blue with a gold, and
/// these are values of that character picked to hold contrast on #000 and on a
/// light grey. They are not claimed to be official hexes — if exact brand
/// values are wanted they have to come from DECA's own guidelines.
///
/// Note that the app carries a non-affiliation disclaimer
/// (`PrivacyPolicy.swift`) and §9 tracks trademark exposure as open. Looking
/// like DECA's own app is the thing that disclaimer exists to deny.
enum Palette {
    // Surfaces
    static let canvas       = Color(lightHex: 0xD3D9E6, darkHex: 0x000000)
    static let card         = Color(lightHex: 0xE5EAF6, darkHex: 0x091427)
    static let cardRaised   = Color(lightHex: 0xEEF3FF, darkHex: 0x131F34)
    /// Chips, pills and plates. See the note above on why this is *lighter*
    /// than `card` in dark mode.
    static let cardSunken   = Color(lightHex: 0xC5CEDE, darkHex: 0x1E2C45)
    static let stroke       = Color(lightHex: 0xBCC6D8, darkHex: 0x1E2C45)
    static let strokeStrong = Color(lightHex: 0x9FA9BB, darkHex: 0x2E3D59)

    // Text
    static let textPrimary   = Color(lightHex: 0x0D111A, darkHex: 0xEEF3FE)
    static let textSecondary = Color(lightHex: 0x5C6475, darkHex: 0x8B95A9)
    static let textTertiary  = Color(lightHex: 0x8890A1, darkHex: 0x5C6678)

    // Meaningful accents
    /// The accent is the one colour a student can change, from the customise
    /// shop. It is a `var` rather than a `let` for that reason, set once at
    /// launch from settings and again whenever a theme is selected.
    ///
    /// Green for correct and red for wrong stay fixed — a student able to
    /// repaint "correct" as red would be buying a legibility bug. The widget
    /// keeps its own accent and does not follow the theme: it cannot import the
    /// app, and a themed widget would need the value plumbed through the shared
    /// snapshot.
    static var accentTheme: AccentTheme = .deca
    static var accent: Color { accentTheme.accent }
    static var accentSoft: Color { accentTheme.accentSoft }
    static let success     = Color(lightHex: 0x1C7A4F, darkHex: 0x4FC78D)
    static let successSoft = Color(lightHex: 0xDCEDE4, darkHex: 0x0F241A)
    static let danger      = Color(lightHex: 0xB33A34, darkHex: 0xEF6F62)
    static let dangerSoft  = Color(lightHex: 0xF3DEDC, darkHex: 0x2A1513)

    /// Marked-by-the-student state: bookmarks, flags, banked freezes, a running
    /// timer, a gold achievement. **This is gold again**, which is what the
    /// role was originally called and what it originally meant — it spent two
    /// themes as plain text-colour because neither had a warm hue to spare.
    ///
    /// It must stay distinct from `accent`, and that is load-bearing rather
    /// than taste. Aliasing the two collapsed a dozen live conditionals that
    /// distinguish exactly these things — the mock exam navigator's flagged
    /// against answered, a running timer against a stopped one, `MasteryBand`'s
    /// developing against proficient. Each would have rendered both branches in
    /// one colour: not a duller screen, a screen that stops telling the truth.
    /// Gold against blue satisfies that with room to spare.
    static let emphasis     = Color(lightHex: 0x8A6206, darkHex: 0xEFB828)
    static let emphasisSoft = Color(lightHex: 0xEDE2C6, darkHex: 0x2B2210)

    static let inactive    = Color(lightHex: 0xA6A8AD, darkHex: 0x3D3D3D)

    static let shadow = Color(lightHex: 0x14161C, darkHex: 0x000000)
}

// MARK: - Spacing / radius

/// Three vertical gaps, and they are a hierarchy rather than three numbers:
/// `headerGap` (10) binds a `SectionHeader` to the content it names,
/// `stackSpacing` (14) separates peers inside one group, and `sectionSpacing`
/// (32) separates groups from each other.
///
/// A screen that uses one gap everywhere is the failure mode — the eye has
/// nothing to group by, so a heading floats as far from its own content as
/// from the section above it and every screen reads as one long list. Keep
/// header < peer < section on any new screen.
///
/// `sectionSpacing` went 24 → 32 because grouping was still not doing enough
/// work on Study and Progress, the two densest screens. It is raised here
/// rather than overridden on those two: seventeen screens read this value,
/// and a Study screen spaced differently from Settings looks like a bug
/// rather than a decision. What matters is the ratio — at 14 against 24 the
/// section break was under twice the peer gap, which is inside the range the
/// eye reads as "slightly further apart" rather than as "new thing".
enum Metrics {
    static let gutter: CGFloat = 20
    /// 18 → 24. The reference's cards are noticeably rounder than the old
    /// panes, and at 18 a borderless card reads as a rectangle of slightly
    /// different grey rather than as an object. Radius is doing the work the
    /// border used to.
    static let cardRadius: CGFloat = 24
    static let controlRadius: CGFloat = 16
    static let rowMinHeight: CGFloat = 56
    static let headerGap: CGFloat = 10
    static let stackSpacing: CGFloat = 14
    static let sectionSpacing: CGFloat = 32
}

// MARK: - Typography

/// Instrument Serif for display, Manrope for everything else.
///
/// A high-contrast display serif over a grotesque — the reference's entire
/// voice is that pairing, and nothing else in it carries as much of the look.
/// Both faces are OFL and both were already in this repo's history, recovered
/// rather than re-sourced. **That also retires the App Store blocker**: Area
/// Inktrap was "all rights reserved" under an Adobe Fonts EULA with fsType 4
/// and could not legally ship. This can.
///
/// **The ladder is re-derived from Instrument Serif's width, as every ladder
/// here has to be.** It averages 0.392 em per lowercase letter — half of Area
/// Black's 0.580 and well under Michroma's 0.719 — so the display sizes go up
/// rather than down. Measured against the strings that constrain each level:
/// "Nearly there" is 183pt at 44, so it holds one line on an iPhone 8's 339pt
/// at 134% Dynamic Type with 90pt to spare; "Today's study" is the widest
/// heading the app produces and still clears it. 56 would not — it puts that
/// string at 354pt against 339.
///
/// Its x-height is 0.510 against Area's 0.558, so 44pt here has roughly the
/// apparent size 40pt did before. The jump is smaller than the numbers suggest.
///
/// **Instrument Serif ships one weight.** That is correct for this design — the
/// reference's headings are a light, high-contrast serif, never a bold one —
/// but it means `.weight(.bold)` on a heading is silently a no-op (§8.27).
/// Hierarchy below the display level is carried by Manrope's three weights.
///
/// Manrope was chosen on measurement rather than taste: of fourteen candidates
/// it has the largest x-height relative to em (0.540), which is what legibility
/// at caption sizes depends on, and it ships `tnum`, which `numeric()` needs.
/// These are the hand-corrected files — Google's static instances all report a
/// PostScript name of `ManropeExtraLight-*` and collapse to one weight (§8.8);
/// the copies restored here have rewritten name tables and were re-verified
/// (`Manrope-Regular`, `-Medium`, `-SemiBold`) before adoption.
///
/// Everything goes through `Font.custom(_:size:relativeTo:)` rather than a
/// pre-scaled `UIFont`: a `UIFont` built with `UIFontMetrics` resolves once and
/// caches, so it silently stops responding to the reader's text-size setting.
enum AppType {
    /// The display serif. One cut, no bold — see above.
    static let display  = "InstrumentSerif-Regular"
    /// Kept as a separate name because call sites ask for two registers, but
    /// the family has one weight so both resolve to it.
    static let displayThin = "InstrumentSerif-Regular"
    static let displayBold = "InstrumentSerif-Regular"
    /// Intro wordmark only — a monoline script whose letters can be written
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
    // Display — Instrument Serif, and the sizes go *up* because the face is
    // narrow. See the note on `AppType`; each is pinned to a measured string.
    static let appLargeTitle = Font.custom(AppType.display, size: 44, relativeTo: .largeTitle)
    static let appTitle      = Font.custom(AppType.display, size: 30, relativeTo: .title2)

    /// Section titles. Still the serif — the reference sets every heading in
    /// it, down to "Daily sessions" and "Your progress", and switching to the
    /// sans partway down the page is what would break the voice.
    static let appSectionTitle = Font.custom(AppType.display, size: 24, relativeTo: .title3)

    /// Titles inside a card or tile. Below this the serif's hairlines start to
    /// disappear, so everything smaller is Manrope.
    static let appTileTitle = Font.custom(AppType.display, size: 19, relativeTo: .callout)

    // Text and UI — Manrope.
    static let appHeadline    = Font.custom(AppType.semibold, size: 17, relativeTo: .headline)
    static let appBody        = Font.custom(AppType.regular,  size: 17, relativeTo: .body)
    static let appBodyMedium  = Font.custom(AppType.medium,   size: 17, relativeTo: .body)
    static let appCallout     = Font.custom(AppType.regular,  size: 16, relativeTo: .callout)
    static let appFootnote    = Font.custom(AppType.regular,  size: 13, relativeTo: .footnote)
    static let appCaption     = Font.custom(AppType.regular,  size: 12, relativeTo: .caption)
    static let appCaptionBold = Font.custom(AppType.semibold, size: 12, relativeTo: .caption)

    /// Question and scenario copy — the most-read text in the app, and
    /// deliberately the sans. A high-contrast serif at 20pt for paragraphs a
    /// student reads under time pressure is a worse read than a grotesque.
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

    /// The serif at a fixed size, for the figures the reference sets in it —
    /// the big "73" on a progress chart, a day's remaining count.
    ///
    /// Instrument Serif's digits are **not** tabular, so a counting animation
    /// drifts as it rolls. `monospacedDigit()` is applied in case a future cut
    /// ships `tnum`; where the drift would matter, use `numeric(_:)`.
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
                // The shadow belongs to the card's shape, not to the card.
                // Applied to the whole modified view it would blur the
                // composite — background and every glyph of text — which costs
                // an offscreen render pass per card per frame, and there are
                // 80-odd cards' worth of call sites. The fill is opaque, so the
                // text never contributed anything visible to the shadow anyway:
                // same picture, one cheap pass.
                //
                // **No border.** Every card used to carry a 1pt gradient
                // stroke, which on a neutral palette reads as an outline drawn
                // around the object rather than as the object having an edge.
                // Elevation is now fill plus shadow alone: in light the card is
                // #FDFDFD on #F2F2F2 and the shadow seats it; in dark it is
                // #252525 on #000000, where the shadow contributes nothing and
                // the fill step carries it by itself.
                //
                // Wide and soft — radius 18 at 6% rather than radius 10 at 5%.
                // A tight shadow under a 24pt radius looks like a drop shadow;
                // a wide one looks like the card is slightly off the page,
                // which is the whole effect.
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .fill(fill)
                    .shadow(color: Palette.shadow.opacity(0.06), radius: 18, x: 0, y: 8)
            )
    }
}

// MARK: - Bottom bar inset

/// Height the tab bar occupies, published to the tab hierarchy so scrollable
/// screens can reserve room for it.
///
/// The obvious approach — `safeAreaInset` on the tab content in `RootView` —
/// does not work: each tab wraps its screens in a `NavigationStack`, which
/// establishes its own safe area and swallows the inset, leaving content
/// stranded behind the bar. Publishing the value instead lets `appCanvas()`
/// apply the inset *inside* the navigation stack, where it takes effect.
private struct BottomBarInsetKey: EnvironmentKey {
    static let defaultValue: CGFloat = 0
}

extension EnvironmentValues {
    var bottomBarInset: CGFloat {
        get { self[BottomBarInsetKey.self] }
        set { self[BottomBarInsetKey.self] = newValue }
    }
}

/// The ground, and room for the tab bar.
///
/// This hosted a Metal light field once — three drifting pools of the palette's
/// meaning colours with an interactive dot grid. That went with the monochrome
/// palette, and its replacement is `AmbientTexture`: the same idea of depth
/// behind the page, but tonal rather than coloured, and built from Core
/// Graphics rather than a shader so it cannot fail to compile on a machine
/// without Xcode's Metal Toolchain.
struct AppCanvas: ViewModifier {
    @Environment(\.bottomBarInset) private var bottomBarInset

    func body(content: Content) -> some View {
        content
            .safeAreaInset(edge: .bottom, spacing: 0) {
                Color.clear.frame(height: bottomBarInset)
            }
            .background(AmbientTexture())
            // Over the content, not behind it: behind, the grain only ever
            // textured the gaps between cards. Applied here rather than once at
            // the root because the root's overlay cannot reach a
            // `fullScreenCover` — a practice session is presented above it, and
            // would have been the one screen in the app with no texture on it.
            .overlay(GrainOverlay())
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

/// A small capsule label.
///
/// Neutral by default — grey on grey. It used to default to the accent on
/// accent-soft, which meant every incidental tag in the app was coloured; on a
/// palette that spends colour deliberately, a tag is chrome and chrome is grey.
/// The call sites that carry meaning still pass `Palette.success` or
/// `Palette.danger` explicitly and are unaffected.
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
