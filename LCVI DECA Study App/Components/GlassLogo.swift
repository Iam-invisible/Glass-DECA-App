//
//  GlassLogo.swift
//  LCVI DECA Study App
//
//  The Glass logo: a glass award in three pieces. `Glass-Award/AppIcon.svg`
//  is the same drawing, so a change to one has to be made in both.
//

import SwiftUI

/// The logo on its own, as tall as it is told to be.
struct GlassLogo: View {
    var height: CGFloat = 28
    var ink: Color = .white
    /// The band down the right side.
    var quiet: Color = Palette.heroQuiet

    var body: some View {
        ZStack {
            AwardPiece(outline: AwardOutline.slab).fill(ink)
            AwardPiece(outline: AwardOutline.band).fill(quiet)
            AwardPiece(outline: AwardOutline.base).fill(ink)
        }
        .frame(width: height * AwardOutline.box.width / AwardOutline.box.height, height: height)
        .accessibilityHidden(true)
    }
}

/// The logo beside the name.
struct GlassWordmark: View {
    @ScaledMetric(relativeTo: .headline) private var height: CGFloat = 30

    var body: some View {
        HStack(spacing: height * 0.34) {
            GlassLogo(height: height)
            Text("Glass")
                .font(.custom(AppType.semibold, size: 24, relativeTo: .headline))
                .tracking(-0.6)
                .foregroundStyle(.white)
        }
        .accessibilityElement(children: .combine)
    }
}

private struct AwardPiece: Shape {
    let outline: Path

    func path(in rect: CGRect) -> Path {
        let box = AwardOutline.box
        let scale = min(rect.width / box.width, rect.height / box.height)
        return outline.applying(
            CGAffineTransform(translationX: rect.midX, y: rect.midY)
                .scaledBy(x: scale, y: scale)
                .translatedBy(x: -box.midX, y: -box.midY))
    }
}

/// The pieces in the icon's own 1024-point space. They are cut once with Core
/// Graphics, because `Path.intersection` needs iOS 17 (§8.29) and the
/// `CGPath` version is there from iOS 16.
private enum AwardOutline {
    static let slab = Path(cut(keepingLeft: true))
    static let band = Path(cut(keepingLeft: false))
    static let base = Path(rounded([(268, 786, 12), (756, 786, 12), (756, 884, 26), (268, 884, 26)]))
    static let box = slab.cgPath.boundingBoxOfPath.union(band.cgPath.boundingBoxOfPath)
        .union(base.cgPath.boundingBoxOfPath)

    /// The whole slab, with its top sloping up to the right.
    private static let glass = rounded([(268, 230, 46), (756, 146, 46), (756, 750, 12), (268, 750, 12)])

    private static func cut(keepingLeft: Bool) -> CGPath {
        let side = CGMutablePath()
        side.addPath(sweep)
        side.addLine(to: CGPoint(x: keepingLeft ? 218 : 806, y: 810))
        side.addLine(to: CGPoint(x: keepingLeft ? 218 : 806, y: 66))
        side.closeSubpath()
        let gap = sweep.copy(strokingWithWidth: 36, lineCap: .butt, lineJoin: .miter, miterLimit: 10)
        return glass.intersection(side).subtracting(gap)
    }

    /// The curve of the band, run past the slab at both ends.
    private static var sweep: CGPath {
        let path = CGMutablePath()
        path.move(to: CGPoint(x: 618, y: 66))
        path.addLine(to: CGPoint(x: 618, y: 146))
        path.addCurve(to: CGPoint(x: 426, y: 750),
                      control1: CGPoint(x: 616, y: 387.6), control2: CGPoint(x: 502.8, y: 605))
        path.addLine(to: CGPoint(x: 396, y: 810))
        return path
    }

    private static func rounded(_ corners: [(x: CGFloat, y: CGFloat, radius: CGFloat)]) -> CGPath {
        let path = CGMutablePath()
        let points = corners.map { CGPoint(x: $0.x, y: $0.y) }
        let last = points[points.count - 1]
        path.move(to: CGPoint(x: (last.x + points[0].x) / 2, y: (last.y + points[0].y) / 2))
        for (i, corner) in corners.enumerated() {
            path.addArc(tangent1End: points[i], tangent2End: points[(i + 1) % points.count], radius: corner.radius)
        }
        path.closeSubpath()
        return path
    }
}
