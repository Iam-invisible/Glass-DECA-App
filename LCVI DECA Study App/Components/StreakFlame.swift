//
//  StreakFlame.swift
//  LCVI DECA Study App
//
//  A flame that burns while the streak is alive.
//
//  §6 records that `StreakBadge` carried "a permanent slow flicker while a
//  streak is alive — a flame that only moves when the count changes is a
//  picture of a flame", and calls losing it "a real loss" when that component
//  was deleted with the Study rebuild. This is that flicker, rebuilt on the
//  status line that replaced the badge.
//
//  **Two glyphs, not one.** A body at full size and a brighter core at 62%
//  sitting low inside it, which is where a real flame's hot part is. One glyph
//  scaling on its own reads as an icon pulsing; two moving at different rates
//  read as something burning. The core is the cheaper half of the effect and
//  does most of the work.
//
//  **Three periods, deliberately coprime.** 0.9s, 1.3s and 1.9s, which
//  `autoreverses` doubles to 1.8 / 2.6 / 3.8. A flicker built on one period is
//  a throb, and two on a shared multiple resynchronise every few seconds and
//  collapse back into one movement. At 9 / 13 / 19 the combination takes
//  **7 minutes** to come back round, which is long enough never to be seen —
//  the same reasoning §5b applied to `ThinkingMatrix`'s ring spacing, in the
//  other direction: there the problem was a loop with a gap in it, here it is a
//  loop with a pattern in it.
//
//  Everything is a transform or an opacity on an already-rasterised glyph, so
//  it costs no redraws. That is the §6 rule that makes a permanent loop
//  affordable on an A11, and it is why this can sit on the home screen rather
//  than only during a celebration.
//

import SwiftUI

struct StreakFlame: View {
    /// The body glyph's point size. The core and the frame are derived from it.
    var size: CGFloat = 26
    /// A dead streak draws a grey flame and holds still. Nothing is burning.
    var isLit: Bool

    @Environment(\.glassReduceMotion) private var reduceMotion

    @State private var bodyLift = false
    @State private var coreLift = false
    @State private var bodyFade = false

    var body: some View {
        ZStack {
            Image(systemName: "flame.fill")
                .font(.system(size: size, weight: .semibold))
                .foregroundStyle(isLit ? Palette.flame : Palette.inactive)
                .opacity(bodyFade ? 0.80 : 1)
                .animation(loop(1.9), value: bodyFade)
                // Anchored at the foot, because a flame grows upward from its
                // base. Scaled from the centre it would read as the whole
                // symbol zooming, which is the pulsing-icon failure above.
                .scaleEffect(x: bodyLift ? 0.97 : 1.03,
                             y: bodyLift ? 1.09 : 0.96,
                             anchor: .bottom)
                .animation(loop(0.9), value: bodyLift)

            if isLit {
                Image(systemName: "flame.fill")
                    .font(.system(size: size * 0.62, weight: .semibold))
                    .foregroundStyle(Palette.flameCore)
                    .offset(y: size * 0.16)
                    // Out of phase with the body on purpose: the core is wide
                    // when the body is tall. In step they read as one glyph
                    // with a highlight painted on.
                    .scaleEffect(x: coreLift ? 1.07 : 0.93,
                                 y: coreLift ? 0.93 : 1.11,
                                 anchor: .bottom)
                    .animation(loop(1.3), value: coreLift)
            }
        }
        .frame(width: size * 1.05, height: size * 1.22)
        .decorative()
        .onAppear(perform: start)
        // The streak can go 0 -> 1 while this view is alive, at the moment the
        // day's goal completes. Without this the flame would light and stay
        // still until the next launch, since `onAppear` has already fired.
        .onChange(of: isLit) { _ in start() }
    }

    private func start() {
        guard isLit, !reduceMotion else { return }
        bodyLift = true
        coreLift = true
        bodyFade = true
    }

    private func loop(_ duration: Double) -> Animation? {
        guard isLit, !reduceMotion else { return nil }
        return .easeInOut(duration: duration).repeatForever(autoreverses: true)
    }
}
