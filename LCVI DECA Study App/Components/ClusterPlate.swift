//
//  ClusterPlate.swift
//  LCVI DECA Study App
//
//  The badge on a card: liquid metal in a circle, carrying the cluster's glyph.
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
    /// Drawn over the metal. Defaults to the ground so it reads on either ramp.
    var glyphColor: Color = Palette.canvas

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var turning = false

    var body: some View {
        ZStack {
            Circle()
                .fill(AngularGradient(gradient: tone.ramp, center: .center))
                .rotationEffect(.degrees(turning ? 360 : 0))
                .animation(reduceMotion ? nil
                           : .linear(duration: 14).repeatForever(autoreverses: false),
                           value: turning)

            Circle()
                .strokeBorder(
                    LinearGradient(colors: [.white.opacity(0.8), .clear, .black.opacity(0.4)],
                                   startPoint: .topLeading, endPoint: .bottomTrailing),
                    lineWidth: max(1, size * 0.045))

            Image(systemName: systemImage)
                .font(.system(size: size * 0.42, weight: .semibold))
                .foregroundStyle(glyphColor)
                .shadow(color: .black.opacity(0.3), radius: 1, y: 0.5)
        }
        .frame(width: size, height: size)
        .clipShape(Circle())
        .shadow(color: Palette.shadow.opacity(0.35), radius: size * 0.12, y: size * 0.05)
        .onAppear { turning = true }
        .accessibilityHidden(true)
    }
}
