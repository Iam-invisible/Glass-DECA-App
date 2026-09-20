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
    @Environment(\.glassReduceTransparency) private var reduceTransparency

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

// MARK: - Backgrounds

/// Which ground the student has chosen. Sold in the Shop; §6a's rule that the
/// Shop is cosmetic-only is the reason a background may change the *layer*
/// behind the cards and never the canvas under it.
///
/// **Nothing here recolours the ground.** §5a measured what that costs: tinting
/// the dark canvas drops the card-on-canvas step below 1.147:1, and in dark
/// mode that step is the only elevation signal there is, because a shadow does
/// nothing on black. So every option below is a variation of what floats behind
/// the cards, at an opacity that leaves `textSecondary`'s 7.71 / 7.26 on a card
/// untouched.
///
/// Held as a static set from `UserSettings`, the way `Palette.accentTheme` and
/// `SoundEffects.pack` are: `AmbientTexture` is created inside `appCanvas()`,
/// which is a modifier with no view to inject an observed object into, and
/// `backgroundID` is `@Published`, so a change re-renders through the settings
/// bridge anyway.
enum AppBackground: String, CaseIterable, Identifiable {
    /// Two neutral pools and grain — what the app has always drawn.
    case ambient
    /// Three pools carrying the palette's own blues instead of ink.
    case aurora
    /// A ruled grid, accounting paper.
    case ledger
    /// A regular field of fine dots.
    case halftone

    var id: String { rawValue }
    var itemID: String { "background.\(rawValue)" }

    static func from(itemID: String) -> AppBackground {
        allCases.first { $0.itemID == itemID } ?? .ambient
    }

    static var current: AppBackground = .ambient

    /// Structured patterns read stronger than noise at the same alpha — a grid
    /// has edges the eye locks onto and grain does not — so these sit below the
    /// film grain's 0.09 / 0.055 rather than at it.
    var patternOpacity: (dark: Double, light: Double) {
        switch self {
        case .ledger:   return (0.055, 0.040)
        case .halftone: return (0.065, 0.045)
        default:        return (0, 0)
        }
    }

    /// The phone the real tiles were drawn for. A preview is a scale model of
    /// this, not a crop of it.
    static let previewReferenceWidth: CGFloat = 375

    /// The tile geometry a preview this wide should draw. `nil` for the pools.
    ///
    /// **A preview is a scale model.** The tile scales with the frame, so the
    /// number of cells across a 46pt shop row is the number a 375pt screen
    /// shows — 8.5 for the ledger, 23.4 for the halftone. Drawing the real 44pt
    /// tile in a 46pt box instead gave **1.05 cells**: one line down the right
    /// edge and one along the bottom, which reads as a border somebody drew
    /// wrong rather than as ruled paper. A pattern's identity is its repetition,
    /// so a preview showing one cell is not showing the pattern at all.
    ///
    /// **Two floors, and the halftone needs one of them.** Lines need no area,
    /// so the ledger is a true scale model at every size this app asks for. Dots
    /// do: at 46pt the model wants a 1.96pt pitch, and dots cannot separate
    /// below about 3.5 — rendered, 23 dots across a 46pt row came out as grey
    /// mush rather than as a field. So the pitch floors at 3.5 (13.1 across) and
    /// the ink at 1.05pt. **The 210pt card is above both floors and is
    /// therefore literally the real pattern**; only the thumbnail trades density
    /// for legibility, which is the right way round.
    func previewTileMetrics(width: CGFloat) -> (pitch: CGFloat, ink: CGFloat)? {
        let real: (tile: CGFloat, ink: CGFloat, minPitch: CGFloat, minInk: CGFloat)
        switch self {
        case .ledger:   real = (44, 1.0 / 3.0, 4.00, 0.45)
        case .halftone: real = (16, 2.2,       3.50, 1.05)
        default:        return nil
        }
        let pitch = max(real.minPitch,
                        real.tile * (width / AppBackground.previewReferenceWidth))
        return (pitch, max(real.minInk, pitch * (real.ink / real.tile)))
    }
}

// MARK: - Tiled patterns

/// Ledger and Halftone are drawn exactly the way the film grain is: one small
/// image, tiled by the GPU, used as a **luminance mask** over a `textPrimary`
/// fill rather than painted directly.
///
/// That is what makes them work in both schemes from one asset — dark lines on
/// a pale ground, pale lines on black — and it is the §5 rule that a blend mode
/// cannot deliver on a palette this close to its ends. One draw call each,
/// whatever the screen size, and nothing to compile.
enum PatternTexture {

    /// Rendered at 3× and reported at its point size, so a hairline can be a
    /// third of a point. A 1pt grid line at this opacity is a fence.
    private static func tile(side: CGFloat, _ draw: (CGContext, CGFloat) -> Void) -> UIImage {
        let scale: CGFloat = 3
        let format = UIGraphicsImageRendererFormat()
        format.scale = scale
        format.opaque = true
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: side, height: side), format: format)
        return renderer.image { context in
            let cg = context.cgContext
            cg.setFillColor(UIColor.black.cgColor)
            cg.fill(CGRect(x: 0, y: 0, width: side, height: side))
            cg.setFillColor(UIColor.white.cgColor)
            draw(cg, scale)
        }
    }

    /// One cell of ruled paper: a line along the bottom edge and one along the
    /// trailing edge, so tiling closes the grid.
    static let ledger: UIImage = tile(side: 44) { cg, scale in
        let hairline = 1 / scale
        cg.fill(CGRect(x: 0, y: 44 - hairline, width: 44, height: hairline))
        cg.fill(CGRect(x: 44 - hairline, y: 0, width: hairline, height: 44))
    }

    /// One dot, centred, on a 16pt pitch.
    static let halftone: UIImage = tile(side: 16) { cg, _ in
        cg.fillEllipse(in: CGRect(x: 6.9, y: 6.9, width: 2.2, height: 2.2))
    }

    /// The same two cells, built to a preview's own pitch rather than the
    /// screen's — see `AppBackground.previewTileMetrics(width:)` for why the
    /// pitch moves at all.
    ///
    /// Cached because there are only ever a handful: two patterns at the shop
    /// row's width and at the preview card's, so four images for the life of
    /// the process. Rebuilding one per row would be four renders per scroll
    /// frame on a phone this app still supports.
    private static var previewCache: [String: UIImage] = [:]

    static func previewTile(_ background: AppBackground,
                            pitch: CGFloat,
                            ink: CGFloat) -> UIImage? {
        let key = "\(background.rawValue)-\(Int(pitch * 100))-\(Int(ink * 100))"
        if let cached = previewCache[key] { return cached }

        let image: UIImage
        switch background {
        case .ledger:
            image = tile(side: pitch) { cg, _ in
                cg.fill(CGRect(x: 0, y: pitch - ink, width: pitch, height: ink))
                cg.fill(CGRect(x: pitch - ink, y: 0, width: ink, height: pitch))
            }
        case .halftone:
            image = tile(side: pitch) { cg, _ in
                let inset = (pitch - ink) / 2
                cg.fillEllipse(in: CGRect(x: inset, y: inset, width: ink, height: ink))
            }
        default:
            return nil
        }

        previewCache[key] = image
        return image
    }
}

// MARK: - Preview

/// One background, drawn small, for the Shop.
///
/// §6a's rule is that every shop row shows the thing itself rather than a
/// swatch standing in for it. A background *is* a view, so this is the real
/// layer at a smaller size rather than a picture of one. It holds still: the
/// drift and the parallax both need a page to move against.
///
/// **"The same tile" was the mistake, and it is why this needed rewriting.**
/// Drawing a 44pt tile inside a 46pt row shows 1.05 cells — one line down the
/// right edge, one along the bottom — which reads as a misdrawn border rather
/// than as ruled paper. A pattern's identity is its repetition. So the tile is
/// a scale model of the screen's instead (`previewTileMetrics(width:)`).
///
/// The pools were the other half of it: at a 0.21w blur with blobs wider than
/// the frame, every option came out as one diagonal wash. They are smaller and
/// less blurred here than in the app, which is the one place this preview is
/// deliberately not literal — **Aurora's three corners cannot read as three
/// corners if each pool covers the whole box.**
///
/// Measured on renders of the real geometry, the closest pair of the four rows
/// went from **2.45 to 6.42 in light and 1.31 to 6.19 in dark**. Those two
/// figures are the point of the exercise: the ledger and halftone rows had been
/// one picture, and so had ambient and aurora.
///
/// A miniature card was built for the row and measured *worse* — it covers the
/// middle, which is where the pattern is, and took the closest pair from 6.42
/// down to 5.23. The 210pt card still carries one, where there is room for the
/// ground around it.
struct AmbientPreview: View {
    let background: AppBackground

    @Environment(\.colorScheme) private var scheme

    /// Everything is a fraction of the frame, so one code path serves the 46pt
    /// shop row and the 210pt preview card. Fixed sizes meant blurring a 210pt
    /// circle to draw it inside a 46pt box — four rows of that on one screen,
    /// on a phone the app still supports.
    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height

            ZStack {
                Palette.canvas

                switch background {
                // Two pools, and the lower one is ink — which is the whole
                // difference from Aurora, so it has to be visible.
                case .ambient:
                    blob(w * 0.84, x: -w * 0.27, y: -h * 0.31, opacity: 0.21,
                         color: Palette.accent, blur: w * 0.16)
                    blob(w * 0.68, x:  w * 0.30, y:  h * 0.33, opacity: 0.17,
                         color: Palette.textPrimary, blur: w * 0.16)

                // Three, one per corner, all of them colour.
                case .aurora:
                    blob(w * 0.64, x: -w * 0.31, y: -h * 0.33, opacity: 0.28,
                         color: Palette.accent, blur: w * 0.13)
                    blob(w * 0.64, x:  w * 0.32, y:  h * 0.31, opacity: 0.26,
                         color: Palette.emphasis, blur: w * 0.13)
                    blob(w * 0.58, x: -w * 0.31, y:  h * 0.34, opacity: 0.22,
                         color: Palette.accentSoft, blur: w * 0.13)

                case .ledger, .halftone:
                    tiled(width: w)
                }
            }
            .frame(width: w, height: h)
            .clipped()
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func blob(_ size: CGFloat, x: CGFloat, y: CGFloat,
                      opacity: Double, color: Color, blur: CGFloat) -> some View {
        Circle()
            .fill(color)
            .frame(width: size, height: size)
            .blur(radius: blur)
            .opacity(opacity)
            .offset(x: x, y: y)
    }

    /// Two and a half times the in-app opacity. A pattern sized to disappear
    /// behind a whole screen of content disappears here too, which would leave
    /// three of the four rows looking identical.
    ///
    /// **2.5 survived the density fix**, which is worth recording because it
    /// looked like it would not. Scaling the tile puts far more ink on a row —
    /// 8.5 cells where there had been one — so a stronger multiplier was the
    /// obvious next move. Rendered at 2.5 and at 3.2, the closest pair of rows
    /// measured 6.08 and 6.19 apart: the density was doing the work and the
    /// opacity was not, so the constant stays where its own comment left it.
    @ViewBuilder
    private func tiled(width: CGFloat) -> some View {
        if let metrics = background.previewTileMetrics(width: width),
           let tile = PatternTexture.previewTile(background,
                                                 pitch: metrics.pitch,
                                                 ink: metrics.ink) {
            let alpha = background.patternOpacity
            Rectangle()
                .fill(Palette.textPrimary)
                .mask {
                    Image(uiImage: tile)
                        .resizable(resizingMode: .tile)
                        .luminanceToAlpha()
                }
                .opacity((scheme == .dark ? alpha.dark : alpha.light) * 2.5)
        }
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

    @Environment(\.glassReduceMotion) private var reduceMotion

    /// The two pools are blurred translucency behind every screen in the app.
    /// Reduce Transparency drops them to the flat ground, which is what the
    /// setting asks for and also spares an iPhone 8 two `blur(90)` layers.
    @Environment(\.glassReduceTransparency) private var reduceTransparency

    /// The tiled patterns are a luminance mask over `textPrimary`, so they only
    /// need the scheme to decide how much of it to let through.
    @Environment(\.colorScheme) private var scheme

    @State private var drift = false

    var body: some View {
        ZStack {
            Palette.canvas

            if !reduceTransparency {
                switch AppBackground.current {
                case .ambient:  pools(aurora: false)
                case .aurora:   pools(aurora: true)
                case .ledger:   pattern(PatternTexture.ledger)
                case .halftone: pattern(PatternTexture.halftone)
                }
            }
        }
        .ignoresSafeArea()
        .onAppear { drift = true }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    /// The pools, and the one background that changes what is in them.
    ///
    /// **Ambient**: the upper pool carries the accent, the lower one the ink.
    /// Two accent pools tinted the whole page and read as a coloured background
    /// rather than as light; one does the work — the app glows from the top
    /// corner and settles back to neutral. The accent pool runs hotter (0.09
    /// against 0.04) because it is a hue rather than the ink: at the ink's
    /// opacity a saturated colour blurred to radius 90 is below the threshold
    /// where the eye reads it as coloured at all.
    ///
    /// **Aurora** replaces the neutral pool with two more of the palette's own
    /// blues and adds a third, so the ground is lit from three corners instead
    /// of glowing from one. It is the same geometry and the same rates — the
    /// only thing that changes is what the pools are made of, which is why it
    /// costs nothing over the default.
    ///
    /// Two rates, and that is the whole depth cue: the near pool tracks the
    /// page at 0.20 and the far one at 0.09, so they separate as you scroll and
    /// the page reads as glass over something rather than as a flat ground with
    /// circles painted on it. They travel *with* the content, never against it.
    /// Against reads as the background sliding, which the eye reports as a bug
    /// in the scroll.
    @ViewBuilder
    private func pools(aurora: Bool) -> some View {
        pool(size: 460, x: -120, y: -260, opacity: 0.09, delay: 0,
             color: Palette.accent, rate: 0.20)
        pool(size: 380, x: 140, y: 300, opacity: aurora ? 0.07 : 0.04, delay: 3,
             color: aurora ? Palette.emphasis : Palette.textPrimary, rate: 0.09)
        if aurora {
            // The third is slowest and deepest, so the three separate as the
            // page moves rather than travelling as one wash.
            pool(size: 420, x: -80, y: 620, opacity: 0.06, delay: 6,
                 color: Palette.accentSoft, rate: 0.05)
        }
    }

    /// A tiled pattern, masked so it follows the ink: dark on a pale ground,
    /// pale on black, from one asset.
    ///
    /// **It does not parallax, and that is deliberate.** §5's rule is that the
    /// pools travel with the content because they sit *behind* glass, while the
    /// grain holds still because it is texture *on* the glass. A ruled grid or
    /// a dot field is the second kind — a grid sliding under the page reads as
    /// a rendering fault rather than as depth.
    private func pattern(_ tile: UIImage) -> some View {
        let alpha = AppBackground.current.patternOpacity
        return Rectangle()
            .fill(Palette.textPrimary)
            .mask {
                Image(uiImage: tile)
                    .resizable(resizingMode: .tile)
                    .luminanceToAlpha()
            }
            .opacity(scheme == .dark ? alpha.dark : alpha.light)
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
