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

/// Neutral monochrome, with colour reserved for the two things that must never
/// be ambiguous and one accent the student owns.
///
/// **The greys are dead neutral — R = G = B at every step.** The palette this
/// replaced was blue-grey (#F4F6FA / #0D1219), and mixing a tinted grey with a
/// monochrome layout is the failure mode: against true black a navy surface
/// reads as a colour choice nobody made. Sampled from the reference: canvas
/// #F2F2F2 / #000000, raised #FDFDFD / #252525, sunken #E4E4E4 / #1A1A1A.
///
/// Dark mode is **true black**, not a dark grey, and that is what makes the
/// elevation model work in both schemes without a second set of rules. In light
/// a card is lighter than its ground and casts a shadow; in dark a card is
/// lighter than its ground and the shadow is invisible against black, so the
/// fill alone carries it. Same direction, one palette.
enum Palette {
    // Surfaces
    static let canvas       = Color(lightHex: 0xF2F2F2, darkHex: 0x000000)
    static let card         = Color(lightHex: 0xFDFDFD, darkHex: 0x252525)
    static let cardRaised   = Color(lightHex: 0xFFFFFF, darkHex: 0x2E2E2E)
    static let cardSunken   = Color(lightHex: 0xE4E4E4, darkHex: 0x1A1A1A)
    /// Hairlines are now the exception rather than the rule — cards separate by
    /// fill and shadow, not by border. This survives for dividers and for the
    /// few controls that genuinely need an edge.
    static let stroke       = Color(lightHex: 0xE4E4E4, darkHex: 0x2E2E2E)
    static let strokeStrong = Color(lightHex: 0xC9C9C9, darkHex: 0x3A3A3A)

    // Text
    static let textPrimary   = Color(lightHex: 0x000000, darkHex: 0xFDFDFD)
    static let textSecondary = Color(lightHex: 0x818181, darkHex: 0x8A8A8A)
    static let textTertiary  = Color(lightHex: 0xA8A8A8, darkHex: 0x6A6A6A)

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
    static var accentTheme: AccentTheme = .blue
    static var accent: Color { accentTheme.accent }
    static var accentSoft: Color { accentTheme.accentSoft }
    static let success     = Color(lightHex: 0x12855C, darkHex: 0x34C793)
    static let successSoft = Color(lightHex: 0xE2F1EB, darkHex: 0x11312A)
    static let danger      = Color(lightHex: 0xC8342F, darkHex: 0xF2645F)
    static let dangerSoft  = Color(lightHex: 0xF7E7E6, darkHex: 0x3A1B1C)

    /// Marked-by-the-student state: bookmarks, flags, banked freezes, a running
    /// timer. This is the role that used to be gold.
    ///
    /// It is **not** the accent, and that is load-bearing rather than taste.
    /// Aliasing the old gold onto the accent collapsed a dozen live
    /// conditionals that distinguish exactly these two things — the mock exam
    /// navigator's flagged against answered, a running timer against a stopped
    /// one, `MasteryBand`'s developing against proficient, a gold achievement
    /// against an ordinary one. Each would have rendered both branches in one
    /// colour: not a duller screen, a screen that stops telling the truth.
    ///
    /// Full text contrast is what makes it survive beside green, red, the
    /// accent and the greys without being a fifth hue.
    static var emphasis: Color { textPrimary }
    /// One neutral step below `cardSunken`, so a flagged cell and a blank cell
    /// are still two different things.
    static let emphasisSoft = Color(lightHex: 0xD6D6D6, darkHex: 0x333333)

    static let inactive    = Color(lightHex: 0xC9C9C9, darkHex: 0x3A3A3A)

    static let shadow = Color(lightHex: 0x000000, darkHex: 0x000000)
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

/// Area Inktrap throughout — one family, weight carrying the whole hierarchy.
///
/// This replaced a two-family system (Michroma display over Manrope text). The
/// reference design sets every level in one geometric grotesque and separates
/// heading from body by weight and size alone, and that turns out to be the
/// thing that makes it read as one surface rather than as a document with
/// titles on it. Area Inktrap is a nine-weight grotesque with `tnum`, so it can
/// carry both ends of the range that used to need two faces.
///
/// **The display ladder was re-derived from Area's own widths, not inherited
/// from Michroma's.** Michroma averaged 0.719 em per lowercase letter; Area
/// Black is 0.580 — 19% narrower — while the x-heights are within 0.7% of each
/// other (0.558 against 0.562). So apparent size is preserved at the same point
/// size and every level gained ~23% of width back, which is what pays for the
/// bigger ladder below. Measured against the strings that actually constrain
/// each level rather than chosen by eye:
///
/// - 36 largeTitle — the four shipped header states ("Start today", "Keep
///   going", "Nearly there", "Done today") hold one line on an iPhone 8's 339pt
///   at 134% Dynamic Type; the worst is "Nearly there" at 304.5pt. 40 would put
///   it at 338.4 against 339, which is not a margin.
/// - 18 tileTitle — "Mock Exams" is 114.9pt against a 138pt iPhone SE tile box.
///   Michroma needed 16pt to reach 133pt and was one long label from firing
///   `minimumScaleFactor` on half the garden.
///
/// Any future display face needs this ladder re-derived from its own width
/// again. Inheriting it is how the Michroma migration nearly shipped broken.
///
/// The cuts are distinct files with distinct PostScript names
/// (`AreaInktrap-Extralight`, `AreaInktrap-SemiBold`, …), which is the trap Manrope
/// sprang: its Google-served statics all reported `ManropeExtraLight-*`, and
/// `Font.custom` resolves by PostScript name, so every weight collapsed to one.
/// Verified distinct before adopting.
///
/// Everything goes through `Font.custom(_:size:relativeTo:)` rather than a
/// pre-scaled `UIFont`: a `UIFont` built with `UIFontMetrics` resolves once and
/// caches, so it silently stops responding to the reader's text-size setting.
/// `Font.custom` is resolved at render time and keeps Dynamic Type working.
///
/// **Licensing:** Area Inktrap is © Matthieu Salvaggio / Blaze Type, all rights
/// reserved, shipped under an Adobe Fonts EULA with `fsType = 4` (preview and
/// print embedding only). That does not cover embedding in a distributed app
/// binary. An App Store build needs an app licence from Blaze Type first.
enum AppType {
    /// The hero weight. 200, not the 900 this shipped with first.
    ///
    /// **This is a deliberate departure from the reference**, not a match to
    /// it: measured, the reference's title stem is 0.171 of its cap span and
    /// Area Black is 0.182, so Black *was* the closest cut. Thin headings are a
    /// taste decision taken on top of that, and the measurement is recorded so
    /// nobody re-derives it and "corrects" the weight back.
    ///
    /// Extralight rather than Thin or Hairline because **this family's thin end
    /// is compressed**: Hairline 0.052, Thin 0.054, Extralight 0.059 — a 14%
    /// spread, against 117% from Regular to Black. All three look alike, so the
    /// choice is really "the thin one or not", and 200 is the one of the three
    /// that survives dark mode and small sizes without the strokes breaking up.
    static let displayThin = "AreaInktrap-Extralight"
    /// Mid-weight headings — a section title still has to out-rank the body
    /// text under it, and body text is Regular.
    static let display  = "AreaInktrap-Medium"
    /// Figures. Numbers carry less redundancy than words, so they get more
    /// weight than the titles above them rather than less.
    static let displayBold = "AreaInktrap-Regular"
    /// Intro wordmark only — a monoline script whose letters can be written
    /// out along a pen path. Not a UI face; nothing else should set text in it.
    static let script   = "Sacramento-Regular"
    /// The intro's traced wordmark, and nothing else. Kept on Michroma
    /// deliberately: the letterform being drawn on the launch screen is the
    /// app's mark, so it does not move when the UI typeface does.
    static let wordmark = "Michroma-Regular"
    static let regular  = "AreaInktrap-Regular"
    static let medium   = "AreaInktrap-Medium"
    static let semibold = "AreaInktrap-SemiBold"
}

extension Font {
    // Display — Area Inktrap. Sizes are ~12% above the Michroma ladder they
    // replaced, paid for by Area being 19% narrower at the same x-height. See
    // the note on `AppType` before changing them; each one is pinned to a
    // measured string rather than chosen by eye.
    //
    // The two largest levels are Extralight and the two smallest are Medium.
    // A thin heading only reads as deliberate when it is *large* — at 18 or 20
    // Extralight is indistinguishable from the Regular body text beneath it,
    // which is a hierarchy that has stopped working rather than a light one.
    static let appLargeTitle = Font.custom(AppType.displayThin, size: 36, relativeTo: .largeTitle)
    static let appTitle      = Font.custom(AppType.displayThin, size: 24, relativeTo: .title2)

    /// Section titles inside screens. One family now carries every level, so
    /// the hierarchy is weight and size rather than a change of face — which is
    /// what lets a section heading sit 6pt above its own rows without reading
    /// as a different kind of object.
    static let appSectionTitle = Font.custom(AppType.display, size: 20, relativeTo: .title3)

    /// Titles inside a `ModeTile`. Smaller than a section title because a tile
    /// is not a section. 18 is comfortable where Michroma's 16 was not: "Mock
    /// Exams" is 114.9pt here against a 138pt iPhone SE tile box, where
    /// Michroma reached 133pt and left nothing for a longer label.
    static let appTileTitle = Font.custom(AppType.display, size: 18, relativeTo: .callout)

    // Text and UI — the same family at reading weights. Sizes are unchanged
    // from the Manrope ladder: Area Regular is 0.561 em per lowercase letter
    // against Manrope's 0.543 and 2% taller in the x-height, which is close
    // enough that nothing reflows.
    static let appHeadline    = Font.custom(AppType.semibold, size: 17, relativeTo: .headline)
    static let appBody        = Font.custom(AppType.regular,  size: 17, relativeTo: .body)
    static let appBodyMedium  = Font.custom(AppType.medium,   size: 17, relativeTo: .body)
    static let appCallout     = Font.custom(AppType.regular,  size: 16, relativeTo: .callout)
    static let appFootnote    = Font.custom(AppType.regular,  size: 13, relativeTo: .footnote)
    static let appCaption     = Font.custom(AppType.regular,  size: 12, relativeTo: .caption)
    static let appCaptionBold = Font.custom(AppType.semibold, size: 12, relativeTo: .caption)

    /// Question and scenario copy — the most-read text in the app.
    static let appQuestion = Font.custom(AppType.semibold, size: 20, relativeTo: .title3)

    /// A text weight at a fixed size, for labels inside fixed-height chrome
    /// (the tab bar, chart axes) where Dynamic Type growth would break the
    /// layout.
    static func appSans(_ size: CGFloat, weight: Font.Weight = .regular) -> Font {
        Font.custom(name(for: weight), fixedSize: size)
    }

    /// Counters, timers and scores. Fixed size on purpose — these sit inside
    /// progress rings and other fixed-diameter layouts. Area carries `tnum`, so
    /// `monospacedDigit()` stops digits jittering as they change.
    static func numeric(_ size: CGFloat, weight: Font.Weight = .bold) -> Font {
        Font.custom(name(for: weight), fixedSize: size).monospacedDigit()
    }

    /// The display weight at a fixed size, for the one figure that is display
    /// rather than content: the day's remaining count, which is the screen's
    /// title as much as it is a number.
    ///
    /// Fixed size for the same reason `numeric` is — it sits inside a
    /// fixed-diameter arc. Unlike the Michroma this replaced, Area Black ships
    /// `tnum`, so `monospacedDigit()` now genuinely holds the figure still as a
    /// counting animation rolls instead of merely being harmless. The 2.9pt of
    /// drift at 60pt that the arc's geometry had to tolerate is gone.
    static func appDisplay(_ size: CGFloat) -> Font {
        Font.custom(AppType.displayBold, fixedSize: size).monospacedDigit()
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
