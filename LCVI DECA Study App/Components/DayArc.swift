//
//  DayArc.swift
//  LCVI DECA Study App
//
//  The day as one smooth semicircle, with the figure sitting in its well.
//
//  Half a ring, because the bottom half was holding nothing and the well the
//  top half leaves is where the number goes — so the shape and the figure read
//  as one object rather than as a chart with a caption under it.
//
//  One arc, not one per goal and not one per question. It was cut into a
//  segment per item before this, and segments answered "how much is one
//  question worth", which a smooth sweep cannot. That is a real thing to give
//  up; what it buys is a shape that reads as a single object at a glance
//  instead of a row of ticks. Both goals feed the same sweep, so the arc is
//  the day rather than a stacked chart of two jobs — the cards underneath are
//  where the split is stated, and the figure's tint says which goal is still
//  counting down.
//
//  **The band is glass, at half strength, over a light bloom.** Four passes
//  rather than one flat stroke: a blurred copy underneath for the glow, a
//  translucent body, the light it gathers toward the top-right, and a thin lit
//  edge riding its outer third. There is no shader in any of it — the Metal
//  toolchain is absent on this install, so a `.metal` file is a build failure
//  rather than a degraded feature, and iOS 16.4 rules out `colorEffect` too.
//  It is four strokes and one blur, which is what an iPhone 8 can afford.
//
//  Half strength is measured rather than chosen. Translucency is the whole
//  trick and it is also the one thing this dial cannot spend, because the fill
//  sits on the track and every point of alpha pulls the two together. See
//  `bodyOpacity` for the figures.
//

import SwiftUI

struct DayArc: View {
    /// How far through the whole day's work, 0...1.
    let progress: Double
    let tint: Color

    var diameter: CGFloat = 290
    var lineWidth: CGFloat = 16
    var track: Color = Palette.cardSunken

    /// How much of the glass treatment to apply, 0...1. Translucency, the
    /// light gathered toward the top-right and the lit outer edge all scale
    /// off this one number. Half by default, and that is a measurement rather
    /// than a midpoint — see `bodyOpacity`.
    var glass: Double = 0.5

    /// The bloom outside the band. Light on purpose: a dial that glows hard
    /// reads as a notification rather than as a figure.
    var glow: Double = 0.35

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    /// A `Circle` path is parameterised from three o'clock and runs clockwise,
    /// so the top half — nine o'clock over twelve to three — is the second half
    /// of the trim range, and needs no rotation to start on the left.
    private static let start: CGFloat = 0.5
    private static let sweep: CGFloat = 0.5

    private var filled: CGFloat { CGFloat(min(1, max(0, progress))) }
    private var span: CGFloat { Self.sweep * filled }

    /// Glass is translucency, and translucency is contrast this dial cannot
    /// spend freely. The fill is drawn *over* the track, so every point of
    /// alpha pulls it toward the track colour and flattens the one read the
    /// shape exists for: where the fill ends.
    ///
    /// Measured across all three tints the arc can take. At 0.85 the worst
    /// pair — `emphasis` in dark — reads 2.08 against the track, against 2.37
    /// opaque and the ~1.3 where two blocks of one hue stop separating.
    /// `glass: 1` would mean 0.70 and 1.86, which is where it starts to cost
    /// something real. Half is therefore the default rather than full.
    ///
    /// Reduce Transparency turns it off outright. Someone who has asked the
    /// system for opaque surfaces should not have to find a translucent one in
    /// a progress dial.
    private var bodyOpacity: Double {
        reduceTransparency ? 1 : 1 - 0.3 * glass
    }

    var body: some View {
        ZStack {
            glowLayer

            arc(to: Self.sweep)
                .stroke(track, style: stroke)

            // A zero-length trim with a round cap still paints a dot, which
            // would leave a bead of colour sitting on an untouched day.
            if filled > 0 { glassFill }
        }
        .frame(width: diameter, height: diameter)
        // Only the top half carries ink, so the bottom half is cropped out of
        // the layout rather than reserved. The round caps do reach half a line
        // width below the horizontal diameter, which is why this crops to the
        // radius rather than clipping — a clip would shear them flat, and it
        // would cut the glow off square along the same edge.
        .frame(height: diameter / 2, alignment: .top)
    }

    /// Under the track rather than over it, so the band covers its own middle
    /// and only the bleed shows. A glow drawn on top is a haze sitting on the
    /// colour; drawn underneath it is light coming off it.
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

    /// Three passes over the same band: a translucent body, the light it
    /// collects, and the edge that catches it.
    ///
    /// The light runs top-right to bottom-left because that is where every
    /// other lit surface in the app takes it from — `MetalTone`'s specular and
    /// `CardArt`'s gradient share that corner, and a dial lit from somewhere
    /// else reads as a different material sitting on the same screen.
    private var glassFill: some View {
        ZStack {
            arc(to: span)
                .stroke(tint.opacity(bodyOpacity), style: stroke)

            arc(to: span)
                .stroke(LinearGradient(colors: [.white.opacity(0.45 * glass),
                                                .clear,
                                                .black.opacity(0.22 * glass)],
                                       startPoint: .topTrailing,
                                       endPoint: .bottomLeading),
                        style: stroke)

            // A thin bright band riding the outer third of the stroke. This is
            // the pass that makes it glass rather than a flat ribbon — paint
            // has no lit edge. Inset a quarter of the line width and struck at
            // a quarter, so it lands inside the band rather than beside it,
            // which is the same arithmetic §8.18 records for a tip highlight.
            arc(to: span, inset: lineWidth * 0.25)
                .stroke(Color.white.opacity(0.40 * glass),
                        style: StrokeStyle(lineWidth: lineWidth * 0.26, lineCap: .round))
        }
        .animation(reduceMotion ? nil : Motion.gentle, value: filled)
    }

    private var stroke: StrokeStyle {
        StrokeStyle(lineWidth: lineWidth, lineCap: .round)
    }

    /// Inset by half the line width before trimming. `.stroke` centres the line
    /// on the path (§8.18), so an uninset circle paints half a line width of
    /// arc above its own frame and into whatever sits over it. The `inset`
    /// override is for the edge highlight, which rides shallower on purpose.
    private func arc(to length: CGFloat, inset: CGFloat? = nil) -> some Shape {
        Circle().inset(by: inset ?? lineWidth / 2)
            .trim(from: Self.start, to: Self.start + length)
    }
}
