//
//  GlassLogo.swift
//  LCVI DECA Study App
//
//  The Glass logo, a glass award in three pieces, and the name in letters
//  drawn to match. `Glass-Award` holds the same drawings as SVG, so a change to
//  one has to be made in both.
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
            LogoPiece(outline: AwardOutline.slab, box: AwardOutline.box).fill(ink)
            LogoPiece(outline: AwardOutline.band, box: AwardOutline.box).fill(quiet)
            LogoPiece(outline: AwardOutline.base, box: AwardOutline.box).fill(ink)
        }
        .frame(width: height * AwardOutline.box.width / AwardOutline.box.height, height: height)
        .accessibilityHidden(true)
    }
}

/// The logo beside the name, on the blue.
struct GlassWordmark: View {
    @ScaledMetric(relativeTo: .headline) private var scaled: CGFloat = 30

    var body: some View {
        // Past 72 the pair is wider than the smallest phone.
        let height = min(scaled, 72)
        HStack(spacing: height * 0.169) {
            GlassLogo(height: height)
            GlassLettering(height: height * 0.782)
        }
        .foregroundStyle(.white)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Glass")
    }
}

/// "Glass" in letters drawn for the name: solid blocks opened by thin cuts.
/// Only for the name. Everything else is set in Manrope.
struct GlassLettering: View {
    /// The height of the G and the l.
    var height: CGFloat = 24

    var body: some View {
        let box = LetterOutline.box
        LogoPiece(outline: LetterOutline.word, box: box)
            .frame(width: height * box.width / box.height, height: height)
            .accessibilityHidden(true)
    }
}

private struct LogoPiece: Shape {
    let outline: Path
    let box: CGRect

    func path(in rect: CGRect) -> Path {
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
enum AwardOutline {
    static let slab = Path(cut(keepingLeft: true))
    static let band = Path(cut(keepingLeft: false))
    static let baseTop: CGFloat = 786
    static let base = Path(rounded([(268, 786, 12), (756, 786, 12), (756, 884, 26), (268, 884, 26)]))
    static let box = slab.cgPath.boundingBoxOfPath.union(band.cgPath.boundingBoxOfPath)
        .union(base.cgPath.boundingBoxOfPath)

    /// The whole slab, with its top sloping up to the right.
    static let glass = Path(rounded([(268, 230, 46), (756, 146, 46), (756, 750, 12), (268, 750, 12)]))
    /// The space between the slab and the band.
    static let gap = Path(sweep.copy(strokingWithWidth: 36, lineCap: .butt, lineJoin: .miter, miterLimit: 10))

    private static func cut(keepingLeft: Bool) -> CGPath {
        let side = CGMutablePath()
        side.addPath(sweep)
        side.addLine(to: CGPoint(x: keepingLeft ? 218 : 806, y: 810))
        side.addLine(to: CGPoint(x: keepingLeft ? 218 : 806, y: 66))
        side.closeSubpath()
        return glass.cgPath.intersection(side).subtracting(gap.cgPath)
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
}

/// The five letters, one after another, with the G and the l 556 tall.
enum LetterOutline {
    /// A letter as the Logo intro shows it: a solid block, then its cuts.
    struct Letter {
        /// Where the letter starts along the word.
        let x: CGFloat
        let outline: Path
        let block: Path
        let cuts: [Cut]
    }

    /// One cut. `hole` is what it takes out, uncovered along `guide`.
    struct Cut {
        let hole: Path
        let guide: Path
        let width: CGFloat
    }

    static let letters: [Letter] = {
        let g = Self.g(), l = Self.l(), a = Self.a(), s = Self.s()
        let gBlock = rounded([(0, 0, 113), (600, 0, 113), (600, 556, 113), (0, 556, 113)])
        let aBlock = rounded([(0, 96, 84), (470, 96, 100), (470, 556, 30), (0, 556, 100)])
        let sBlock = rounded([(0, 96, 100), (440, 96, 84), (440, 556, 100), (0, 556, 84)])
        let gCuts = [cut(CGRect(x: 100, y: 100, width: 560, height: 360), from: g, width: 138,
                         along: [(660, 180), (194, 180), (194, 376), (480, 376)])]
        let aCuts = [cut(CGRect(x: -80, y: 96, width: 430, height: 280), from: a, width: 280,
                         along: [(-80, 236), (350, 236)]),
                     cut(CGRect(x: 130, y: 377, width: 210, height: 77), from: a, width: 80,
                         along: [(130, 415), (340, 415)])]
        let sCuts = [cut(CGRect(x: 100, y: 96, width: 420, height: 280), from: s, width: 280,
                         along: [(520, 236), (100, 236)]),
                     cut(CGRect(x: -80, y: 278, width: 400, height: 278), from: s, width: 278,
                         along: [(-80, 417), (320, 417)])]
        return [Letter(x: 0, outline: Path(g), block: Path(gBlock), cuts: gCuts),
                Letter(x: 666, outline: Path(l), block: Path(l), cuts: []),
                Letter(x: 882, outline: Path(a), block: Path(aBlock), cuts: aCuts),
                Letter(x: 1418, outline: Path(s), block: Path(sBlock), cuts: sCuts),
                Letter(x: 1917.4, outline: Path(s), block: Path(sBlock), cuts: sCuts)]
    }()

    static let word = letters.reduce(into: Path()) { word, letter in
        word.addPath(letter.outline, transform: CGAffineTransform(translationX: letter.x, y: 0))
    }
    static let box = word.cgPath.boundingBoxOfPath

    private static func cut(_ area: CGRect, from letter: CGPath, width: CGFloat,
                            along points: [(x: CGFloat, y: CGFloat)]) -> Cut {
        var guide = Path()
        guide.addLines(points.map { CGPoint(x: $0.x, y: $0.y) })
        return Cut(hole: Path(CGPath(rect: area, transform: nil).subtracting(letter)), guide: guide, width: width)
    }

    private static func g() -> CGPath {
        rounded([(0, 0, 113), (600, 0, 113), (600, 136, 23), (150, 136, 104), (150, 420, 104), (450, 420, 20),
                 (450, 332, 20), (238, 332, 20), (238, 224, 20), (600, 224, 23), (600, 556, 113), (0, 556, 113)])
    }

    private static func l() -> CGPath {
        rounded([(0, 0, 36), (150, 0, 36), (150, 556, 36), (0, 556, 36)])
    }

    // The a and the s start at 96, and are three strokes of 104 with cuts of 74.
    private static func a() -> CGPath {
        let body = rounded([(470, 96, 100), (470, 556, 30), (0, 556, 100), (0, 274, 98.8), (330, 274, 18),
                            (330, 200, 34), (0, 200, 19), (0, 96, 84)])
        return body.subtracting(rounded([(140, 378, 20), (330, 378, 20), (330, 452, 20), (140, 452, 20)]))
    }

    private static func s() -> CGPath {
        rounded([(0, 96, 100), (440, 96, 84), (440, 200, 19), (140, 200, 30), (140, 274, 30), (440, 274, 98.8),
                 (440, 556, 100), (0, 556, 84), (0, 452, 19), (300, 452, 30), (300, 378, 30), (0, 378, 98.8)])
    }
}

/// A closed outline with its own radius at each corner. The edge from the last
/// corner back to the first needs some straight line at its middle.
private func rounded(_ corners: [(x: CGFloat, y: CGFloat, radius: CGFloat)]) -> CGPath {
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
