//
//  ThinkingMatrix.swift
//  LCVI DECA Study App
//
//  The AI loading indicator: nine dots on a 3×3 grid, arriving in a wave.
//
//  Written for Glass rather than borrowed. An earlier version of this file was
//  a port of a loader from an open-source set, which turned out to carry a
//  proprietary licence — permissive enough for use in a product, but with terms
//  about redistribution that a public repo has no business getting near. None
//  of that timing or geometry survives here.
//
//  Two decisions carry the whole thing, and both come from the app rather than
//  from what a loading indicator usually looks like:
//
//  **It travels along the app's light axis.** §5a fixes the light at the
//  top-right — `MetalTone`'s specular, `CardArt`'s gradient, `DayArc`'s glass,
//  and now the coin all agree on it. So the wave falls the way the light falls,
//  from the top-right corner to the bottom-left, on the anti-diagonal. A wave
//  that rippled out from the centre would be a second light source on a screen
//  that has already committed to one.
//
//  **The dots arrive rather than fade.** §5 spent a whole pass bringing damping
//  down — 0.78 → 0.64, 0.85 → 0.72 — because "a spring at 0.8+ is technically a
//  spring and reads as a fade; under about 0.7 the eye actually sees the thing
//  arrive". Every other small element in Glass overshoots and settles. A dot
//  that merely brightens would be the one thing in the app that does not, so
//  each one springs past its full size and comes back, the way `Motion.pop` and
//  `Motion.bubble` land everything else. That is also what separates this from
//  the genre it belongs to: dot loaders almost all animate opacity alone.
//
//  It is a `TimelineView` rather than nine delayed `withAnimation` calls. The
//  wave is one curve sampled at nine offsets, so expressing it as a clock and a
//  pure function is both smaller and exactly reproducible — and it makes Reduce
//  Motion free, since there is no animation to cancel, only a different
//  function to call.
//

import SwiftUI

struct ThinkingMatrix: View {
    var size: CGFloat = 18
    var tint: Color = Palette.textSecondary

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// Three dots and two gaps span the box, with the dots carrying most of it
    /// — at a wider gap nine dots stop reading as one object.
    private var dotSize: CGFloat { size * 0.28 }
    private var gap: CGFloat { size * 0.08 }

    var body: some View {
        Group {
            if reduceMotion {
                grid { Self.resting(front: $0) }
            } else {
                TimelineView(.animation) { context in
                    let t = context.date.timeIntervalSinceReferenceDate
                    grid { Self.state(at: t, front: $0) }
                }
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }

    private func grid(_ state: @escaping (Int) -> Dot) -> some View {
        VStack(spacing: gap) {
            ForEach(0..<3, id: \.self) { row in
                HStack(spacing: gap) {
                    ForEach(0..<3, id: \.self) { col in
                        let dot = state(Self.wavefront(row: row, col: col))
                        Circle()
                            .fill(tint)
                            .frame(width: dotSize, height: dotSize)
                            .scaleEffect(dot.scale)
                            .opacity(dot.opacity)
                    }
                }
            }
        }
    }
}

// MARK: - The wave

extension ThinkingMatrix {

    struct Dot {
        var scale: Double
        var opacity: Double
    }

    /// One arrival and release, start to start.
    ///
    /// Picked against the app's own tempo rather than by feel: `Motion.pop` and
    /// `Motion.bubble` both use a response near 0.3s, which is how long a small
    /// thing takes to land anywhere else in Glass. The arrival below occupies
    /// 30% of the cycle, so a 1.05s cycle puts it at ~0.32s and this lands at
    /// the same speed as a tab glyph taking the selection.
    private static let cycle: Double = 1.05

    /// The lag between one wavefront and the next, at a tenth of the cycle.
    ///
    /// There are five wavefronts across a 3×3 grid on the diagonal, so the wave
    /// crosses the whole matrix in `4 × step` — 0.42s, or 40% of the cycle.
    /// Much quicker and the nine dots fire as one flash; much slower and the
    /// corners look unrelated to the middle rather than part of one gesture.
    private static let step: Double = cycle / 10

    /// Which of the five wavefronts a cell belongs to, counted **down the light
    /// axis**: 0 is the top-right corner, 4 is the bottom-left.
    ///
    /// The anti-diagonal is constant along `row + (2 - col)`, which is why a
    /// 3×3 grid gives five fronts rather than three rings — a smoother travel
    /// across the same nine dots.
    static func wavefront(row: Int, col: Int) -> Int { row + (2 - col) }

    private static let restScale: Double = 0.55
    private static let restOpacity: Double = 0.10

    /// Proportions of the cycle. The release is longer than the arrival, and
    /// the rest is longer still: a dot snaps on and eases off, which is what
    /// makes the wave read as travelling in one direction rather than pulsing
    /// in place.
    private static let arrive: Double = 0.30
    private static let hold: Double = 0.08
    private static let release: Double = 0.34

    static func state(at time: Double, front: Int) -> Dot {
        var p = ((time - Double(front) * step) / cycle).truncatingRemainder(dividingBy: 1)
        if p < 0 { p += 1 }
        return phase(p)
    }

    static func phase(_ p: Double) -> Dot {
        if p < arrive {
            let u = p / arrive
            // Ease out to full, plus an overshoot that carries the dot *past*
            // its size and brings it back — the visible arrival §5 asks for.
            //
            // `sin(πu)` is zero at both ends, so the dot starts at rest and
            // finishes at exactly 1 with nothing left ringing into the hold.
            // The `pow(u, 1.5)` weights it late: without it the bump lands
            // during the rise, which is a wobble on the way up rather than an
            // overshoot at the top. Peaks around 1.11 at u ≈ 0.65.
            let settle = 1 - pow(1 - u, 3)
            let overshoot = sin(u * .pi) * pow(u, 1.5) * 0.28
            return Dot(scale: restScale + (1 - restScale) * settle + overshoot,
                       opacity: restOpacity + (1 - restOpacity) * settle)
        }

        if p < arrive + hold {
            return Dot(scale: 1, opacity: 1)
        }

        if p < arrive + hold + release {
            let u = (p - arrive - hold) / release
            let fall = u * u * (3 - 2 * u)
            return Dot(scale: 1 - (1 - restScale) * fall,
                       opacity: 1 - (1 - restOpacity) * fall)
        }

        return Dot(scale: restScale, opacity: restOpacity)
    }

    /// Standing still, the matrix keeps the light: brightest at the top-right
    /// corner and falling away down the diagonal, so someone with Reduce Motion
    /// on sees the shape the wave is made of rather than a flat grey square.
    static func resting(front: Int) -> Dot {
        let t = Double(front) / 4
        return Dot(scale: restScale + (1 - restScale) * (1 - t) * 0.6,
                   opacity: restOpacity + (0.85 - restOpacity) * (1 - t))
    }
}

// MARK: - The row

/// What every AI loading state in the app shows: the matrix, and the label with
/// a shine travelling through it.
///
/// `shimmering(_:)` exists for exactly this — "work with no progress to report"
/// — and before this it was applied in precisely one place in the app, on the
/// Progress screen. A local model's answer is the longest wait Glass ever asks
/// a student to sit through, and it was the one showing a stock spinner.
struct AIThinkingRow: View {
    let label: String
    /// A quieter second line, for the waits long enough that a student starts
    /// wondering whether anything is wrong. Only the label takes the shine —
    /// two lines both moving is a busier answer than the question deserves.
    var detail: String? = nil
    /// The colour of the label and the matrix. Defaults to the secondary text
    /// role; Progress tints its advice row with the accent.
    var tint: Color = Palette.textSecondary

    var body: some View {
        HStack(alignment: detail == nil ? .center : .top, spacing: 8) {
            ThinkingMatrix(tint: tint)
                // Nudged onto the label's optical centre when a detail line
                // pushes the stack taller than the matrix.
                .padding(.top, detail == nil ? 0 : 1)

            VStack(alignment: .leading, spacing: 5) {
                Text(label)
                    .font(.appFootnote.weight(detail == nil ? .regular : .semibold))
                    .foregroundStyle(tint)
                    .fixedSize(horizontal: false, vertical: true)
                    .shimmering(true)

                if let detail {
                    Text(detail)
                        .font(.appCaption)
                        .foregroundStyle(Palette.textTertiary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(detail.map { "\(label) \($0)" } ?? label)
        // Tells VoiceOver this is a live status rather than a static line, so
        // it is re-read rather than announced once and forgotten.
        .accessibilityAddTraits(.updatesFrequently)
    }
}
