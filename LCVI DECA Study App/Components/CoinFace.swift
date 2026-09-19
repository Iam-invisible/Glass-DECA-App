//
//  CoinFace.swift
//  LCVI DECA Study App
//
//  A struck coin.
//
//  What was there before was a filled circle — `Palette.textPrimary` with a
//  thin white arc on one edge. It read as a dot, and the thing a student earns
//  by answering questions should read as money.
//
//  Form does the work here, not colour. Rendered at real point sizes on both
//  grounds, four cues turned out to matter, in this order:
//
//  1. **Relief.** A device struck into the face is what separates a coin from a
//     counter, and it separates them more than anything else on this list. The
//     first version had a blank face and read as a bead however the lighting
//     was tuned.
//  2. **A milled edge.** The notches around a real coin are the one texture
//     nothing else in an interface has.
//  3. **A rim line** — a thin concentric stroke inset from the teeth, so the
//     face reads as a field inside an edge rather than as a plain disc.
//  4. **A flat face.** This is the cue that was got wrong twice. A coin face is
//     near-uniform: the first two attempts lit it like a sphere, with a
//     directional ramp and a tight specular, and both read as a bead or a
//     volume knob. The lift toward the light is deliberately shallow.
//
//  Deliberately **not** a `MetalOrb`. That is a sphere with a hot central
//  specular and a slow rotation; its own comment says why rotation is wrong
//  here ("metal that spins reads as a loading spinner"), and a coin lying in a
//  wallet has even less business moving.
//
//  Light comes from the **top-right**, per §5a and matching `DayArc` and
//  `CardArt` — the coin sits on Study a few points from the day arc, and two
//  metals lit from opposite sides on one screen read as two materials.
//

import SwiftUI

struct CoinFace<Relief: View>: View {
    var size: CGFloat = 24
    /// Struck into the face. Supply shape and font only — `CoinFace` inks it,
    /// because the emboss needs three copies in three different inks.
    @ViewBuilder var relief: () -> Relief

    /// Measured at 18 / 24 / 30 on a 24pt coin: 18 is chunky and reads as a
    /// gear, 30 closes up into a band. Scaled with the coin so the teeth stay
    /// the same physical size rather than the same count.
    private var teeth: Int { min(30, max(16, Int(size.rounded()))) }
    /// The teeth ring, as a fraction of the diameter.
    private var toothBand: CGFloat { max(1, size * 0.043) }
    /// Below this the notches land under a point apiece and turn to mush, so
    /// the edge goes smooth rather than dirty.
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

    /// The notched edge, as a dashed stroke rather than N rotated ticks.
    ///
    /// A dash pattern runs *along* the circumference, so one shape gives the
    /// whole milling — each tooth-and-gap pair is the perimeter divided by the
    /// tooth count. The angular gradient is what makes the teeth catch the
    /// light around the rim instead of reading as a uniform dotted ring.
    @ViewBuilder
    private var milling: some View {
        if isMilled {
            // `strokeBorder` insets by half the line width, so the dash runs on
            // a circle of that smaller diameter — using `size` here would space
            // the teeth for a perimeter the stroke never travels and leave a
            // ragged seam where the pattern wraps.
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
    /// radius — at 20% it floats in the middle of the face and stops reading as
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
private enum CoinInk {
    static let base   = Color(lightHex: 0x2E6FAE, darkHex: 0x2E6FAE)
    static let lift   = Color(lightHex: 0x9FC8EA, darkHex: 0x9FC8EA)
    static let shade  = Color(lightHex: 0x12365C, darkHex: 0x12365C)
    static let relief = Color(lightHex: 0xEAF4FD, darkHex: 0xEAF4FD)
}

// MARK: - Convenience

/// The device struck into the default coin.
///
/// A star rather than the app's own "G". Branding says not to scatter a logo
/// through an interface, and a star is generic geometry that reads as a token
/// in every context — where a letter would have to be learned.
///
/// Its own type rather than an inline `Image` because `CoinFace` is generic
/// over its relief and `.font()` returns an opaque type that cannot be named in
/// a `where` clause.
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
