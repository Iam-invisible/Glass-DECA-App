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

    /// Structured patterns use less opacity than irregular grain.
    var patternOpacity: (dark: Double, light: Double) {
        switch self {
        case .ledger:   return (0.055, 0.040)
        case .halftone: return (0.065, 0.045)
        default:        return (0, 0)
        }
    }

    /// Reference width used to scale Shop previews.
    static let previewReferenceWidth: CGFloat = 375

    /// Tile geometry for a scaled preview. Minimums keep small halftone dots legible.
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

/// Ledger and halftone patterns use one tiled luminance mask in both schemes.
enum PatternTexture {

    /// Renders at 3× so the grid can use sub-point hairlines.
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

    /// Preview tiles are cached by pattern, pitch, and line size.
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

/// Shop preview of a background. Pools and pattern tiles are scaled so each
/// option remains distinct at row size.
struct AmbientPreview: View {
    let background: AppBackground

    @Environment(\.colorScheme) private var scheme

    /// Geometry is relative to the frame so rows and larger previews share it.
    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height

            ZStack {
                Palette.canvas

                switch background {
                // Ambient uses one accent pool and one neutral pool.
                case .ambient:
                    blob(w * 0.84, x: -w * 0.27, y: -h * 0.31, opacity: 0.21,
                         color: Palette.accent, blur: w * 0.16)
                    blob(w * 0.68, x:  w * 0.30, y:  h * 0.33, opacity: 0.17,
                         color: Palette.textPrimary, blur: w * 0.16)

                // Aurora uses three coloured corner pools.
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

    /// Raises pattern opacity at preview size so ledger and halftone remain visible.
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

/// Shared canvas with soft colour pools, optional patterns and grain.
struct AmbientTexture: View {
    /// How far the page has scrolled; 0 at rest, negative travelling up. Fed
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

    /// Blurred colour pools with different scroll rates. Aurora adds a third
    /// pool and swaps the neutral lower colour for palette blues.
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

    /// Tiled pattern that follows the ink colour and stays fixed while content moves.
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
            // animation of its own. It has to track the finger frame for
            // frame. A spring here makes the background lag the content, which
            // reads as the page being made of two things stuck together.
            .offset(x: x + (drift ? 18 : -18),
                    y: y + (drift ? -22 : 22) + (reduceMotion ? 0 : travel))
            .animation(reduceMotion ? nil
                       : .easeInOut(duration: 24).repeatForever(autoreverses: true).delay(delay),
                       value: drift)
    }
}
