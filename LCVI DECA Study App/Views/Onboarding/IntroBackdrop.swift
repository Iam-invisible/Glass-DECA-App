//
//  IntroBackdrop.swift
//  LCVI DECA Study App
//
//  The ground whichever wordmark is being revealed sits on. Shared by both
//  intros so the two only differ in how the word arrives, not in what it
//  arrives on.
//
//  It used to be three coloured bubbles — accent, gold and green — drifting
//  behind the glass, plus the interactive dot field on the onboarding screens.
//  Both went with the monochrome palette. What replaces them is a single
//  neutral pool behind the word: the reveal still needs the letterform to sit
//  on something brighter than the ground, or a glass mark filled with light has
//  nothing to be lighter *than*, but that is a lighting job and does not need a
//  hue to do it.
//

import SwiftUI

struct IntroBackdrop: View {
    /// Faded in by the caller as the first beat of the sequence.
    var opacity: Double
    /// Flipped once on appear; the pool then breathes forever.
    var drift: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            Palette.canvas

            // One soft pool, centred on the wordmark. Static content whose
            // offset animates, so Core Animation blurs it once and caches the
            // raster — the same recipe that made three of these affordable on
            // an iPhone 8, now paying for a single larger one.
            Circle()
                .fill(Palette.textPrimary.opacity(0.06))
                .frame(width: 420, height: 420)
                .blur(radius: 80)
                .offset(x: drift ? 14 : -14, y: drift ? -18 : 18)
                .animation(reduceMotion ? nil
                           : .easeInOut(duration: 6).repeatForever(autoreverses: true),
                           value: drift)

            GrainOverlay()

            // Vignette last, so the pool settles into the scene rather than
            // sitting on top of it.
            RadialGradient(colors: [.clear, Palette.canvas.opacity(0.85)],
                           center: .center, startRadius: 90, endRadius: 420)
                .allowsHitTesting(false)
        }
        .opacity(opacity)
        .ignoresSafeArea()
    }
}
