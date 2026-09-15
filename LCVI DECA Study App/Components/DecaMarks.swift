//
//  DecaMarks.swift
//  LCVI DECA Study App
//
//  The diamond, and the places it is spent.
//
//  Every surface in this app was a rounded rectangle, which is why a DECA
//  palette on it still read as a premium study app painted blue. Shape carries
//  more identity than colour does — a student recognises a silhouette across a
//  room and has to look twice at a hex value — and the silhouette of this
//  activity is a diamond.
//
//  ⚠️ **The rule is: a diamond is punctuation here, never identity.**
//
//  Two things follow from it, and both are load-bearing rather than cautious.
//
//  First, this file must never draw four diamonds arranged into a larger
//  diamond. That composition is DECA's registered mark, and reproducing it is a
//  different act from sharing a shape with it — a single diamond is generic
//  geometry that predates every organisation using it.
//
//  Second, and the reason the emblem slots do *not* use one: a mark stops being
//  punctuation the moment it is the biggest thing on the card and sits where a
//  logo would sit. So the diamond appears at 6–11pt as a bullet, a rule break,
//  a tab indicator and a progress head — a dozen quiet places — and the badge
//  on the focus card and the competition strip is a plain circular plate
//  carrying the *cluster's own* glyph. A 48pt diamond in that slot read as an
//  emblem somebody had designed, which is exactly the thing to stay away from.
//
//  §9 item 3 tracks the app's trademark exposure and the app ships a
//  non-affiliation disclaimer. Looking like DECA's own app is precisely what
//  that disclaimer exists to deny.
//
//  The corners are rounded rather than sharp. A true rhombus in a UI built
//  entirely from continuous corners reads as a foreign object — and at plate
//  sizes its points are sharp enough to look like a warning sign.
//

import SwiftUI

// MARK: - The shape

/// A diamond with softened corners.
///
/// Built as a path rather than a rotated `RoundedRectangle` because a rotated
/// square has to be scaled by 1/√2 to stay inside its frame, which leaves the
/// caller reasoning about two transforms to place one shape. This fills the
/// rect it is given, so it behaves like every other `Shape` in the app.
///
/// `cornerFraction` is a fraction of the shorter *edge*, not of the frame, so
/// a wide diamond and a tall one round by the same visual amount.
struct DecaDiamond: InsettableShape {
    var cornerFraction: CGFloat = 0.18
    /// Set by `strokeBorder`, which is the only thing that should touch it.
    /// Without `InsettableShape` conformance a stroked diamond is drawn
    /// centred on its path and spills half a line width outside the frame.
    var inset: CGFloat = 0

    func inset(by amount: CGFloat) -> DecaDiamond {
        var copy = self
        copy.inset += amount
        return copy
    }

    func path(in bounds: CGRect) -> Path {
        // A diamond's edges are diagonal, so insetting the *frame* by the line
        // width under-insets the shape: the perpendicular distance from a
        // sloped edge to the frame is shorter than the frame's own inset. For
        // a square diamond the edges sit at 45°, so the frame has to come in
        // by √2 times the wanted inset for the outline to move by the inset.
        let rect = bounds.insetBy(dx: inset * 1.4142, dy: inset * 1.4142)
        let points = [
            CGPoint(x: rect.midX, y: rect.minY),   // top
            CGPoint(x: rect.maxX, y: rect.midY),   // right
            CGPoint(x: rect.midX, y: rect.maxY),   // bottom
            CGPoint(x: rect.minX, y: rect.midY)    // left
        ]

        var path = Path()
        guard rect.width > 0, rect.height > 0 else { return path }

        // Clamped at 0.5: past halfway along an edge the two corner curves of
        // one edge overlap and the outline folds through itself.
        let t = min(max(cornerFraction, 0), 0.5)
        guard t > 0.001 else {
            path.addLines(points)
            path.closeSubpath()
            return path
        }

        for index in points.indices {
            let current = points[index]
            let next = points[(index + 1) % points.count]
            let previous = points[(index + points.count - 1) % points.count]

            let entry = CGPoint(x: current.x + (previous.x - current.x) * t,
                                y: current.y + (previous.y - current.y) * t)
            let exit = CGPoint(x: current.x + (next.x - current.x) * t,
                               y: current.y + (next.y - current.y) * t)

            if index == 0 { path.move(to: entry) } else { path.addLine(to: entry) }
            // The vertex itself is the control point, so the curve is tangent
            // to both edges and the join is invisible.
            path.addQuadCurve(to: exit, control: current)
        }
        path.closeSubpath()
        return path
    }
}

// MARK: - Bullet

/// The app's punctuation mark: a small filled diamond.
///
/// Used where a design would otherwise reach for a dot or a dash — between the
/// two halves of a rule, ahead of a section title, as the separator inside a
/// stat strip. It is deliberately small. The diamond earns its identity by
/// appearing in a dozen quiet places rather than once at 44pt, which is the
/// difference between a motif and a mascot.
struct DiamondBullet: View {
    var size: CGFloat = 7
    var color: Color = Palette.accent
    /// Hollow reads as "not yet", filled as "now". Used by the step pips.
    var isFilled: Bool = true

    var body: some View {
        Group {
            if isFilled {
                DecaDiamond(cornerFraction: 0.22).fill(color)
            } else {
                DecaDiamond(cornerFraction: 0.22)
                    .strokeBorder(color, lineWidth: max(1, size * 0.18))
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

// MARK: - Plate

/// The badge on a card: liquid metal in a circle, carrying the cluster's glyph.
///
/// **Deliberately not a diamond** — see the rule at the top of this file. This
/// sits where a logo sits, so it stays a neutral container and lets the glyph
/// inside it carry the meaning. What it replaced was `MetalOrb`, which was the
/// same metal with *nothing* in it: a beautiful object that said nothing, on
/// the one card the home screen opens with.
struct ClusterPlate: View {
    var systemImage: String
    var tone: MetalTone = .steel
    var size: CGFloat = 48
    /// Drawn over the metal. Defaults to the ground so it reads on either ramp.
    var glyphColor: Color = Palette.canvas

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var turning = false

    var body: some View {
        ZStack {
            Circle()
                .fill(AngularGradient(gradient: tone.ramp, center: .center))
                .rotationEffect(.degrees(turning ? 360 : 0))
                .animation(reduceMotion ? nil
                           : .linear(duration: 14).repeatForever(autoreverses: false),
                           value: turning)

            Circle()
                .strokeBorder(
                    LinearGradient(colors: [.white.opacity(0.8), .clear, .black.opacity(0.4)],
                                   startPoint: .topLeading, endPoint: .bottomTrailing),
                    lineWidth: max(1, size * 0.045))

            Image(systemName: systemImage)
                .font(.system(size: size * 0.42, weight: .semibold))
                .foregroundStyle(glyphColor)
                .shadow(color: .black.opacity(0.3), radius: 1, y: 0.5)
        }
        .frame(width: size, height: size)
        .clipShape(Circle())
        .shadow(color: Palette.shadow.opacity(0.35), radius: size * 0.12, y: size * 0.05)
        .onAppear { turning = true }
        .accessibilityHidden(true)
    }
}

// MARK: - Rules

/// A horizontal rule broken by a diamond — the app's section divider.
///
/// The rule fades out toward the diamond rather than butting into it. A
/// hairline meeting a solid shape at full strength looks like a join that
/// failed; a fade reads as one drawn object.
struct DiamondRule: View {
    var color: Color = Palette.stroke
    var diamond: Color = Palette.accent
    var size: CGFloat = 7

    var body: some View {
        HStack(spacing: 10) {
            rule(fadingToward: .trailing)
            DiamondBullet(size: size, color: diamond)
            rule(fadingToward: .leading)
        }
        .accessibilityHidden(true)
    }

    private func rule(fadingToward edge: HorizontalAlignment) -> some View {
        LinearGradient(colors: edge == .trailing ? [color, color.opacity(0)] : [color.opacity(0), color],
                       startPoint: .leading, endPoint: .trailing)
            .frame(height: 1)
            .frame(maxWidth: .infinity)
    }
}

// MARK: - Step pips

/// Diamonds as a progress read-out: filled behind, hollow ahead.
///
/// Capped at `maxVisible` because a 25-question mock would otherwise draw 25
/// marks into a row 340pt wide. Past the cap it falls back to a figure, which
/// is the honest thing a row of pips cannot do.
struct DiamondSteps: View {
    let total: Int
    let completed: Int
    var maxVisible: Int = 12
    var color: Color = Palette.accent

    var body: some View {
        Group {
            if total > maxVisible {
                Text("\(completed) of \(total)")
                    .font(.numeric(12, weight: .semibold))
                    .foregroundStyle(Palette.textSecondary)
            } else {
                HStack(spacing: 6) {
                    ForEach(0..<max(0, total), id: \.self) { index in
                        DiamondBullet(size: 7,
                                      color: index < completed ? color : Palette.strokeStrong,
                                      isFilled: index < completed)
                    }
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(completed) of \(total) done")
    }
}
