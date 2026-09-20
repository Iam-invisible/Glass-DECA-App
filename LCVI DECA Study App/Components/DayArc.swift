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
//  **The band is glass, at half strength, over a light bloom.** Six passes
//  rather than one flat stroke: a blurred copy underneath for the glow, a
//  translucent body, the light it gathers toward the top-right, a dark core
//  where you are looking through the material, and a lit rim on each of the
//  two surfaces. There is no shader in any of it — the Metal toolchain is
//  absent on this install, so a `.metal` file is a build failure rather than a
//  degraded feature, and iOS 16.4 rules out `colorEffect` too. Six strokes and
//  one blur, which is what an iPhone 8 can afford.
//
//  **This is not Apple's Liquid Glass and deliberately is not.** That material
//  is `glassEffect(_:in:)`, which is iOS 26 against this app's 16.4 floor, and
//  the HIG's own rule is to keep it out of the content layer — it is for the
//  functional layer above content, where things scroll beneath it. What Apple
//  does in the content layer, on an Activity ring, is draw a lit dimensional
//  object, and that is what this is: the cross-section of a rod rather than the
//  system material.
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
    var track: Color = Palette.dialTrack

    /// How much of the glass treatment to apply, 0...1. Translucency, the
    /// light gathered toward the top-right and the lit outer edge all scale
    /// off this one number. Half by default, and that is a measurement rather
    /// than a midpoint — see `bodyOpacity`.
    var glass: Double = 0.5

    /// The bloom outside the band. Light on purpose: a dial that glows hard
    /// reads as a notification rather than as a figure.
    var glow: Double = 0.35

    @Environment(\.glassReduceMotion) private var reduceMotion
    @Environment(\.glassReduceTransparency) private var reduceTransparency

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

            trackChannel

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

    /// The channel the fill runs through, and **the one place a real system
    /// material earns its keep here.**
    ///
    /// `Material` is a `ShapeStyle` and has been since iOS 15, so it strokes a
    /// path — verified against this target rather than assumed. It is *not*
    /// Liquid Glass: `glassEffect(_:in:)` is **iOS 26** against this app's 16.4
    /// floor, and the HIG's own rule keeps that material out of the content
    /// layer anyway. `.ultraThinMaterial` is the system's glass texture that
    /// this deployment target can actually have, and unlike a painted
    /// translucency it frosts the ambient ground behind the dial — which is the
    /// one thing back there with any variation in it.
    ///
    /// **It rides a solid rather than replacing one, and that is a measurement.**
    /// A light material on a light canvas is a white veil: modelled at 0.55 it
    /// lands `#F1F6FB`, **1.11 against the canvas** — worse than the 1.12 that
    /// was the defect. So the solid carries the contrast and the material is
    /// bounded at **0.35**, where the composite still reads 1.47 with the worst
    /// fill-against-track at 2.41. Scanned across three solids and three
    /// opacities; this is the first pairing that clears both.
    ///
    /// **The exact rendering is a system effect and cannot be measured off a
    /// device**, which is the honest caveat: the 0.35 bound is set so that a
    /// material lighter than modelled still leaves the channel above 1.3. It
    /// belongs on §9's device list.
    ///
    /// Reduce Transparency drops it outright — a material is the literal thing
    /// that setting is about.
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

    /// **The band is given the cross-section of a glass rod, not of a ribbon.**
    ///
    /// The light runs top-right to bottom-left because that is where every
    /// other lit surface in the app takes it from — `MetalTone`'s specular and
    /// `CardArt`'s gradient share that corner, and a dial lit from somewhere
    /// else reads as a different material sitting on the same screen.
    ///
    /// It had three passes and one of them was a flat white stripe a quarter of
    /// the way in, at the same alpha all the way round the arc. Sampled across
    /// the band's own width, that made it swing **1.17–1.39** from its
    /// brightest point to its dimmest: near enough to flat, which is a ribbon
    /// with a line painted on it. A rod of glass is bright at the surface the
    /// light hits, dark through the middle where you are looking through the
    /// material, and bright again — more softly — at the far surface. That
    /// profile is the whole difference, and it is five strokes rather than a
    /// shader.
    ///
    /// Each layer is placed by `inset`, which works out as **`u * lineWidth`
    /// where `u` runs 0 at the outer edge to 1 at the inner** — `arc(to:inset:)`
    /// insets the circle and `.stroke` centres the line on it, so the two cancel
    /// (§8.18 is the same arithmetic).
    ///
    /// **The specular is positional now, which is what a highlight means.** The
    /// rims carry a gradient falling to 30% toward the bottom-left instead of a
    /// constant alpha, and the gradient is masked by the stroke path itself, so
    /// it has no edges of its own — §8.50's failure needs a shape wider than
    /// the light, and here there is none.
    ///
    /// Measured across all three tints in both schemes: the across-band swing
    /// goes **1.28 to 2.09 on average**, 1.63x, and the boundary read — the
    /// composited band against the track, which is the one thing this dial
    /// cannot spend — goes **2.45 to 2.50 at its worst**, against §6's floor of
    /// 2.08. It is a redistribution rather than a spend: the core takes
    /// luminance out, the rims put it back, and in light mode the two land the
    /// right way round so that read improves rather than costing anything.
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

            // Looking through the rod. Not positional — the middle of a piece
            // of glass is dark from every angle, which is why this one alone
            // takes a flat alpha.
            arc(to: span, inset: lineWidth * 0.50)
                .stroke(Color.black.opacity(0.28 * glass),
                        style: StrokeStyle(lineWidth: lineWidth * 0.62, lineCap: .round))

            // The dark line that sits just inside a lit edge. Small, and the
            // thing that stops the rim reading as a painted-on stripe.
            arc(to: span, inset: lineWidth * 0.30)
                .stroke(specular(.black, 0.16),
                        style: StrokeStyle(lineWidth: lineWidth * 0.16, lineCap: .round))

            // The near surface, catching the light. Tighter and brighter than
            // the stripe it replaces — 0.17 of the band against 0.26 — because
            // a specular that spans a third of the object is a wash.
            arc(to: span, inset: lineWidth * 0.11)
                .stroke(specular(.white, 0.74),
                        style: StrokeStyle(lineWidth: lineWidth * 0.17, lineCap: .round))

            // The far surface. Dimmer, because the light reaches it through the
            // body — and present at all because glass has two surfaces and one
            // of them is the tell.
            arc(to: span, inset: lineWidth * 0.90)
                .stroke(specular(.white, 0.32),
                        style: StrokeStyle(lineWidth: lineWidth * 0.18, lineCap: .round))
        }
        .animation(reduceMotion ? nil : Motion.gentle, value: filled)
    }

    /// A rim's ink, falling off toward the unlit corner.
    ///
    /// Every rim ends at the same *angle* as the body, because `trim` works on
    /// a fraction of the path and all of these are full circles — so only the
    /// round caps differ, and each one bulges past that angle by half its own
    /// width. The rims therefore stop short of the body's cap, which is right:
    /// the cap is an end face and a rim runs along the side.
    private func specular(_ ink: Color, _ alpha: Double) -> LinearGradient {
        LinearGradient(colors: [ink.opacity(alpha * glass),
                                ink.opacity(alpha * glass * 0.30)],
                       startPoint: .topTrailing,
                       endPoint: .bottomLeading)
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
