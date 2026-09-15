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

enum MetalTone {
    /// Blue steel, off the accent.
    case steel
    /// Warm, off `Palette.emphasis`.
    case gold

    /// The ramp. Eight stops rather than three: the repeats are what sell it.
    var ramp: Gradient {
        switch self {
        case .steel:
            return Gradient(colors: [
                Color(lightHex: 0x2C3A57, darkHex: 0x0E1526),
                Color(lightHex: 0x8FA6CE, darkHex: 0x5E7CB8),
                Color(lightHex: 0xEDF2FB, darkHex: 0xCADCF7),
                Color(lightHex: 0x4A5E86, darkHex: 0x24344F),
                Color(lightHex: 0x1D2739, darkHex: 0x0A1020),
                Color(lightHex: 0x9FB4D8, darkHex: 0x6E8CC6),
                Color(lightHex: 0xDCE6F6, darkHex: 0xA8C0E8),
                Color(lightHex: 0x2C3A57, darkHex: 0x0E1526)
            ])
        case .gold:
            return Gradient(colors: [
                Color(lightHex: 0x5A4210, darkHex: 0x2A1E06),
                Color(lightHex: 0xD4AC58, darkHex: 0xB98F32),
                Color(lightHex: 0xFBF1D8, darkHex: 0xF6E3B4),
                Color(lightHex: 0x8A6A20, darkHex: 0x5C450F),
                Color(lightHex: 0x3F2E0A, darkHex: 0x1C1404),
                Color(lightHex: 0xC9A04C, darkHex: 0xA87F28),
                Color(lightHex: 0xF3E4C0, darkHex: 0xE8D094),
                Color(lightHex: 0x5A4210, darkHex: 0x2A1E06)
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

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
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
            Circle()
                .strokeBorder(
                    LinearGradient(colors: [.white.opacity(0.85), .clear, .black.opacity(0.45)],
                                   startPoint: .topLeading, endPoint: .bottomTrailing),
                    lineWidth: max(1, size * 0.045))

            // The specular. Small and well off-centre — a highlight in the
            // middle reads as a button, not a sphere.
            Circle()
                .fill(RadialGradient(colors: [.white.opacity(0.95), .white.opacity(0.06), .clear],
                                     center: .center, startRadius: 0, endRadius: size * 0.17))
                .frame(width: size * 0.44, height: size * 0.44)
                .offset(x: -size * 0.17, y: -size * 0.2)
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
    var tone: MetalTone

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var travel = false

    func body(content: Content) -> some View {
        content.overlay {
            GeometryReader { geo in
                let w = geo.size.width
                LinearGradient(
                    colors: [.clear,
                             .white.opacity(0.06),
                             .white.opacity(tone == .gold ? 0.26 : 0.2),
                             .white.opacity(0.06),
                             .clear],
                    startPoint: .leading, endPoint: .trailing)
                    .frame(width: w * 0.42)
                    .rotationEffect(.degrees(16))
                    .offset(x: travel ? w * 1.1 : -w * 0.6)
                    .animation(reduceMotion ? nil
                               : .easeInOut(duration: period * 0.42)
                                   .repeatForever(autoreverses: false)
                                   .delay(period * 0.58),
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
    func metalSheen(cornerRadius: CGFloat,
                    period: Double = 7,
                    tone: MetalTone = .steel) -> some View {
        modifier(MetalSheen(cornerRadius: cornerRadius, period: period, tone: tone))
    }

    /// A lit top edge and a dark foot.
    func metalRim(cornerRadius: CGFloat, strength: Double = 0.22) -> some View {
        modifier(MetalRim(cornerRadius: cornerRadius, strength: strength))
    }
}
