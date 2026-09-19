//
//  AmbientTexture.swift
//  LCVI DECA Study App
//
//  The ground every screen sits on: two blurred neutral pools with film grain
//  over the top.
//
//  **This deliberately does not use Metal.** An earlier version of the app's
//  ambience was a fragment shader, and it had to go: compiling a `.metal` file
//  needs Xcode's Metal Toolchain component, which is not present on every
//  machine — it was missing on this one, and a missing component is a build
//  *failure*, not a degraded feature. Everything here is Core Graphics and
//  SwiftUI, so it compiles anywhere the app does.
//
//  Both layers are cheap by construction, which matters because this sits
//  behind all 28 `appCanvas()` call sites and ships to an iPhone 8:
//
//  - The pools are static circles whose blur is rasterised once by Core
//    Animation and then cached. Nothing animates per frame; they breathe on a
//    long ease that only moves an offset, so the cached raster is reused.
//  - The grain is a single 128×128 texture generated once per launch and tiled
//    by the GPU. Tiling a small texture costs one draw call regardless of how
//    much screen it covers.
//
//  The grain is what stops a flat two-tone palette reading as flat. On a large
//  area of #F2F2F2 or pure black an 8-bit gradient bands visibly; a little
//  noise dithers it away and, at the same time, gives the surface something to
//  be — paper rather than an empty buffer.
//
//  `GrainOverlay` is applied once at the root in `RootView`, not here. Behind
//  the content it only ever textured the gaps *between* cards, which is the one
//  place nobody looks; over the top it lands on the cards as well and the whole
//  screen reads as one photographed surface. One tiled layer for the app either
//  way — this is cheaper, not dearer.
//

import SwiftUI
import UIKit

// MARK: - Grain

enum GrainTexture {
    /// Tile size. Small enough that the texture is a few KB and lives happily
    /// in the GPU cache, large enough that the repeat is not legible as a grid.
    private static let side = 128

    /// Monochrome noise, generated once, over the **full** 0–255 range.
    ///
    /// The range matters because this is used as a luminance mask rather than
    /// painted directly: `luminanceToAlpha()` turns each pixel's brightness
    /// into that pixel's alpha, so a narrow range around mid-grey would produce
    /// a flat 50% veil with no grain in it at all. Full range gives per-pixel
    /// alpha from nothing to solid, and the overall strength is set once at the
    /// call site with `.opacity`.
    static let image: UIImage = {
        var pixels = [UInt8](repeating: 0, count: side * side * 4)
        var generator = SystemRandomNumberGenerator()
        for i in stride(from: 0, to: pixels.count, by: 4) {
            let v = UInt8.random(in: 0...255, using: &generator)
            pixels[i] = v
            pixels[i + 1] = v
            pixels[i + 2] = v
            pixels[i + 3] = 255
        }

        let space = CGColorSpaceCreateDeviceRGB()
        guard let context = CGContext(data: &pixels,
                                      width: side,
                                      height: side,
                                      bitsPerComponent: 8,
                                      bytesPerRow: side * 4,
                                      space: space,
                                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue),
              let cgImage = context.makeImage()
        else { return UIImage() }

        return UIImage(cgImage: cgImage)
    }()
}

/// Film grain, tiled across whatever it is placed over.
///
/// **Masked ink, not a blend mode.** The first version tiled the noise with
/// `.blendMode(.overlay)`, which is the usual recipe and is wrong for this
/// palette: overlay compresses hard at both ends of the range, and every
/// surface here is either near-white or pure black. Measured on device it was
/// moving the ground by **under one level of 255** — the grain was, correctly,
/// invisible.
///
/// So the texture drives a mask instead, and the thing being masked is
/// `textPrimary`: black specks on paper, white specks on black, contrast in
/// both schemes from one texture and no blend mode involved.
struct GrainOverlay: View {
    /// Dark mode carries more. Grain reads as paper texture on a light ground
    /// and as sensor noise on a dark one, and the dark one can take more of it
    /// before it starts to look like a broken screen.
    @Environment(\.colorScheme) private var scheme

    /// `appCanvas()` applies the grain as an *overlay*, so it lands on the
    /// cards and on the text rather than only in the gaps between them. That
    /// is the whole point of it (§5) and it is also why Reduce Transparency
    /// has to reach it: someone who asked the system for opaque surfaces has
    /// asked not to read through a film of specks.
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    var body: some View {
        Rectangle()
            .fill(Palette.textPrimary)
            .mask {
                Image(uiImage: GrainTexture.image)
                    .resizable(resizingMode: .tile)
                    .luminanceToAlpha()
            }
            .opacity(reduceTransparency ? 0 : (scheme == .dark ? 0.09 : 0.055))
            .ignoresSafeArea()
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

// MARK: - The canvas

/// The app's ground. Flat colour, two soft pools, grain.
///
/// The pools are neutral — `textPrimary` at 4–5% — not the palette's meaning
/// colours. Colour behind a design that spends colour on meaning was the reason
/// the previous light field was removed; a *tonal* gradient says the same
/// "there is depth here" without claiming anything.
struct AmbientTexture: View {
    /// How far the page has scrolled — 0 at rest, negative travelling up. Fed
    /// by `appCanvas()` from `ScrollOffsetKey`, the same preference the status
    /// bar scrim already reads.
    var scroll: CGFloat = 0

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// The two pools are blurred translucency behind every screen in the app.
    /// Reduce Transparency drops them to the flat ground, which is what the
    /// setting asks for and also spares an iPhone 8 two `blur(90)` layers.
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    @State private var drift = false

    var body: some View {
        ZStack {
            Palette.canvas

            if !reduceTransparency {

                // The upper pool carries the accent, the lower one the ink. Two
                // accent pools tinted the whole page and read as a coloured
                // background rather than as light; one does the work — the app
                // glows from the top corner and settles back to neutral. It
                // follows a themed accent on purpose: a student who buys the teal
                // theme should get a teal glow, not a blue one under teal buttons.
                //
                // The accent pool runs hotter (0.09 against 0.05) because it is a
                // hue rather than the ink: at the ink's opacity a saturated colour
                // blurred to radius 90 is below the threshold where the eye reads
                // it as coloured at all.
                // Two rates, and that is the whole depth cue: the near pool tracks
                // the page at 0.20 and the far one at 0.09, so they separate as
                // you scroll and the page reads as glass over something rather
                // than as a flat ground with circles painted on it.
                //
                // They travel *with* the content, never against it. Against reads
                // as the background sliding, which is a different and worse
                // effect — the eye reports it as a bug in the scroll.
                pool(size: 460, x: -120, y: -260, opacity: 0.09, delay: 0,
                     color: Palette.accent, rate: 0.20)
                pool(size: 380, x: 140, y: 300, opacity: 0.04, delay: 3,
                     color: Palette.textPrimary, rate: 0.09)
            }
        }
        .ignoresSafeArea()
        .onAppear { drift = true }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func pool(size: CGFloat,
                      x: CGFloat,
                      y: CGFloat,
                      opacity: Double,
                      delay: Double,
                      color: Color,
                      rate: CGFloat) -> some View {
        // Clamped, because a long screen scrolls further than the pool has
        // room to travel: past about 140pt it has left the frame entirely and
        // the ground goes flat for the rest of the page.
        let travel = max(-140, min(140, scroll * rate))
        return Circle()
            .fill(color.opacity(opacity))
            .frame(width: size, height: size)
            .blur(radius: 90)
            // The parallax is applied straight from the offset with no
            // animation of its own — it has to track the finger frame for
            // frame. A spring here makes the background lag the content, which
            // reads as the page being made of two things stuck together.
            .offset(x: x + (drift ? 18 : -18),
                    y: y + (drift ? -22 : 22) + (reduceMotion ? 0 : travel))
            .animation(reduceMotion ? nil
                       : .easeInOut(duration: 24).repeatForever(autoreverses: true).delay(delay),
                       value: drift)
    }
}
