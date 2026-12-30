//
//  CoinFace.swift
//  LCVI DECA Study App
//
//  A flat struck coin with relief, a milled edge and a rim line. Its light
//  comes from the top-right to match the app's other metal surfaces.
//

import SwiftUI

struct CoinFace<Relief: View>: View {
    var size: CGFloat = 24
    /// Struck into the face. Supply shape and font only; `CoinFace` inks it,
    /// because the emboss needs three copies in three different inks.
    @ViewBuilder var relief: () -> Relief

    /// Scales the tooth count with the coin to keep each notch about the same size.
    private var teeth: Int { min(30, max(16, Int(size.rounded()))) }
    /// The teeth ring, as a fraction of the diameter.
    private var toothBand: CGFloat { max(1, size * 0.043) }
    /// Hides milling when each notch would be smaller than a point.
    private var isMilled: Bool { size >= 16 }

    var body: some View {
        ZStack {
            blank
            milling
            rimLine
            struckRelief
            sheen
        }
        .frame(width: size, height: size)
        .clipShape(Circle())
        // The coin sits on something. Without this it is a sticker.
        .shadow(color: Palette.shadow.opacity(0.32), radius: size * 0.1, y: size * 0.05)
        .accessibilityHidden(true)
    }

    // MARK: Layers

    /// Near-flat, with a shallow lift toward the light and the edge rolling
    /// off. A strong gradient here is what made the earlier versions bulge.
    private var blank: some View {
        Circle()
            .fill(CoinInk.base)
            .overlay {
                Circle().fill(
                    LinearGradient(colors: [CoinInk.lift.opacity(0.55), .clear],
                                   startPoint: .topTrailing,
                                   endPoint: .center))
            }
            .overlay {
                Circle().fill(
                    RadialGradient(colors: [.clear, CoinInk.shade.opacity(0.5)],
                                   center: .center,
                                   startRadius: size * 0.28,
                                   endRadius: size * 0.5))
            }
    }

    /// Draws the notched edge with one dashed circumference.
    @ViewBuilder
    private var milling: some View {
        if isMilled {
            // Match the dash spacing to `strokeBorder`'s inset diameter.
            let segment = (.pi * (size - toothBand)) / CGFloat(teeth)
            Circle()
                .strokeBorder(
                    AngularGradient(gradient: MetalTone.coin.ramp,
                                    center: .center,
                                    angle: .degrees(-58)),
                    style: StrokeStyle(lineWidth: toothBand,
                                       dash: [segment * 0.5, segment * 0.5]))
        }
    }

    /// A thin concentric line inset from the teeth. Measured at 13% of the
    /// radius; at 20% it floats in the middle of the face and stops reading as
    /// an edge at all.
    private var rimLine: some View {
        Circle()
            .strokeBorder(
                AngularGradient(gradient: MetalTone.coin.ramp,
                                center: .center,
                                angle: .degrees(-58)),
                lineWidth: max(0.5, size * 0.028))
            .padding(size * 0.13)
            .opacity(0.9)
    }

    /// Three copies: a shadow cast away from the light, a lit edge facing it,
    /// and the ink on top. That is what makes the device look pressed into the
    /// metal rather than drawn on it.
    private var struckRelief: some View {
        let throwDistance = max(0.5, size * 0.03)
        return ZStack {
            relief()
                .foregroundStyle(.black.opacity(0.42))
                .offset(x: -throwDistance, y: throwDistance)
            relief()
                .foregroundStyle(.white.opacity(0.6))
                .offset(x: throwDistance, y: -throwDistance)
            relief()
                .foregroundStyle(CoinInk.relief)
        }
    }

    /// Broad, weak, well off-centre. A flat face takes a sweep, not a hotspot.
    private var sheen: some View {
        Ellipse()
            .fill(Color.white.opacity(0.2))
            .frame(width: size * 0.9, height: size * 0.42)
            .rotationEffect(.degrees(-22))
            .offset(x: size * 0.05, y: -size * 0.2)
            .blur(radius: size * 0.09)
            .blendMode(.screen)
            .allowsHitTesting(false)
    }
}

// MARK: - Ink

/// The coin's own tones, off `emphasis`.
///
/// Identical in both schemes, like `emphasis` itself. A coin is an object, not
/// a surface: it should look like the same metal whichever ground it lies on.
/// It follows the theme as `emphasis` does (`themedQuiet`), so in the warm
/// themes it comes out as copper, brass or bronze rather than blue.
private enum CoinInk {
    static var base: Color   { Color(lightHex: themedQuiet(0x3466D4), darkHex: themedQuiet(0x3466D4)) }
    static var lift: Color   { Color(lightHex: themedQuiet(0xA5C4FE), darkHex: themedQuiet(0xA5C4FE)) }
    static var shade: Color  { Color(lightHex: themedQuiet(0x133172), darkHex: themedQuiet(0x133172)) }
    static var relief: Color { Color(lightHex: themedQuiet(0xEDF3FE), darkHex: themedQuiet(0xEDF3FE)) }
}

// MARK: - Convenience

/// Star relief used by the default coin. A named type satisfies `CoinFace`'s
/// generic constraint without naming the opaque result of `.font()`.
struct CoinStar: View {
    var size: CGFloat

    var body: some View {
        Image(systemName: "star.fill")
            .font(.system(size: size * 0.34, weight: .black))
    }
}

extension CoinFace where Relief == CoinStar {
    /// The default coin.
    init(size: CGFloat = 24) {
        self.init(size: size) { CoinStar(size: size) }
    }
}
