//
//  AmbientTexture.swift
//  LCVI DECA Study App
//
//  Low-cost screen backgrounds built with SwiftUI and Core Graphics. Static
//  blurred pools sit behind the content; one tiled grain layer sits above it.
//

import SwiftUI
import UIKit

// MARK: - Grain

enum GrainTexture {
    /// Small enough to cache, large enough to hide the repeating tile.
    private static let side = 128

    /// Full-range monochrome noise generated once and used as a luminance mask.
    static let image: UIImage = {
        // The context owns its buffer and the noise is written straight into
        // it. It used to be handed `&pixels`, a pointer Swift only promises
        // for the length of the initialiser call, and `makeImage()` read
        // through it afterwards.
        let space = CGColorSpaceCreateDeviceRGB()
        guard let context = CGContext(data: nil,
                                      width: side,
                                      height: side,
                                      bitsPerComponent: 8,
                                      bytesPerRow: side * 4,
                                      space: space,
                                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue),
              let data = context.data
        else { return UIImage() }

        let rowBytes = context.bytesPerRow
        let pixels = data.bindMemory(to: UInt8.self, capacity: rowBytes * side)
        var generator = SystemRandomNumberGenerator()
        for y in 0..<side {
            for x in 0..<side {
                let i = y * rowBytes + x * 4
                let v = UInt8.random(in: 0...255, using: &generator)
                pixels[i] = v
                pixels[i + 1] = v
                pixels[i + 2] = v
                pixels[i + 3] = 255
            }
        }

        guard let cgImage = context.makeImage() else { return UIImage() }
        return UIImage(cgImage: cgImage)
    }()
}

/// Tiled grain that masks `textPrimary`, producing visible specks in both schemes.
struct GrainOverlay: View {
    /// Dark mode uses slightly stronger grain.
    @Environment(\.colorScheme) private var scheme

    /// Reduce Transparency disables the screen-wide overlay.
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

/// Cosmetic background layer selected in the Shop. Options do not recolour the
/// canvas, so card contrast remains unchanged. `UserSettings` sets `current`.
///
/// **The strengths are measured, and the limits are text on the ground and
/// dark-mode card edges.** Cards are opaque, so nothing here can reach text on
/// a card. What it can reach is text drawn straight on the page, and in dark
/// mode the 1.15:1 step that is the only thing separating a card from black.
/// The first build kept every mark under 7% ink and nobody could tell the four
/// apart: a ledger line measured ΔE 3.3 against the canvas, Aurora differed
/// from Ambient by 2.1–2.5, and the grain's own noise is 1.3–2.0.
enum AppBackground: String, CaseIterable, Identifiable {
    /// Two neutral pools and grain; what the app has always drawn.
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

    /// Opacity of `textPrimary` at a mark's fully covered pixel.
    ///
    /// Set by the text on the ground. On the darkest mark pixel `textSecondary`
    /// reads 4.95:1 in light and 5.50:1 in dark, and accent text 5.42 and 5.01,
    /// against a 4.5 floor. A mark now measures ΔE 13.4 light and 18.3 dark,
    /// up from 3.3–4.4. Dark mode takes more because its ground has more
    /// headroom above `textSecondary`'s floor than the light canvas has below.
    var patternOpacity: (dark: Double, light: Double) {
        switch self {
        case .ledger, .halftone: return (0.19, 0.16)
        default:                 return (0, 0)
        }
    }

    /// One blurred pool of colour behind the page.
    struct Pool {
        let color: Color
        let opacity: (light: Double, dark: Double)
        let size: CGFloat
        /// Offset of the centre from the middle of the screen.
        let x: CGFloat
        let y: CGFloat
        let blur: CGFloat
        /// Parallax rate against the scroll. Different rates are what separate
        /// the pools as the page moves.
        let rate: CGFloat
        let delay: Double
    }

    // Aurora's pools are the palette's three blues (sky 0x61A1D7, royal
    // 0x2A71B9, deep 0x0F487C), spelled out rather than taken from
    // `Palette.accent`, which changes its hue between schemes, and turned to
    // the theme by `themed` like every other palette colour.

    /// Ambient is untouched: it is what every student who never visits the
    /// Shop has always had.
    ///
    /// **Aurora is capped by brightness in dark mode and by nothing but text in
    /// light.** A dark pool bright enough to see passes through the card's own
    /// luminance on its way down, and wherever it does a card's edge vanishes:
    /// modelled over the content column, any Aurora brighter than Ambient's
    /// shipped pool put 22–64% of it under a 1.05:1 card step. So each dark
    /// pool peaks at that shipped pool's luminance (0.0043, a 1.056 step) and
    /// the difference is carried by hue instead. Blue costs almost nothing in
    /// luminance, so deep reaches ΔE 8.7 at the same brightness where sky only
    /// reaches 5.0. Dark Aurora now differs from Ambient by ΔE 8.8 at its peak
    /// (was 2.3) with no card edge under 1.05. Light has no such trap, since
    /// darkening the canvas only widens the card step, and there it differs by
    /// 13.3 (was 2.8) with `textSecondary` at 5.15 or better everywhere.
    ///
    /// Three corners that can be seen at once: the old third pool sat at 620pt
    /// below centre, which put it off the bottom of every phone.
    var pools: [Pool] {
        switch self {
        case .ambient:
            return [
                Pool(color: Palette.accent, opacity: (0.09, 0.09), size: 460,
                     x: -120, y: -260, blur: 90, rate: 0.20, delay: 0),
                Pool(color: Palette.textPrimary, opacity: (0.04, 0.04), size: 380,
                     x: 140, y: 300, blur: 90, rate: 0.09, delay: 3),
            ]
        case .aurora:
            return [
                Pool(color: Color(lightHex: themed(0x0F487C), darkHex: themed(0x61A1D7)), opacity: (0.20, 0.085),
                     size: 420, x: -140, y: -300, blur: 80, rate: 0.20, delay: 0),
                Pool(color: Color(lightHex: themed(0x2A71B9), darkHex: themed(0x2A71B9)), opacity: (0.20, 0.12),
                     size: 400, x: 160, y: 40, blur: 80, rate: 0.09, delay: 3),
                Pool(color: Color(lightHex: themed(0x61A1D7), darkHex: themed(0x0F487C)), opacity: (0.34, 0.21),
                     size: 420, x: -150, y: 380, blur: 80, rate: 0.05, delay: 6),
            ]
        case .ledger, .halftone:
            return []
        }
    }
}

// MARK: - Tiled patterns

/// Ledger and halftone patterns: one tiled alpha mask over `textPrimary`, so a
/// single tile works in both schemes.
enum PatternTexture {

    /// A clear tile with its marks in white at the share of full strength each
    /// carries. Masking by alpha rather than by luminance means a mark drawn at
    /// 0.6 is exactly 0.6 of the pattern's opacity, with no colour-space
    /// conversion in between, which is what lets the ledger draw two weights of
    /// rule in one layer. Rendered at 3× so a 2/3pt rule is two whole pixels.
    private static func tile(side: CGFloat, _ draw: (CGContext) -> Void) -> UIImage {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 3
        format.opaque = false
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: side, height: side), format: format)
        return renderer.image { draw($0.cgContext) }
    }

    /// A minor rule's strength as a share of a major rule's.
    private static let minorShare: CGFloat = 0.6

    /// Ruled paper: a 1pt rule every 88pt, and 2/3pt rules at the quarters
    /// between. The two weights are what make it read as a ledger rather than
    /// a grid, and 88 keeps the old 44pt rhythm on every other minor rule.
    static let ledger: UIImage = ledgerTile(cell: 88, major: 1, minor: 2.0 / 3.0, divisions: 4)

    /// Two dots per tile on the diagonal: the 45° screen a printed halftone
    /// uses, with neighbours 9.9pt apart.
    static let halftone: UIImage = halftoneTile(cell: 14, dot: 2.2)

    private static func ledgerTile(cell: CGFloat, major: CGFloat, minor: CGFloat,
                                   divisions: Int) -> UIImage {
        tile(side: cell) { cg in
            // Minor rules stop short of the major ones, so no pixel is drawn
            // by both and no crossing comes out darker than either rule.
            let inner = cell - major
            if divisions > 1 {
                let step = cell / CGFloat(divisions)
                for i in 1..<divisions {
                    let at = step * CGFloat(i)
                    cg.addRect(CGRect(x: at - minor, y: 0, width: minor, height: inner))
                    cg.addRect(CGRect(x: 0, y: at - minor, width: inner, height: minor))
                }
                // One fill for every minor rule, so their crossings are covered
                // once rather than stacking to a darker dot.
                cg.setFillColor(UIColor(white: 1, alpha: minorShare).cgColor)
                cg.fillPath()
            }
            cg.addRect(CGRect(x: 0, y: inner, width: cell, height: major))
            cg.addRect(CGRect(x: inner, y: 0, width: major, height: inner))
            cg.setFillColor(UIColor.white.cgColor)
            cg.fillPath()
        }
    }

    private static func halftoneTile(cell: CGFloat, dot: CGFloat) -> UIImage {
        tile(side: cell) { cg in
            cg.setFillColor(UIColor.white.cgColor)
            for centre in [cell * 0.25, cell * 0.75] {
                cg.fillEllipse(in: CGRect(x: centre - dot / 2, y: centre - dot / 2,
                                          width: dot, height: dot))
            }
        }
    }

    /// Preview tiles are cached by pattern and frame width.
    private static var previewCache: [String: UIImage] = [:]

    /// The real tile as a scale model of a 375pt screen at `width`. Two floors
    /// stop it turning to mush in a 46pt row: dots no closer than 3.5pt, and
    /// minor rules dropped once they would sit under 4pt apart, leaving the
    /// major grid, which is what identifies the ledger at that size.
    static func previewTile(_ background: AppBackground, width: CGFloat) -> UIImage? {
        let scale = width / 375
        let key = "\(background.rawValue)-\(Int(width))"
        if let cached = previewCache[key] { return cached }

        let image: UIImage
        switch background {
        case .ledger:
            let cell = max(10, 88 * scale)
            let minorFits = cell / 4 >= 4
            image = ledgerTile(cell: cell,
                               major: max(0.45, scale),
                               minor: max(0.45, 2.0 / 3.0 * scale),
                               divisions: minorFits ? 4 : 1)
        case .halftone:
            image = halftoneTile(cell: max(5, 14 * scale), dot: max(1.05, 2.2 * scale))
        default:
            return nil
        }

        previewCache[key] = image
        return image
    }
}

// MARK: - Preview

/// Shop preview of a background, derived from the same `pools` and
/// `patternOpacity` the app draws, so a preview cannot drift from what the
/// student gets.
///
/// Pools are placed by hand rather than scaled, because Aurora's three corners
/// cannot read as three corners if each pool covers the whole box, and they
/// carry a boost that is the same for every background, so the difference
/// between two rows is the real difference. Patterns are literal in the large
/// preview card and boosted in the 46pt row, where their rules are scaled to
/// under half a point.
struct AmbientPreview: View {
    let background: AppBackground

    @Environment(\.colorScheme) private var scheme

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            let row = w < 120

            ZStack {
                Palette.canvas

                ForEach(Array(background.pools.enumerated()), id: \.offset) { index, pool in
                    let spot = placement(index, w: w, h: h)
                    let real = scheme == .dark ? pool.opacity.dark : pool.opacity.light
                    Circle()
                        .fill(pool.color)
                        .frame(width: spot.size, height: spot.size)
                        .blur(radius: spot.blur)
                        .opacity(min(0.55, real * (row ? 2.3 : 1.5)))
                        .offset(x: spot.x, y: spot.y)
                }

                if let tile = PatternTexture.previewTile(background, width: w) {
                    let alpha = background.patternOpacity
                    Rectangle()
                        .fill(Palette.textPrimary)
                        .mask { Image(uiImage: tile).resizable(resizingMode: .tile) }
                        .opacity((scheme == .dark ? alpha.dark : alpha.light) * (row ? 1.6 : 1))
                }
            }
            .frame(width: w, height: h)
            .clipped()
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    /// Where pool `index` sits in the preview frame. Ambient keeps its two
    /// opposite corners; Aurora's three follow the real layout: top-left,
    /// right, bottom-left.
    private func placement(_ index: Int, w: CGFloat, h: CGFloat)
        -> (size: CGFloat, x: CGFloat, y: CGFloat, blur: CGFloat) {
        switch (background, index) {
        case (.ambient, 0): return (w * 0.84, -w * 0.27, -h * 0.31, w * 0.16)
        case (.ambient, _): return (w * 0.68,  w * 0.30,  h * 0.33, w * 0.16)
        case (_, 0):        return (w * 0.62, -w * 0.32, -h * 0.34, w * 0.13)
        case (_, 1):        return (w * 0.58,  w * 0.34,  h * 0.02, w * 0.13)
        default:            return (w * 0.62, -w * 0.30,  h * 0.36, w * 0.13)
        }
    }
}

// MARK: - The canvas

/// Shared canvas with soft colour pools, optional patterns and grain.
struct AmbientTexture: View {
    /// How far the page has scrolled; 0 at rest, negative travelling up. Fed
    /// by `appCanvas()` from `ScrollOffsetKey`, the same preference the status
    /// bar scrim already reads.
    var scroll: CGFloat = 0

    @Environment(\.glassReduceMotion) private var reduceMotion

    /// The pools are blurred translucency behind every screen in the app.
    /// Reduce Transparency drops them to the flat ground, which is what the
    /// setting asks for and also spares an iPhone 8 the blurred layers.
    @Environment(\.glassReduceTransparency) private var reduceTransparency

    /// Pools and patterns both take a per-scheme strength.
    @Environment(\.colorScheme) private var scheme

    @State private var drift = false

    var body: some View {
        // The pools are an overlay on the ground, not siblings of it in a
        // ZStack, and that is load-bearing. They are fixed-size circles up to
        // 460pt across, wider than a 402pt iPhone Pro, and a ZStack reports
        // the union of its children — so the ground came out 460 wide. Where
        // it sits beside the tab content in `RootView`'s ZStack, that union is
        // what the content was then laid out in: every page 460 wide and
        // starting 29pt off the left edge, cut off on a Pro and 10pt too wide
        // each side on a Pro Max. Plain Background removed the pools, which is
        // why switching it on appeared to pull the margins in. An overlay is
        // sized by what it sits on and can never widen it.
        Palette.canvas
            .overlay {
                if !reduceTransparency {
                    let background = AppBackground.current
                    ZStack {
                        ForEach(Array(background.pools.enumerated()), id: \.offset) { _, spec in
                            pool(spec)
                        }
                        switch background {
                        case .ledger:   pattern(PatternTexture.ledger)
                        case .halftone: pattern(PatternTexture.halftone)
                        case .ambient, .aurora: EmptyView()
                        }
                    }
                }
            }
            .ignoresSafeArea()
        .onAppear { drift = true }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    /// Tiled pattern that follows the ink colour and stays fixed while content moves.
    private func pattern(_ tile: UIImage) -> some View {
        let alpha = AppBackground.current.patternOpacity
        return Rectangle()
            .fill(Palette.textPrimary)
            .mask { Image(uiImage: tile).resizable(resizingMode: .tile) }
            .opacity(scheme == .dark ? alpha.dark : alpha.light)
    }

    private func pool(_ spec: AppBackground.Pool) -> some View {
        // Clamped, because a long screen scrolls further than the pool has
        // room to travel: past about 140pt it has left the frame entirely and
        // the ground goes flat for the rest of the page.
        let travel = max(-140, min(140, scroll * spec.rate))
        return Circle()
            .fill(spec.color.opacity(scheme == .dark ? spec.opacity.dark : spec.opacity.light))
            .frame(width: spec.size, height: spec.size)
            .blur(radius: spec.blur)
            .offset(x: spec.x + (drift ? 18 : -18),
                    y: spec.y + (drift ? -22 : 22))
            .animation(reduceMotion ? nil
                       : .easeInOut(duration: 24).repeatForever(autoreverses: true).delay(spec.delay),
                       value: drift)
            // The parallax is a second `offset`, outside the drift's animation,
            // and it has to be. It used to be added into the drift's own offset,
            // and a change to an animating value that arrives without an
            // animation cancels the one in flight: the first scroll on every
            // page killed the drift and snapped each pool to the end of it, up
            // to 36pt sideways and 44pt down, and nothing moved it again. That
            // is a twitch on the first scroll and never after.
            //
            // No animation of its own, either. It has to track the finger frame
            // for frame. A spring here makes the background lag the content,
            // which reads as the page being made of two things stuck together.
            .offset(y: reduceMotion ? 0 : travel)
    }
}
