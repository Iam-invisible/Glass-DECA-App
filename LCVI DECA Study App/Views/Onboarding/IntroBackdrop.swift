//
//  IntroBackdrop.swift
//  LCVI DECA Study App
//
//  Shared intro background with a neutral light pool behind the wordmark.
//

import SwiftUI

struct IntroBackdrop: View {
    /// Faded in by the caller as the first beat of the sequence.
    var opacity: Double
    /// Flipped once on appear; the pool then breathes forever.
    var drift: Bool

    @Environment(\.glassReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            Palette.canvas

            // Animate the pool's offset so Core Animation can cache its blur.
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
