//
//  LiquidMetal.swift
//  LCVI DECA Study App
//
//  Polished metal, built from gradients.
//
//  **No shaders, and that is a constraint rather than a preference.** SwiftUI's
//  shader entry points — `colorEffect`, `layerEffect`, `ShaderLibrary` — are
//  iOS 17, and this app floors at 16.4; a hand-written `.metal` file needs
//  Xcode's Metal Toolchain component, which is absent on some installs and
//  fails the *build* rather than degrading. Everything here is gradients,
//  masks and transforms.
//
//  What actually makes a surface read as metal, in order of how much it
//  matters:
//
//  1. **Rapid value swings.** A metal ramp is not a smooth fade from dark to
//     light — it is dark, bright, dark, bright, several times over. That
//     alternation is the whole illusion; a two-stop gradient of the same
//     colours reads as plastic no matter how shiny the highlight.
//  2. **A hot specular.** One small, much brighter spot, off-centre.
//  3. **A lit rim.** Polished edges catch light the face does not.
//  4. **Motion that is rotation, not translation.** Metal's highlights sweep
//     *around* a form as it turns. This animates `.rotationEffect`, which Core
//     Animation runs on the GPU against a cached raster — the same reason the
//     ambient pools are affordable on an A11. Animating gradient *stops* would
//     re-render the gradient every frame and is the version that is expensive.
//
//  The tones are the app's own two colours, so the metal belongs to this
//  palette rather than being chrome dropped on top of it.
//

import SwiftUI

// MARK: - Tones

/// The metal ramps.
///
/// **Metal is the one thing that keeps highlights outside the five colours**,
/// and deliberately: it is a *material* rather than a colour. What makes a
/// surface read as polished is the specular — a hot near-white stop next to a
/// near-black one — and there is no version of that in five flat blues. The
/// hues in between are the palette's; only the extremes are not.
///
/// **`.gold` is gone.** It was the warm half of a pair that no longer exists,
/// and nothing referenced it — the gold on screen was `CardArtGold`, a
/// generated image, not this ramp.
///
/// **There are two tones, and the difference is the substrate rather than the
/// metal.** `.steel` is chrome: it swings light *and* dark around a mid-tone,
/// which is what a polished surface does and what makes `ClusterPlate`'s 48pt
/// disc read as an object — on a filled shape the dark stops are shading.
///
/// `.glyph` exists because that is exactly wrong on a thin stroke. The tab
/// bar's marks are ~2pt wide on a pill filled with `Palette.card`, and the
/// pill sits at one *end* of the value range — near-white in light, near-black
/// in dark — so half of a two-directional ramp always lands on the bar's own
/// value. Measured against that fill, `.steel`'s worst stops came out at
/// **1.01:1 in light and 1.05:1 in dark**: not shading, a hole. The selected
/// icon was visibly broken up.
///
/// So `.glyph` is one-directional — every stop lighter than the bar in dark,
/// every stop darker in light. Worst stop is now 5.92:1 and 5.32:1. It still
/// oscillates inside that band, with 2.67x and 2.87x between its dullest and
/// brightest stop, because under about 1.8x a ramp stops reading as a lit
/// surface and becomes a flat fill with extra steps.
///
/// **Pick by substrate, not by taste**: filled shape → `.steel`; stroke or
/// text on a known ground → `.glyph`, re-measured if that ground changes.
enum MetalTone {
    /// Blue steel, off the accent. For filled shapes.
    case steel
    /// One-directional, for thin strokes on `Palette.card`. See above.
    case glyph
    /// Struck metal, off `emphasis`. For coins.
    ///
    /// §5a deleted `MetalTone.gold` because nothing referenced it and the gold
    /// on screen was a generated image rather than a ramp. This is not that
    /// coming back: `emphasis` *is* the role gold used to hold — bookmarks,
    /// flags, banked freezes, a running timer — and a coin is the most literal
    /// member of that set there is. Rendering the role as metal is the carve-out
    /// §5a already grants, since metal is a material rather than a sixth colour.
    ///
    /// Identical in both schemes, like `emphasis` itself. A coin is an object,
    /// not a surface: it should look like the same metal whichever ground it
    /// is lying on.
    case coin

    /// The ramp. Eight stops rather than three: the repeats are what sell it.
    var ramp: Gradient {
        switch self {
        case .steel:
            return Gradient(colors: [
                Color(lightHex: 0x0F2138, darkHex: 0x061019),
                Color(lightHex: 0x7FA8CF, darkHex: 0x3F72A8),
                Color(lightHex: 0xEAF3FB, darkHex: 0xBFDBF2),
                Color(lightHex: 0x2A5482, darkHex: 0x113050),
                Color(lightHex: 0x0A1726, darkHex: 0x030A12),
                Color(lightHex: 0x8FB6D8, darkHex: 0x4E85BC),
                Color(lightHex: 0xD6E7F7, darkHex: 0x9CC3E6),
                Color(lightHex: 0x0F2138, darkHex: 0x061019)
            ])
        case .glyph:
            return Gradient(colors: [
                Color(lightHex: 0x14537F, darkHex: 0x4C8FCB),
                Color(lightHex: 0x0A2B4A, darkHex: 0xBCD9F1),
                Color(lightHex: 0x061A2E, darkHex: 0xDFECF7),
                Color(lightHex: 0x1B5FA0, darkHex: 0x5E9ED5),
                Color(lightHex: 0x14537F, darkHex: 0x4C8FCB),
                Color(lightHex: 0x0B2F52, darkHex: 0xA6CCEC),
                Color(lightHex: 0x061A2E, darkHex: 0xDFECF7),
                Color(lightHex: 0x14537F, darkHex: 0x4C8FCB)
            ])
        case .coin:
            // Two dark troughs and two bright crests around `emphasis`, so a
            // single disc carries a full turn of the light rather than one
            // gradient across it. The crests stop short of white — a coin that
            // reaches paper white at its brightest reads as plastic.
            return Gradient(colors: [
                Color(lightHex: 0x0E2743, darkHex: 0x0E2743),
                Color(lightHex: 0x3C86CE, darkHex: 0x3C86CE),
                Color(lightHex: 0xCFE4F7, darkHex: 0xCFE4F7),
                Color(lightHex: 0x1E5691, darkHex: 0x1E5691),
                Color(lightHex: 0x0A1C2F, darkHex: 0x0A1C2F),
                Color(lightHex: 0x4A93D8, darkHex: 0x4A93D8),
                Color(lightHex: 0xBBD8F2, darkHex: 0xBBD8F2),
                Color(lightHex: 0x0E2743, darkHex: 0x0E2743)
            ])
        }
    }
}

// MARK: - Orb

/// A bead of liquid metal.
///
/// Four layers: the turning ramp, a rim that is lit at the top and dark at the
/// foot, a hot specular, and a soft contact shadow underneath. Only the first
/// moves, and it moves by rotating.
struct MetalOrb: View {
    var tone: MetalTone = .steel
    var size: CGFloat = 38
    /// One full turn. Slow — metal that spins reads as a loading spinner.
    var period: Double = 11

    @Environment(\.glassReduceMotion) private var reduceMotion
    @State private var turning = false

    var body: some View {
        ZStack {
            Circle()
                .fill(AngularGradient(gradient: tone.ramp, center: .center))
                .rotationEffect(.degrees(turning ? 360 : 0))
                .animation(reduceMotion ? nil
                           : .linear(duration: period).repeatForever(autoreverses: false),
                           value: turning)

            // A polished edge: bright where the light is, dark opposite.
            // Top-right, per §5a. This and the specular below were both lit
            // from the top-*left* — corrected with `ClusterPlate`'s, which had
            // inherited it. Nothing calls `MetalOrb` today, but a dormant
            // component comes back carrying whatever it was left with.
            Circle()
                .strokeBorder(
                    LinearGradient(colors: [.white.opacity(0.85), .clear, .black.opacity(0.45)],
                                   startPoint: .topTrailing, endPoint: .bottomLeading),
                    lineWidth: max(1, size * 0.045))

            // The specular. Small and well off-centre — a highlight in the
            // middle reads as a button, not a sphere.
            Circle()
                .fill(RadialGradient(colors: [.white.opacity(0.95), .white.opacity(0.06), .clear],
                                     center: .center, startRadius: 0, endRadius: size * 0.17))
                .frame(width: size * 0.44, height: size * 0.44)
                .offset(x: size * 0.17, y: -size * 0.2)
                .blendMode(.screen)
        }
        .frame(width: size, height: size)
        .clipShape(Circle())
        .shadow(color: .black.opacity(0.4), radius: size * 0.12, y: size * 0.06)
        .onAppear { turning = true }
        .accessibilityHidden(true)
    }
}

// MARK: - Sheen

/// A band of light crossing a surface, on a long loop with a rest between
/// passes.
///
/// Distinct from `shimmering(_:)`, which exists to say *work is happening* and
/// runs while it does. This says the surface is polished, so it is slower, it
/// pauses, and it never implies progress.
struct MetalSheen: ViewModifier {
    var cornerRadius: CGFloat
    var period: Double

    @Environment(\.glassReduceMotion) private var reduceMotion
    @State private var travel = false

    /// The fraction of the cycle the glint is actually on screen. The rest is
    /// the dwell, and it is bought by travelling far past the clip rather than
    /// by delaying the animation.
    ///
    /// The old version claimed a rest it never took. `.delay()` composed onto
    /// `.repeatForever()` defers the *first* iteration only, so every pass
    /// after it ran back to back — and the band was 0.42w wide travelling
    /// 1.7w, so it was on screen for almost all of that. A glint that never
    /// leaves is a glow.
    private let dutyCycle: CGFloat = 0.13

    func body(content: Content) -> some View {
        content.overlay {
            GeometryReader { geo in
                let w = geo.size.width
                let h = geo.size.height
                // How far the centre travels while any part of the glint is
                // still inside the clip. Everything beyond this is dwell.
                let crossing = w * 1.7
                let total = crossing / dutyCycle

                // Widths picked by rendering three pairs on a real 300×52
                // button: at 0.13 the core reads as a scratch, at 0.22 it
                // washes out into a smudge and stops being a specular at all.
                ZStack {
                    glint(width: w * 0.44, height: h * 1.5, peak: 0.11)
                    glint(width: w * 0.17, height: h * 1.5, peak: 0.26)
                }
                .frame(width: w, height: h)
                .offset(x: travel ? total / 2 : -total / 2)
                .animation(reduceMotion ? nil
                           : .linear(duration: period).repeatForever(autoreverses: false),
                           value: travel)
                .allowsHitTesting(false)
            }
            // Clipped, or the band parks itself alongside the view as a stray
            // rectangle once it has travelled past — the same trap §8.14
            // records for the original shine sweep.
            .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .blendMode(.plusLighter)
        }
        .onAppear { travel = true }
    }

    /// One lens of light.
    ///
    /// **The fix is the vertical mask, and it is the whole fix.** The previous
    /// band faded left and right and was the full height of the button with
    /// square ends, so rotating it put two hard diagonal edges on screen and
    /// swept them across — which is exactly what it looked like. Light does not
    /// have edges. Fading on all four sides turns the band into a lens, and a
    /// lens reads as a highlight.
    ///
    /// Brightest a little above centre rather than in the middle, because the
    /// surface is a capsule lit from the top — `MetalRim` runs its highlight
    /// `.top` to `.bottom` on the same button, and a specular that peaks below
    /// the rim's highlight reads as two light sources.
    ///
    /// Two of these are stacked: a narrow hot core inside a wide dim halo.
    /// One alone is either a hard streak or a vague smudge; polished metal
    /// shows both at once.
    private func glint(width: CGFloat, height: CGFloat, peak: Double) -> some View {
        LinearGradient(
            colors: [.clear,
                     .white.opacity(peak * 0.18),
                     .white.opacity(peak),
                     .white.opacity(peak * 0.18),
                     .clear],
            startPoint: .leading, endPoint: .trailing)
            .frame(width: width, height: height)
            .mask {
                LinearGradient(stops: [
                    .init(color: .clear, location: 0),
                    .init(color: .white.opacity(0.7), location: 0.2),
                    .init(color: .white, location: 0.45),
                    .init(color: .white.opacity(0.45), location: 0.75),
                    .init(color: .clear, location: 1)
                ], startPoint: .top, endPoint: .bottom)
            }
            .rotationEffect(.degrees(18))
    }
}

/// `metalSheen`, but only when `active`.
///
/// A `ViewModifier` rather than an `if` at the call site: an `if` in a view
/// builder produces two different views, so toggling prominence would tear the
/// button's identity and restart its animations. This keeps one view and
/// changes what is layered over it.
struct ConditionalSheen: ViewModifier {
    var active: Bool
    var cornerRadius: CGFloat
    var period: Double

    @ViewBuilder
    func body(content: Content) -> some View {
        if active {
            content.metalSheen(cornerRadius: cornerRadius, period: period)
        } else {
            content
        }
    }
}

// MARK: - Rim

/// A lit edge. Static — an edge highlight that moves reads as a glow, and this
/// is meant to read as machining.
struct MetalRim: ViewModifier {
    var cornerRadius: CGFloat
    var strength: Double

    func body(content: Content) -> some View {
        content.overlay {
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .strokeBorder(
                    LinearGradient(colors: [.white.opacity(strength),
                                            .white.opacity(strength * 0.16),
                                            .clear,
                                            .black.opacity(strength * 0.5)],
                                   startPoint: .top, endPoint: .bottom),
                    lineWidth: 1)
                .allowsHitTesting(false)
        }
    }
}

extension View {
    /// A slow polished sweep. For surfaces that should feel machined.
    /// A slow polished sweep. For surfaces that should feel machined.
    ///
    /// No `tone`: the parameter existed because gold swept brighter than steel,
    /// and §5a deleted gold. It had been dead ever since — declared, passed,
    /// and never read inside the modifier.
    func metalSheen(cornerRadius: CGFloat, period: Double = 7) -> some View {
        modifier(MetalSheen(cornerRadius: cornerRadius, period: period))
    }

    /// A lit top edge and a dark foot.
    func metalRim(cornerRadius: CGFloat, strength: Double = 0.22) -> some View {
        modifier(MetalRim(cornerRadius: cornerRadius, strength: strength))
    }
}
