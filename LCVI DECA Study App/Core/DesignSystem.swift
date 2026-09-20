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
    /// A colour that answers the appearance, and — where a role supplies them —
    /// the Increase Contrast setting.
    ///
    /// The increased variants default to the base values, so every existing
    /// call site keeps rendering exactly what it rendered before. Only the
    /// roles that pass them opt in.
    ///
    /// This works because the provider already receives the whole
    /// `UITraitCollection`, which carries `accessibilityContrast` alongside
    /// `userInterfaceStyle`. One initialiser therefore reaches every `Palette`
    /// role without touching a single call site.
    ///
    /// The rule for choosing an increased value: **deepen within a role, never
    /// collapse two roles together.** §5a records what collapsing `emphasis`
    /// onto the accent cost — a dozen live conditionals drawing both branches
    /// in one colour, which is not a duller screen but a screen that has
    /// stopped telling the truth. Winning a contrast figure that way costs
    /// more than it buys.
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

/// Five blues, a grey and black — the supplied palette, and nothing else.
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
/// **The whole app is built from five colours.** Given, not chosen:
///
///     sky   #61A1D7    royal #2A71B9    deep  #0F487C
///     black #000000    slate #4C4C4E
///
/// Everything chromatic below is one of those five or a mix of two of them.
/// Nothing else has a hue. Three carve-outs, all deliberate:
///
/// - **Correct and wrong keep green and red.** A study app has to mark work,
///   and a student who cannot tell a right answer from a wrong one at a glance
///   has lost the feature. Explicitly agreed rather than assumed.
/// - **The metal ramps keep their white-to-black highlights** (`LiquidMetal`).
///   Metal is a *material*, not a colour: it is the specular that makes it
///   read as metal, and there is no version of a polished edge in five flat
///   blues. Both tones are now cut from this palette rather than being blue
///   and gold — see `MetalTone`.
/// - **White exists as ink, and only as ink.** This is the one real tension in
///   the brief. Light mode needs a ground lighter than `sky`, and dark mode
///   needs text lighter than `sky`, and no sixth colour was offered. So light
///   surfaces are tints of `sky` toward white and dark `textPrimary` is `sky`
///   tinted 80% to white — every one still on `sky`'s hue, none introducing a
///   new one. The strict alternative is dark body text set in `sky` itself:
///   7.59:1 on black, so it would pass, but a study app's longest reads are
///   its questions and a saturated blue paragraph is a worse read than a
///   near-white one.
///
/// **What each of the five is doing.** `black` is the dark ground. `deep` is
/// the surface hue — every dark surface is black mixed 30–78% toward it — and
/// the accent in light mode, where it holds 8.44:1 on a card. `sky` is the
/// surface hue in light mode, the ink in dark, and the accent in dark at
/// 6.62:1. `royal` is `emphasis`, and sits between the two in both schemes so
/// it can never be mistaken for the accent. `slate` is the one neutral:
/// `textSecondary` in light, and the base of the tertiary and inactive steps.
///
/// **Measured, not eyeballed.** textPrimary on card 18.89 light / 15.24 dark;
/// textSecondary on card 7.71 / 7.26 and on a chip 6.37 / 4.75 — that last one
/// is the figure that has to clear 4.5 and it was retuned twice to get there.
/// textTertiary is held *down* to 2.71 / 3.21, because it is the disclaimer
/// and the quietest thing on the screen by design.
///
/// **Soft fills step up in dark, not down.** `accentSoft` mixed toward black
/// landed under the card and a selected answer row vanished into it. In dark
/// every surface steps up from the ground — so the soft fills are mixed toward
/// black only far enough to sit 1.30 and 1.16 above the card they lie on.
///
/// **The dark ground stays pure black.** Tinting it to `#05080F` was measured
/// and rejected: the card-on-canvas step in dark is only 1.147:1, the fill
/// carries it alone because a shadow does nothing on black, and lifting the
/// ground drops it further. That is the only elevation signal dark mode has.
///
/// **On where these came from.** They were supplied as the palette to work in,
/// not sampled from a brand guide and not claimed to be anyone's official
/// values. That is worth keeping true: the app carries a non-affiliation
/// disclaimer and §9 tracks trademark exposure, so "these are the five colours
/// we were told to use" is a materially different statement from "these are
/// DECA's colours" and only the first one is being made.
///
/// Note that the app carries a non-affiliation disclaimer
/// (`PrivacyPolicy.swift`) and §9 tracks trademark exposure as open. Looking
/// like DECA's own app is the thing that disclaimer exists to deny.
enum Palette {
    /// The five, named. Everything chromatic in the app is one of these or a
    /// mix of two of them — see the note above.
    private static let sky   : UInt32 = 0x61A1D7
    private static let royal : UInt32 = 0x2A71B9
    private static let deep  : UInt32 = 0x0F487C
    private static let slate : UInt32 = 0x4C4C4E

    // Surfaces
    static let canvas       = Color(lightHex: 0xDFECF7, darkHex: 0x000000)
    static let card         = Color(lightHex: 0xECF4FA, darkHex: 0x041625)
    static let cardRaised   = Color(lightHex: 0xF6F9FD, darkHex: 0x08243E)
    /// Chips, pills and plates. See the note above on why this is *lighter*
    /// than `card` in dark mode.
    static let cardSunken   = Color(lightHex: 0xCCE1F2, darkHex: 0x0C3861)
    static let stroke       = Color(lightHex: 0xC0D9EF, darkHex: 0x092D4D)
    static let strokeStrong = Color(lightHex: 0x97C1E5, darkHex: 0x17538D)

    // Text
    static let textPrimary   = Color(lightHex: 0x000000, darkHex: 0xDFECF7)
    /// Increased variants measured against `card` and `cardSunken`, which are
    /// the two grounds these ever sit on.
    ///
    /// secondary  base 7.71 / 7.26 on card, 6.37 / **4.75** on a chip — that
    ///            last figure is the one §5a says took two retunes to clear
    ///            4.5. Increased takes it to 12.19 / 11.04 and 10.08 / 7.21,
    ///            while staying 1.55 / 1.38 away from `textPrimary` so the two
    ///            roles do not collapse into each other (§5a).
    static let textSecondary = Color(lightHex: 0x4C4C4E, darkHex: 0x86A7C3,
                                     lightIncreased: 0x2E2E30, darkIncreased: 0xB4CCE0)

    /// tertiary   base 2.71 / 3.21 on card and 2.24 / 2.10 on a chip — every
    ///            one of those is **below 4.5:1**, so this role fails contrast
    ///            at the default setting, not only under Increase Contrast.
    ///            The increased pair clears it on both grounds (5.69 / 8.49 and
    ///            4.71 / 5.55) and stays 3.32 / 1.80 from `textPrimary`.
    ///            The base values are left alone: they are what §5a measured
    ///            and what the shipped screens were tuned against, and moving
    ///            them is a design change rather than an accessibility one.
    static let textTertiary  = Color(lightHex: 0x8497A7, darkHex: 0x53697D,
                                     lightIncreased: 0x50626F, darkIncreased: 0x9AB4C8)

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
    /// timer, a flagged exam cell.
    ///
    /// **It was gold, and gold is not in the five.** It spent two themes as
    /// plain text-colour, one as gold, and is now `royal` — the middle blue —
    /// in both schemes.
    ///
    /// It must stay distinct from `accent`, and that is load-bearing rather
    /// than taste. Aliasing the two collapsed a dozen live conditionals that
    /// distinguish exactly these things — the mock exam navigator's flagged
    /// against answered, a running timer against a stopped one, `MasteryBand`'s
    /// developing against proficient. Each would have rendered both branches in
    /// one colour: not a duller screen, a screen that stops telling the truth.
    ///
    /// **Three blues is a tighter budget than blue-against-gold**, so this was
    /// measured rather than assumed. `royal` against `deep` is 1.86:1 in light
    /// and `royal` against `sky` is 1.82:1 in dark — both comfortably past the
    /// ~1.6 where two samples of one hue stop reading as two colours. The
    /// accent is the brighter one in both schemes, which is the right way
    /// round: an accent that is quieter than the thing it sits beside has
    /// stopped being an accent.
    static let emphasis     = Color(lightHex: 0x2A71B9, darkHex: 0x2A71B9)
    static let emphasisSoft = Color(lightHex: 0xDDE8F4, darkHex: 0x0D243B)

    static let inactive    = Color(lightHex: 0x90BDE3, darkHex: 0x3A4B5C)

    /// `DayArc`'s unfilled channel, and **the one role that could not be a
    /// shared surface**.
    ///
    /// It was `cardSunken`, which measured **1.12:1 against the light canvas** —
    /// under the ~1.3 where two blocks of one hue stop separating at all. So in
    /// light mode the dial had no visible extent: you saw a coloured stroke
    /// floating with no channel behind it and no sense of how far the day had
    /// left to run. Reported as hard to see, and that is the figure.
    ///
    /// **The two schemes want opposite moves, which is why one value could not
    /// serve.** In light the fill is *darker* than the track, so darkening the
    /// track lifts it off the canvas and pushes it toward the fill; in dark the
    /// fill is lighter, so the same move does the reverse. §6 warns against
    /// darkening the track and the warning is about **dark**, where it costs
    /// fill-against-track — dark is untouched here at 1.75 and keeps
    /// `cardSunken`'s value.
    ///
    /// Light is `#97B8DA`: **1.47 against the canvas**, 1.31x what it was, with
    /// the worst fill-against-track still **2.41** against the 2.08 floor §6
    /// records. Scanned rather than picked — the body is the tint at 0.85 *over*
    /// the track, so darkening the track darkens the fill too and part of every
    /// gain cancels.
    static let dialTrack = Color(lightHex: 0x97B8DA, darkHex: 0x0C3861)

    /// The streak flame — and **the one place a sixth hue appears in the app.**
    ///
    /// §5a's rule is that everything chromatic is one of the five supplied
    /// colours or a mix of two, with three carve-outs: green and red for
    /// correct and wrong, the metal ramps' white-to-black specular, and white
    /// as ink. This is a fourth, added on request. It is worth knowing it is a
    /// carve-out rather than an oversight, because the argument for the other
    /// three is that the thing being drawn *is* that colour in the world, and
    /// that argument covers a flame exactly as well as it covers a red cross.
    ///
    /// **It is a pair rather than a colour, and that is measured.** No single
    /// orange works in both schemes. The light canvas is `#DFECF7` at 0.824
    /// luminance, so an orange has to fall below 0.241 to clear 3:1 on it —
    /// and every orange that dark has turned to brick, which is where `danger`
    /// already lives: `#C2410C` clears 4.31 on the canvas and sits **1.14**
    /// from the wrong-answer red, well inside the ~1.6 where §5a says two
    /// colours stop reading as two.
    ///
    /// So the trade went to hue separation rather than to luminance, because
    /// the 3:1 graphic threshold is not binding here — the glyph is
    /// `.decorative()` and the figure beside it carries the whole meaning.
    /// Light `#EA580C`: 2.96 on the canvas, **1.65 from `danger`**. Dark
    /// `#FF9436`: 9.54 on black. Both are unmistakably orange, which a
    /// 4.31-against-the-canvas brick is not.
    static let flame     = Color(lightHex: 0xEA580C, darkHex: 0xFF9436)

    /// The hot core, one step toward the light. Never drawn on its own — it is
    /// a smaller flame sitting low inside `flame`, which is where a real one's
    /// hot part is. 1.63 / 1.53 against `flame`, which is enough to read as a
    /// second thing and not enough to read as a second colour.
    static let flameCore = Color(lightHex: 0xF79A3C, darkHex: 0xFFD08A)

    static let shadow = Color(lightHex: 0x0F487C, darkHex: 0x000000)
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
    /// Drives the ambient parallax. Read from the same `ScrollOffsetKey`
    /// preference the status bar scrim uses — preferences travel *up*, so a
    /// probe inside the screen's `ScrollView` reaches this without any screen
    /// having to pass anything down. A screen with no probe simply stays at 0.
    @State private var scroll: CGFloat = 0

    func body(content: Content) -> some View {
        content
            .safeAreaInset(edge: .bottom, spacing: 0) {
                Color.clear.frame(height: bottomBarInset)
            }
            .background(AmbientTexture(scroll: scroll))
            // Over the content, not behind it: behind, the grain only ever
            // textured the gaps between cards. Applied here rather than once at
            // the root because the root's overlay cannot reach a
            // `fullScreenCover` — a practice session is presented above it, and
            // would have been the one screen in the app with no texture on it.
            .overlay(GrainOverlay())
            // Attached outside the background so it observes the *content's*
            // preferences. The grain deliberately does not move with it: it is
            // texture on the glass the page is behind, and glass that slides
            // with the scenery stops reading as glass.
            .onPreferenceChange(ScrollOffsetKey.self) { scroll = $0 }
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
