//
//  DayArc.swift
//  LCVI DECA Study App
//
//  A semicircular daily-progress dial. Layered SwiftUI strokes create the
//  glass effect without Metal or APIs above the iOS 16.4 deployment target.
//

import SwiftUI

struct DayArc: View {
    /// How far through the whole day's work, 0...1.
    let progress: Double
    let tint: Color

    var diameter: CGFloat = 290
    var lineWidth: CGFloat = 16
    var track: Color = Palette.dialTrack

    /// Strength of the glass treatment, from 0 to 1.
    var glass: Double = 0.5

    /// Strength of the bloom outside the band.
    var glow: Double = 0.35

    /// One frame of the completion effect, or `nil` for an ordinary sweep.
    var reform: Reform? = nil

    @Environment(\.glassReduceMotion) private var reduceMotion
    @Environment(\.glassReduceTransparency) private var reduceTransparency

    /// A `Circle` path is parameterised from three o'clock and runs clockwise,
    /// so the top half (nine o'clock over twelve to three) is the second half
    /// of the trim range, and needs no rotation to start on the left.
    private static let start: CGFloat = 0.5
    private static let sweep: CGFloat = 0.5

    private var filled: CGFloat { CGFloat(min(1, max(0, progress))) }
    private var span: CGFloat { Self.sweep * filled }

    /// Keeps the fill distinct from the track. Reduce Transparency makes it opaque.
    private var bodyOpacity: Double {
        reduceTransparency ? 1 : 1 - 0.3 * glass
    }

    var body: some View {
        ZStack {
            glowLayer

            trackChannel

            // A zero-length trim with a round cap still paints a dot, which
            // would leave a bead of colour sitting on an untouched day.
            if filled > 0 { glassFill }

            if let reform, reform.count > 0 { particles(reform) }
        }
        .frame(width: diameter, height: diameter)
        // Reserve only the painted top half without clipping the round caps.
        .frame(height: diameter / 2, alignment: .top)
    }

    /// A solid track carries contrast; a light material overlay adds texture.
    /// Reduce Transparency removes the material layer.
    private var trackChannel: some View {
        ZStack {
            arc(to: Self.sweep)
                .stroke(track, style: stroke)

            if !reduceTransparency {
                arc(to: Self.sweep)
                    .stroke(.ultraThinMaterial, style: stroke)
                    .opacity(0.35)
            }
        }
    }

    /// Drawn below the track so only the outer bloom remains visible.
    @ViewBuilder
    private var glowLayer: some View {
        if filled > 0, glow > 0, !reduceTransparency {
            arc(to: span)
                .stroke(tint.opacity(0.55 * glow),
                        style: StrokeStyle(lineWidth: lineWidth * 1.5, lineCap: .round))
                .blur(radius: lineWidth * 0.55)
                .animation(reduceMotion ? nil : Motion.gentle, value: filled)
        }
    }

    /// Layered strokes form a glass-rod cross-section with a top-right light source.
    private var glassFill: some View {
        ZStack {
            arc(to: span)
                .stroke(tint.opacity(bodyOpacity), style: stroke)

            // The light gathered along the arc, across the whole band.
            arc(to: span)
                .stroke(LinearGradient(colors: [.white.opacity(0.45 * glass),
                                                .clear,
                                                .black.opacity(0.22 * glass)],
                                       startPoint: .topTrailing,
                                       endPoint: .bottomLeading),
                        style: stroke)

            // Darkens the centre of the rod.
            arc(to: span, inset: lineWidth * 0.50)
                .stroke(Color.black.opacity(0.28 * glass),
                        style: StrokeStyle(lineWidth: lineWidth * 0.62, lineCap: .round))

            // Separates the bright rim from the body.
            arc(to: span, inset: lineWidth * 0.30)
                .stroke(specular(.black, 0.16),
                        style: StrokeStyle(lineWidth: lineWidth * 0.16, lineCap: .round))

            // Bright near edge.
            arc(to: span, inset: lineWidth * 0.11)
                .stroke(specular(.white, 0.74),
                        style: StrokeStyle(lineWidth: lineWidth * 0.17, lineCap: .round))

            // Dimmer far edge.
            arc(to: span, inset: lineWidth * 0.90)
                .stroke(specular(.white, 0.32),
                        style: StrokeStyle(lineWidth: lineWidth * 0.18, lineCap: .round))
        }
        .animation(reduceMotion ? nil : Motion.gentle, value: filled)
    }

    /// Fades rim light toward the bottom-left.
    private func specular(_ ink: Color, _ alpha: Double) -> LinearGradient {
        LinearGradient(colors: [ink.opacity(alpha * glass),
                                ink.opacity(alpha * glass * 0.30)],
                       startPoint: .topTrailing,
                       endPoint: .bottomLeading)
    }

    // MARK: - Reform

    /// State for the pixel effect that settles completed work into the arc.
    struct Reform: Equatable {
        /// The span the pixels cover, as progress values. `to` is what grows.
        var from: Double
        var to: Double
        /// 0 sits them on the band's centreline, 1 is fully scattered off it.
        var scatter: Double
        /// How solid they are.
        var opacity: Double
        /// Zero disables the field; otherwise `ReformField` derives density.
        var count: Int
    }

    /// Radius of the band's centreline.
    private var centreRadius: CGFloat { diameter / 2 - lineWidth / 2 }

    private func particles(_ r: Reform) -> some View {
        ReformField(from: r.from, to: r.to, scatter: r.scatter, opacity: r.opacity,
                    radius: centreRadius, band: lineWidth,
                    start: Double(Self.start), sweep: Double(Self.sweep), tint: tint)
            .allowsHitTesting(false)
    }

    private var stroke: StrokeStyle {
        StrokeStyle(lineWidth: lineWidth, lineCap: .round)
    }

    /// Insets by half the line width so the stroke stays inside its frame.
    private func arc(to length: CGFloat, inset: CGFloat? = nil) -> some Shape {
        Circle().inset(by: inset ?? lineWidth / 2)
            .trim(from: Self.start, to: Self.start + length)
    }
}

// MARK: - The field

/// Transient pixel field drawn in one `Canvas`. Dots use fixed arc-length
/// spacing so existing dots do not shift as the completed span grows.
private struct ReformField: View, Animatable {
    var from: Double
    var to: Double
    var scatter: Double
    var opacity: Double

    let radius: CGFloat
    let band: CGFloat
    let start: Double
    let sweep: Double
    let tint: Color

    /// Text ink gives particles enough contrast in both colour schemes.
    private var ink: Color { Palette.textPrimary }

    /// Measured off the reference: a 47% dot on this pitch, four rows of it
    /// spanning 16pt of the 17pt band.
    private static let pitch: CGFloat = 4.6
    private static let rows = 4
    private static let dot: CGFloat = 4.6 * 0.47
    /// A halo on roughly one dot in forty, which is the reference's 2%.
    private static let glowCut = 0.975

    var animatableData: AnimatablePair<AnimatablePair<Double, Double>,
                                       AnimatablePair<Double, Double>> {
        get { .init(.init(from, to), .init(scatter, opacity)) }
        set {
            from = newValue.first.first
            to = newValue.first.second
            scatter = newValue.second.first
            opacity = newValue.second.second
        }
    }

    var body: some View {
        Canvas(opaque: false, rendersAsynchronously: false) { ctx, size in
            guard opacity > 0.001 else { return }
            let cx = size.width / 2, cy = size.height / 2
            let arcLength = CGFloat(abs(to - from)) * CGFloat(sweep) * 2 * .pi * radius
            // Capped, because a zero-to-done day is a half circle and the cap is
            // what keeps the worst case affordable rather than the common one.
            let cols = min(72, max(2, Int(arcLength / Self.pitch)))

            for col in 0..<cols {
                // Pinned in arc length: `col` steps a fixed distance along the
                // band, so a dot does not move when the span grows past it.
                let alongArc = CGFloat(col) * Self.pitch
                let p = from + Double(alongArc / max(arcLength, 0.001)) * (to - from)
                let angle = 2 * .pi * (start + sweep * p)
                let ux = cos(angle), uy = sin(angle)
                let tx = -sin(angle), ty = cos(angle)

                for row in 0..<Self.rows {
                    let id = col &* Self.rows &+ row
                    let lane = (CGFloat(row) - CGFloat(Self.rows - 1) / 2) * Self.pitch
                    let out = (CGFloat(jitter(id, 1.7)) - 0.5) * band * 2.6 * CGFloat(scatter)
                    let side = (CGFloat(jitter(id, 4.1)) - 0.5) * band * 2.0 * CGFloat(scatter)
                    let rr = radius + lane + out

                    let x = cx + rr * CGFloat(ux) + side * CGFloat(tx)
                    let y = cy + rr * CGFloat(uy) + side * CGFloat(ty)

                    // Most of them dim and a few bright; the reference's core
                    // colour averages well under its brightest, and the ramp
                    // below is set so the composite lands on its figures.
                    let bright = jitter(id, 7.3)
                    let a = bright > Self.glowCut ? opacity
                                                  : opacity * (0.30 + 0.55 * bright)

                    if bright > Self.glowCut {
                        // No blur in a `Canvas`, so the halo is two rings under
                        // the core. Cheap, and at 2% of the dots it is rare
                        // enough to read as a sparkle rather than as a glow pass.
                        for (mult, fade) in [(3.4 as CGFloat, 0.10), (2.0, 0.22)] {
                            let d = Self.dot * mult
                            ctx.fill(Path(ellipseIn: CGRect(x: x - d / 2, y: y - d / 2,
                                                            width: d, height: d)),
                                     with: .color(ink.opacity(opacity * fade)))
                        }
                    }

                    let d = Self.dot * (bright > Self.glowCut ? 1.35 : 1)
                    ctx.fill(Path(ellipseIn: CGRect(x: x - d / 2, y: y - d / 2,
                                                    width: d, height: d)),
                             with: .color(ink.opacity(a)))
                }
            }
        }
    }

    /// Deterministic 0...1 jitter from an index.
    private func jitter(_ i: Int, _ salt: Double) -> Double {
        let v = sin(Double(i) * 127.1 + salt) * 43758.5453
        return v - v.rounded(.down)
    }
}
