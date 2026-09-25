//
//  LiquidMetal.swift
//  LCVI DECA Study App
//
//  Polished metal built from gradients, masks, and transforms for iOS 16.4.
//  Rotating cached layers is cheaper than animating gradient stops.
//

import SwiftUI

// MARK: - Tones

/// Metal ramps selected by substrate. Use `steel` for filled shapes, `glyph`
/// for thin marks on cards, and `coin` for struck-metal objects.
enum MetalTone {
    /// Blue steel, off the accent. For filled shapes.
    case steel
    /// One-directional ramp for thin strokes on `Palette.card`.
    case glyph
    /// Struck metal based on `emphasis`, identical in both colour schemes.
    case coin

    /// Eight-stop ramp with repeated light and dark values.
    var ramp: Gradient {
        switch self {
        case .steel:
            return Gradient(colors: [
                Color(lightHex: themed(0x0F2138), darkHex: themed(0x061019)),
                Color(lightHex: themed(0x7FA8CF), darkHex: themed(0x3F72A8)),
                Color(lightHex: themed(0xEAF3FB), darkHex: themed(0xBFDBF2)),
                Color(lightHex: themed(0x2A5482), darkHex: themed(0x113050)),
                Color(lightHex: themed(0x0A1726), darkHex: themed(0x030A12)),
                Color(lightHex: themed(0x8FB6D8), darkHex: themed(0x4E85BC)),
                Color(lightHex: themed(0xD6E7F7), darkHex: themed(0x9CC3E6)),
                Color(lightHex: themed(0x0F2138), darkHex: themed(0x061019))
            ])
        case .glyph:
            return Gradient(colors: [
                Color(lightHex: themed(0x14537F), darkHex: themed(0x4C8FCB)),
                Color(lightHex: themed(0x0A2B4A), darkHex: themed(0xBCD9F1)),
                Color(lightHex: themed(0x061A2E), darkHex: themed(0xDFECF7)),
                Color(lightHex: themed(0x1B5FA0), darkHex: themed(0x5E9ED5)),
                Color(lightHex: themed(0x14537F), darkHex: themed(0x4C8FCB)),
                Color(lightHex: themed(0x0B2F52), darkHex: themed(0xA6CCEC)),
                Color(lightHex: themed(0x061A2E), darkHex: themed(0xDFECF7)),
                Color(lightHex: themed(0x14537F), darkHex: themed(0x4C8FCB))
            ])
        case .coin:
            // Two dark troughs and two bright crests around `emphasis`, so a
            // single disc carries a full turn of the light rather than one
            // gradient across it. The crests stop short of white; a coin that
            // reaches paper white at its brightest reads as plastic.
            return Gradient(colors: [
                Color(lightHex: themedQuiet(0x0E2743), darkHex: themedQuiet(0x0E2743)),
                Color(lightHex: themedQuiet(0x3C86CE), darkHex: themedQuiet(0x3C86CE)),
                Color(lightHex: themedQuiet(0xCFE4F7), darkHex: themedQuiet(0xCFE4F7)),
                Color(lightHex: themedQuiet(0x1E5691), darkHex: themedQuiet(0x1E5691)),
                Color(lightHex: themedQuiet(0x0A1C2F), darkHex: themedQuiet(0x0A1C2F)),
                Color(lightHex: themedQuiet(0x4A93D8), darkHex: themedQuiet(0x4A93D8)),
                Color(lightHex: themedQuiet(0xBBD8F2), darkHex: themedQuiet(0xBBD8F2)),
                Color(lightHex: themedQuiet(0x0E2743), darkHex: themedQuiet(0x0E2743))
            ])
        }
    }
}

// MARK: - Orb

/// Metal bead made from a rotating ramp, rim, specular, and contact shadow.
struct MetalOrb: View {
    var tone: MetalTone = .steel
    var size: CGFloat = 38
    /// One full turn. Slow; metal that spins reads as a loading spinner.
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

            // Polished edge lit from the shared top-right light source.
            Circle()
                .strokeBorder(
                    LinearGradient(colors: [.white.opacity(0.85), .clear, .black.opacity(0.45)],
                                   startPoint: .topTrailing, endPoint: .bottomLeading),
                    lineWidth: max(1, size * 0.045))

            // The specular. Small and well off-centre; a highlight in the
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

// MARK: - Rotating border

/// A slowly turning metal band on a shape's own edge — `ClusterPlate`'s bezel,
/// for something that is not a circle.
///
/// **It straddles the edge rather than sitting inside it, and that is the whole
/// design.** §5a measured what a 16:1 ramp does on a single ground: `.steel` on
/// the tab bar's marks came out at 1.01 against the pill, so the glyph had holes
/// in it, and cycling in and out is worse than being uniformly dim because the
/// eye keeps re-finding it. The same band on a filled button measures **1.16 in
/// light and 1.19 in dark** at its worst stop — three of eight stops under 1.6.
///
/// No ramp placement fixes that, because the ramp spans more of the range than
/// any one ground can contrast with. What fixes it is *two* grounds: a button's
/// fill and the canvas sit **17.48:1 apart** in both schemes, so a band drawn on
/// the boundary between them is always read against one side or the other.
/// Measured across all eight stops, the worst point of a full turn goes to
/// **6.50 in light and 4.18 in dark**.
///
/// The negative padding is what places it there: it grows the border's own frame
/// by half the line width on every side, so `strokeBorder` — which stays inside
/// its frame and therefore never gets clipped — lands centred on the shape's
/// edge. As an overlay it costs no layout.
struct RotatingMetalBorder<S: InsettableShape>: View {
    var shape: S
    var tone: MetalTone = .steel
    var lineWidth: CGFloat = 5
    /// One full turn. Slower than `ClusterPlate`'s 14s, because this band is
    /// long and a mark travelling along it reads faster than the same mark
    /// going round a 48pt disc.
    var period: Double = 18

    @Environment(\.glassReduceMotion) private var reduceMotion
    @State private var turning = false

    var body: some View {
        GeometryReader { geo in
            // Square, and at least the shape's diagonal: a rotated frame has to
            // still cover the shape's circumcircle, and a square of the diagonal
            // is the smallest one that does at every angle.
            let span = hypot(geo.size.width, geo.size.height)
            AngularGradient(gradient: tone.ramp, center: .center)
                .frame(width: span, height: span)
                .rotationEffect(.degrees(turning ? 360 : 0))
                .animation(reduceMotion ? nil
                           : .linear(duration: period).repeatForever(autoreverses: false),
                           value: turning)
                .position(x: geo.size.width / 2, y: geo.size.height / 2)
        }
        .mask { shape.strokeBorder(lineWidth: lineWidth) }
        // No lit edge. It carried the 1pt white-to-black rim every other metal
        // object in the app has, and on this band it read as a thin outline
        // drawn round the metal rather than as part of it; removed on request.
        // The turning ramp is the metal on its own.
        .padding(-lineWidth / 2)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .onAppear { turning = true }
    }
}

// MARK: - Sheen

/// A slow decorative glint with a pause between passes.
struct MetalSheen: ViewModifier {
    var cornerRadius: CGFloat
    var period: Double

    @Environment(\.glassReduceMotion) private var reduceMotion
    @State private var travel = false

    /// Share of each cycle when the glint crosses the clipped surface.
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
            // Clip the moving band after it passes the view.
            .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .blendMode(.plusLighter)
        }
        .onAppear { travel = true }
    }

    /// Four-sided fade used for both the broad halo and narrow highlight.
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

/// Applies `metalSheen` without changing the caller's view identity.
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

/// A lit edge. Static; an edge highlight that moves reads as a glow, and this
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
    ///
    /// The old `tone` parameter was removed because it was no longer read.
    func metalSheen(cornerRadius: CGFloat, period: Double = 7) -> some View {
        modifier(MetalSheen(cornerRadius: cornerRadius, period: period))
    }

    /// A lit top edge and a dark foot.
    func metalRim(cornerRadius: CGFloat, strength: Double = 0.22) -> some View {
        modifier(MetalRim(cornerRadius: cornerRadius, strength: strength))
    }
}
