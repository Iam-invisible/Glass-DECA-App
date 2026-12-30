//
//  CoinFace.swift
//  LCVI DECA Study App
//
//  The coin: a flat disc of the app's blue with the award on it. On the blue
//  itself it turns over to a white disc with a blue award, so it shows on
//  either ground.
//

import SwiftUI

struct CoinFace: View {
    var size: CGFloat = 24
    /// True where the coin lies on the hero's blue.
    var onBlue = false

    var body: some View {
        ZStack {
            Circle()
                .fill(onBlue ? AnyShapeStyle(Color.white) : AnyShapeStyle(Palette.cobaltGradient))
            // The edge is drawn in the app's own ticks. Under about 30 points
            // they run together, so a small coin is plain.
            if size >= 30 {
                Circle()
                    .strokeBorder(mark.opacity(onBlue ? 0.35 : 0.5),
                                  style: StrokeStyle(lineWidth: size * 0.05,
                                                     dash: [size * 0.028, tickGap]))
                    .padding(size * 0.07)
            }
            GlassLogo(height: size * (size >= 30 ? 0.46 : 0.56), ink: mark, quiet: quiet)
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }

    private var mark: Color { onBlue ? Palette.heroBright : .white }
    private var quiet: Color { onBlue ? Palette.heroGlow : Palette.heroQuiet }

    /// 40 ticks round the edge, whatever the size. `strokeBorder` runs on a
    /// circle inset by half its own width, and the pattern has to close on
    /// that one (§8.53).
    private var tickGap: CGFloat {
        let around = .pi * (size * 0.86 - size * 0.05)
        return around / 40 - size * 0.028
    }
}
