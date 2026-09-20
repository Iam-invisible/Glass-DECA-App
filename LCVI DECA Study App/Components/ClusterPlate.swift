//
//  ClusterPlate.swift
//  LCVI DECA Study App
//
//  The badge on a card: liquid metal in a circle, carrying the cluster's glyph
//  on a fixed field — a turning bezel around a still face, like a watch.
//
//  The field is the whole point and is not decoration: the glyph used to sit
//  straight on the ramp, which **spins**, so every stop of a 16:1 gradient
//  passed under it once per turn and it disappeared for about half of each one.
//  `field` below has the measurement and why no choice of colour could have
//  fixed it.
//
//  This file was `DecaMarks.swift` and held a diamond motif — a rounded-corner
//  `Shape`, a bullet, a broken rule and a row of step pips — spent as
//  punctuation in `SectionHeader`, `RuledHeading`, the tab bar and two progress
//  tracks. **All of it was removed on request.** Only the plate survives,
//  because it was never a diamond: it sits where a logo would sit, so it was
//  deliberately kept a neutral circle and left to the glyph inside it to carry
//  the meaning.
//
//  Worth keeping from that episode, in case a motif is ever wanted again: the
//  rule that made it safe was **punctuation, never identity** — small and
//  repeated in quiet places, never the largest thing on a card, and never four
//  diamonds arranged into a larger one, which is DECA's registered mark rather
//  than a shape anyone can use.
//

import SwiftUI

/// What it replaced was `MetalOrb`, which was the same metal with *nothing* in
/// it: a beautiful object that said nothing, on the one card the home screen
/// opens with. Used by `FocusCard` and `CompetitionStrip`.
struct ClusterPlate: View {
    var systemImage: String
    var tone: MetalTone = .steel
    var size: CGFloat = 48
    /// Drawn on the fixed field, not on the metal. See `field` below.
    var glyphColor: Color = Palette.textPrimary

    @Environment(\.glassReduceMotion) private var reduceMotion
    @State private var turning = false

    /// The field the glyph sits on, as a fraction of the plate. 0.70 leaves the
    /// metal a 6pt ring at 40 and 7.2 at 48 — still wide enough to read as the
    /// object rather than as a rim round a button.
    private var fieldSpan: CGFloat { 0.70 }

    var body: some View {
        ZStack {
            Circle()
                .fill(AngularGradient(gradient: tone.ramp, center: .center))
                .rotationEffect(.degrees(turning ? 360 : 0))
                .animation(reduceMotion ? nil
                           : .linear(duration: 14).repeatForever(autoreverses: false),
                           value: turning)

            // Raised: lit on the side facing the light, dark on the far one.
            // §5a fixes the light at the **top-right** for every material in
            // the app, and this read `.topLeading` for as long as it existed —
            // so the one object the home screen opens with was lit from the
            // opposite side to `DayArc`, `CardArt` and `MetalTone`'s specular
            // sitting inches away from it.
            Circle()
                .strokeBorder(
                    LinearGradient(colors: [.white.opacity(0.8), .clear, .black.opacity(0.4)],
                                   startPoint: .topTrailing, endPoint: .bottomLeading),
                    lineWidth: max(1, size * 0.045))

            field

            Image(systemName: systemImage)
                .font(.system(size: size * 0.36, weight: .semibold))
                .foregroundStyle(glyphColor)
        }
        .frame(width: size, height: size)
        .clipShape(Circle())
        .shadow(color: Palette.shadow.opacity(0.35), radius: size * 0.12, y: size * 0.05)
        .onAppear { turning = true }
        .accessibilityHidden(true)
    }

    /// **The glyph needs one ground, and the metal cannot be it.**
    ///
    /// The glyph was drawn straight onto the ramp in `Palette.canvas`, on the
    /// reasoning that the ground colour reads against either tone. It does not,
    /// and the rotation is what makes it not: `.steel` runs from `#0A1726` to
    /// `#EAF3FB` in light and `#030A12` to `#BFDBF2` in dark, so **every stop
    /// passes under the glyph once per turn**. Measured against all eight, the
    /// glyph swings **1.05 to 15.02** in light and **1.06 to 14.63** in dark —
    /// four of the eight below 2.1 — so for something like half of every
    /// fourteen-second rotation it simply was not there. Cycling in and out is
    /// worse than being uniformly dim, because the eye keeps re-finding it.
    ///
    /// **No colour fixes this, which is why the fix is structural.** The ramp
    /// spans 16.08:1 in light and 13.85:1 in dark, so the best flat grey that
    /// exists bottoms out at **1.77 and 1.63**. Searched, not assumed.
    ///
    /// So the plate gains a field and the metal becomes a bezel around it.
    /// `textPrimary` on `canvas` is **17.48:1 in both schemes**, and it is
    /// fixed — 17x the old worst case and, more to the point, the same at every
    /// moment of the turn. It also settles something that was quietly odd:
    /// a glyph lying on a spinning disc and not spinning with it. A bezel that
    /// turns around a still face is a watch, and reads as one.
    ///
    /// The ring runs **black at the top-trailing and white at the bottom-leading**,
    /// inverting the bezel's, because this face is set *into* the metal and an
    /// inset catches its shadow on the edge nearest the light rather than its
    /// highlight. Both now run from the top-right, which is where §5a puts the
    /// light for every material in the app — the bezel had been lit from the
    /// top-*left* since it was written, on the one object the home screen opens
    /// with, inches from a `DayArc` and a `CardArt` lit the other way.
    private var field: some View {
        Circle()
            .fill(Palette.canvas)
            .overlay {
                Circle()
                    .strokeBorder(
                        LinearGradient(colors: [.black.opacity(0.45), .clear, .white.opacity(0.3)],
                                       startPoint: .topTrailing, endPoint: .bottomLeading),
                        lineWidth: max(0.75, size * 0.03))
            }
            .frame(width: size * fieldSpan, height: size * fieldSpan)
    }
}
