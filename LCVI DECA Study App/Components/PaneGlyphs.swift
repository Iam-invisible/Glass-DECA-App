//
//  PaneGlyphs.swift
//  LCVI DECA Study App
//
//  The four tab-bar marks, drawn rather than borrowed.
//
//  These are not SF Symbols. The reference's bar is carried by big chunky
//  geometric forms with fat rounded strokes — a pentagon, a cloud, a tray —
//  and an SF outline at that size reads as a filled shape with a hole in it
//  rather than as a drawn mark. §3 of the brief records a decision to keep SF
//  Symbols after a third-party *set* turned out to mix three construction
//  styles; drawing four shapes to one spec is the opposite problem, and the
//  consistency is the point.
//
//  One spec for all four, which is what makes them a family:
//
//  - Everything is built in a unit square and scaled, so optical size matches
//    regardless of the glyph's own proportions.
//  - Corners round by *stroking the path with a round join in its own colour*
//    rather than by constructing rounded polygons. That is the same trick the
//    intro's glass letterforms use (§8.17) — filling and stroking together
//    gives a rounded solid for free, where a hand-rolled rounded polygon means
//    arc maths at every vertex.
//  - Selected is solid, unselected is the same outline at a fat rounded stroke.
//    Nothing else changes, so the marks read as one object in two states.
//

import SwiftUI

enum PaneGlyph {
    case home, chart, tray, bloom

    /// The outer silhouette, in a 0…1 square.
    func outline(in rect: CGRect) -> Path {
        let w = rect.width, h = rect.height
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            CGPoint(x: rect.minX + x * w, y: rect.minY + y * h)
        }
        var path = Path()

        switch self {
        case .home:
            // A pentagon standing on its flat edge.
            path.move(to: p(0.50, 0.10))
            path.addLine(to: p(0.92, 0.41))
            path.addLine(to: p(0.76, 0.90))
            path.addLine(to: p(0.24, 0.90))
            path.addLine(to: p(0.08, 0.41))
            path.closeSubpath()

        case .chart:
            // Three columns, rising. Wider than they look like they need to be:
            // at 0.20 the bar was narrower than twice the stroke, so the
            // outlined state filled itself in and read as solid.
            let bars: [(CGFloat, CGFloat)] = [(0.04, 0.56), (0.37, 0.32), (0.70, 0.08)]
            for (x, top) in bars {
                path.addRect(CGRect(x: rect.minX + x * w,
                                    y: rect.minY + top * h,
                                    width: 0.26 * w,
                                    height: (0.90 - top) * h))
            }

        case .tray:
            // A rounded box — the reference's third mark.
            path.addRoundedRect(in: CGRect(x: rect.minX + 0.10 * w,
                                           y: rect.minY + 0.12 * h,
                                           width: 0.80 * w,
                                           height: 0.76 * h),
                                cornerSize: CGSize(width: 0.26 * w, height: 0.26 * h))

        case .bloom:
            // Six lobes on a ring — the same blobby family as the reference's
            // cloud, made symmetrical so it reads as a setting rather than
            // weather.
            // **The union's outline, traced by hand.** Stacking six ellipses
            // and stroking them draws every buried arc, and the mark comes out
            // as a ring of separate circles rather than one blobby form. There
            // is no `Path.union` below iOS 17, so the outer boundary is walked
            // directly: six centres on a ring sit exactly `ring` apart, so a
            // lobe radius of half that makes neighbours tangent, and the
            // silhouette is each lobe's outer arc between its two tangent
            // points.
            let c = p(0.5, 0.5)
            let ring = 0.30 * min(w, h)
            let lobe = ring / 2
            let n = 6
            func centre(_ i: Int) -> CGPoint {
                let a = CGFloat(i) / CGFloat(n) * 2 * .pi - .pi / 2
                return CGPoint(x: c.x + cos(a) * ring, y: c.y + sin(a) * ring)
            }
            for i in 0..<n {
                let here = centre(i)
                let prev = centre((i - 1 + n) % n)
                let next = centre((i + 1) % n)
                // Tangent points lie halfway to each neighbour, so their
                // bearings from this lobe are simply the bearings of the
                // neighbours themselves.
                let from = atan2(prev.y - here.y, prev.x - here.x)
                let to   = atan2(next.y - here.y, next.x - here.x)
                path.addArc(center: here, radius: lobe,
                            startAngle: .radians(Double(from)),
                            endAngle: .radians(Double(to)),
                            clockwise: true)
            }
            path.closeSubpath()
        }
        return path
    }

    /// Inner lines, drawn in **both** states — in the tint when outlined and in
    /// the bar's own ground when solid. Without one the tray is an empty box.
    func detail(in rect: CGRect) -> Path? {
        let w = rect.width, h = rect.height
        switch self {
        case .tray:
            var path = Path()
            path.move(to: CGPoint(x: rect.minX + 0.10 * w, y: rect.minY + 0.52 * h))
            path.addLine(to: CGPoint(x: rect.minX + 0.33 * w, y: rect.minY + 0.52 * h))
            path.addQuadCurve(to: CGPoint(x: rect.minX + 0.67 * w, y: rect.minY + 0.52 * h),
                              control: CGPoint(x: rect.minX + 0.50 * w, y: rect.minY + 0.76 * h))
            path.addLine(to: CGPoint(x: rect.minX + 0.90 * w, y: rect.minY + 0.52 * h))
            return path
        case .home, .chart, .bloom:
            return nil
        }
    }

    /// Multi-part marks need a lighter stroke or their gaps close up.
    var strokeScale: CGFloat {
        switch self {
        case .chart: return 0.58
        case .bloom: return 1
        case .home, .tray: return 1
        }
    }

    /// Punched out of the selected (solid) form. The reference's filled
    /// pentagon carries a small bar near its foot; without it a solid pentagon
    /// is just a blob.
    func notch(in rect: CGRect) -> Path? {
        let w = rect.width, h = rect.height
        switch self {
        case .home:
            return Path(roundedRect: CGRect(x: rect.minX + 0.38 * w,
                                            y: rect.minY + 0.66 * h,
                                            width: 0.24 * w,
                                            height: 0.11 * h),
                        cornerSize: CGSize(width: 0.055 * w, height: 0.055 * w))
        case .tray, .chart, .bloom:
            return nil
        }
    }
}

/// One mark, in one of its two states.
struct PaneGlyphView: View {
    let glyph: PaneGlyph
    let isSelected: Bool
    var size: CGFloat = 27
    var tint: Color
    /// The selected mark is struck from metal rather than filled flat. Only
    /// the selected one — four metal marks in a row is a toolbar of jewellery,
    /// and the whole point is that one of them is the live one.
    var metal: MetalTone? = nil

    /// Fat, like the reference's. 0.11 of the glyph box, which at 27pt is just
    /// under 3pt — heavy enough to hold its own against the solid mark beside
    /// it.
    private var stroke: CGFloat { size * 0.11 * glyph.strokeScale }

    var body: some View {
        Canvas { context, canvasSize in
            let rect = CGRect(origin: .zero, size: canvasSize).insetBy(dx: stroke, dy: stroke)
            let outline = glyph.outline(in: rect)
            let shading = GraphicsContext.Shading.color(tint)

            let pen = StrokeStyle(lineWidth: stroke, lineCap: .round, lineJoin: .round)

            if isSelected {
                // Fill *and* stroke with the same shading: the stroke's round
                // join is what rounds the corners of the solid form.
                let solid: GraphicsContext.Shading = metal.map {
                    .linearGradient($0.ramp,
                                    startPoint: CGPoint(x: rect.minX, y: rect.minY),
                                    endPoint: CGPoint(x: rect.maxX, y: rect.maxY))
                } ?? shading
                context.fill(outline, with: solid)
                context.stroke(outline, with: solid, style: pen)

                // Cut-outs are painted in the bar's own ground rather than
                // punched with `.destinationOut`, which would need a
                // transparency layer for one small shape.
                if let notch = glyph.notch(in: rect) {
                    context.fill(notch, with: .color(Palette.card))
                }
                if let detail = glyph.detail(in: rect) {
                    context.stroke(detail, with: .color(Palette.card), style: pen)
                }
            } else {
                context.stroke(outline, with: shading, style: pen)
                if let detail = glyph.detail(in: rect) {
                    context.stroke(detail, with: shading, style: pen)
                }
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}
