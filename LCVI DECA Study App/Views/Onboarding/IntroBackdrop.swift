//
//  IntroBackdrop.swift
//  LCVI DECA Study App
//
//  The blue every intro plays on. It starts as the launch screen's own colour,
//  so opening the app never flashes white before the word appears.
//

import SwiftUI

struct IntroBackdrop: View {
    /// Faded in by the caller as the first beat of the sequence.
    var opacity: Double
    /// Flipped once on appear; the pool then breathes forever.
    var drift: Bool

    @Environment(\.glassReduceMotion) private var reduceMotion

    var body: some View {
        // Solid from the first frame; only the gradient fades in over it.
        Palette.heroTop
            .overlay { HeroBackground(fullPage: true).opacity(opacity) }
            // The pool is an overlay on the ground rather than a sibling of
            // it: at 420pt it is wider than a 402pt iPhone Pro, and as a ZStack
            // child it would widen every ZStack this backdrop sits in.
            .overlay {
                // Animate the pool's offset so Core Animation can cache its blur.
                Circle()
                    .fill(.white.opacity(0.08))
                    .frame(width: 420, height: 420)
                    .blur(radius: 80)
                    .offset(x: drift ? 14 : -14, y: drift ? -18 : 18)
                    .animation(reduceMotion ? nil
                               : .easeInOut(duration: 6).repeatForever(autoreverses: true),
                               value: drift)
                    .opacity(opacity)
            }
            .ignoresSafeArea()
            .statusInk(overBlue: true)
    }
}
