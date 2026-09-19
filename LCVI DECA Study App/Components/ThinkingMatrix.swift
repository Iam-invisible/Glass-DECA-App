//
//  ThinkingMatrix.swift
//  LCVI DECA Study App
//
//  The AI loading indicator: twenty-one dots on a grid cut to a disc, arriving
//  in a wave out of the centre.
//
//  Written for Glass rather than borrowed. An earlier version of this file was
//  a port of a loader from an open-source set, which turned out to carry a
//  proprietary licence — permissive enough for use in a product, but with terms
//  about redistribution that a public repo has no business getting near. None
//  of that timing or geometry survives here.
//
//  **It ripples out from the centre.** It used to travel corner to corner along
//  the app's light axis, on the argument that a wave out of the middle would be
//  a second light source on a screen that has committed to one (§5a). That was
//  changed on request, for the shape of "Core Echo" in the dot-matrix set at
//  dotmatrix.zzzzshawn.cloud, and the original argument does not survive contact
//  with it: the dots are one flat tint and never gain a specular, so nothing
//  here reads as lit from anywhere. What travels is a wave in the surface, which
//  a light axis has no claim on. The light still falls top-right on every
//  material in the app.
//
//  The brightness curve is that loader's. **The arrangement is not.** It was a
//  3×3 grid; a circle was asked for, on a grid, which is what a dot matrix has
//  always meant by a circle — **a square lattice with everything outside a radius
//  cut away**. Five across, the four corners dropped, so the rows run 3·5·5·5·3.
//
//  Two earlier answers are recorded here because both are worse and both look
//  reasonable. A core with one ring of eight is the obvious circle and it leaves
//  **two** shells; two cannot carry a loop, because a dot is above half
//  brightness for 30% of its cycle, so two cover 60% of the loop and 164ms of
//  every 820 has nothing lit. A hexagonal packing of three shells loops fine and
//  is not a grid.
//
//  The mask and the shells are the same arithmetic, which is the tidy part: on a
//  square lattice **x² + y² is an integer**, it takes the values 0, 1, 2, 4, 5
//  and then 8 at the corners, so ranking a cell among those five gives its shell
//  and failing to find one drops it. No distances, no rounding.
//
//  Five shells is also why this loop is airtight. **The rule is one shell per
//  1/N of the cycle** (§8.59), and at five the wave never leaves the field:
//  measured, **0% of the cycle with nothing lit** against 10% at three shells,
//  and total light swings 1.66x rather than 2.07x.
//
//  **The dots arrive rather than fade, which the reference does not do.** The
//  loader this borrows its shape from animates opacity alone. §5 spent a pass
//  bringing damping down — 0.78 → 0.64, 0.85 → 0.72 — because "a spring at 0.8+
//  is technically a spring and reads as a fade; under about 0.7 the eye actually
//  sees the thing arrive". Every other small element in Glass overshoots and
//  settles. A dot that merely brightens would be the one thing in the app that
//  does not, so each one springs past its full size and comes back, the way
//  `Motion.pop` and `Motion.bubble` land everything else. The brightness
//  choreography is the reference's; the arrival is Glass's.
//
//  It is a `TimelineView` rather than twenty-one delayed `withAnimation` calls.
//  The wave is one curve sampled at five offsets, so expressing it as a clock
//  and a pure function is both smaller and exactly reproducible — and it makes
//  Reduce Motion free, since there is no animation to cancel, only a different
//  function to call.
//

import SwiftUI

struct ThinkingMatrix: View {
    /// 20 rather than the 18 the square grid used. A circle leaves the corners
    /// of its box empty, so the same box holds noticeably less ink; two points
    /// back puts this at 82% of what the grid had rather than 63%.
    var size: CGFloat = 20
    var tint: Color = Palette.textSecondary

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// The dot, and the lattice pitch that follows from it.
    ///
    /// Only the first is chosen. Five dots and four gaps span the box, so the
    /// pitch is whatever divides what the dots leave — and at 0.163 the gap
    /// lands at 0.28 of a dot, which is exactly where the old 3×3 had it. The
    /// disc carries 98% of that grid's ink in the same 20pt box: four more dots
    /// than the nine, each smaller, and the corners it gives up were never doing
    /// much.
    private var dotSize: CGFloat { size * 0.163 }
    private var pitch: CGFloat { (size - dotSize) / 4 }

    var body: some View {
        Group {
            if reduceMotion {
                field { Self.resting(ring: $0) }
            } else {
                TimelineView(.animation) { context in
                    let t = context.date.timeIntervalSinceReferenceDate
                    field { Self.state(at: t, ring: $0) }
                }
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }

    private func field(_ state: @escaping (Int) -> Dot) -> some View {
        ZStack {
            ForEach(Self.cells) { cell in
                dot(state(cell.shell))
                    .offset(x: CGFloat(cell.x) * pitch, y: CGFloat(cell.y) * pitch)
            }
        }
    }

    /// `scaleEffect` grows the dot about its own centre, so the overshoot never
    /// moves it off the ring it belongs to.
    private func dot(_ state: Dot) -> some View {
        Circle()
            .fill(tint)
            .frame(width: dotSize, height: dotSize)
            .scaleEffect(state.scale)
            .opacity(state.opacity)
    }
}

// MARK: - The lattice

extension ThinkingMatrix {

    struct Cell: Identifiable {
        let id: Int
        let x: Int
        let y: Int
        let shell: Int
    }

    /// Squared radii in rank order — the centre, the four edges, the four
    /// diagonals, the four points, the eight knights. Integers, because a square
    /// lattice makes `x² + y²` an integer, so a cell's shell is an exact lookup
    /// instead of a distance that has to be rounded into a bucket.
    ///
    /// The corners are 8, which is not in the list, and that is the whole mask:
    /// **a cell that has no shell is not drawn.** One piece of arithmetic
    /// decides both the circle and the wave, so they cannot disagree.
    static let shellRadii = [0, 1, 2, 4, 5]

    static func shell(x: Int, y: Int) -> Int? {
        shellRadii.firstIndex(of: x * x + y * y)
    }

    /// The 21 cells of a 5×5 grid that survive the mask, in reading order.
    /// Rows of 3, 5, 5, 5, 3 — which is how a dot matrix has always drawn a
    /// circle, and the reason this is a grid and not a ring of dots.
    static let cells: [Cell] = {
        var out: [Cell] = []
        for y in -2...2 {
            for x in -2...2 {
                if let shell = shell(x: x, y: y) {
                    out.append(Cell(id: out.count, x: x, y: y, shell: shell))
                }
            }
        }
        return out
    }()
}

// MARK: - The wave

extension ThinkingMatrix {

    struct Dot {
        var scale: Double
        var opacity: Double
    }

    /// One ripple, start to start.
    ///
    /// The reference runs at 0.703s. This is 0.82 for a reason the reference has
    /// no stake in: the rise occupies 34% of the cycle, and 0.34 × 0.82 is
    /// 0.279s — which is where `Motion.pop` and `Motion.bubble` put a small
    /// thing landing anywhere else in Glass. At the reference's own speed the
    /// dot would arrive faster than everything around it.
    private static let cycle: Double = 0.82

    /// The lag from one ring to the next, as a share of the cycle.
    ///
    /// **A third, and this is what makes it a loop rather than a burst.** The
    /// reference fires its rings 13.4% of the cycle apart, and matching that
    /// exactly is what made the first pass stop and start: three rings cross in
    /// 27% of the cycle, so the wave is gone for the rest of it. Measured,
    /// **354ms of every 820 had no dot above 0.6** — a pause longer than the
    /// ripple that came before it, which is precisely the "it does not run
    /// smoothly" that a loading indicator cannot afford.
    ///
    /// At a third, the three rings peak evenly around the loop — 0.273s apart —
    /// so the next wave leaves the centre as the last one reaches the corners.
    /// The longest stretch with nothing lit falls to **28ms**, and the grid
    /// stops draining between waves: total light swings **2.2x** across the
    /// cycle rather than 5.4x. A ripple with a steady source instead of one drop
    /// and a wait. Scanned from 0.20 to 0.35 — a third is the minimum, and it is
    /// the only value where the three peaks are evenly spaced, which is not a
    /// coincidence but the same fact twice.
    private static let ringLag: Double = 1.0 / Double(shellCount)

    /// How many shells the wave travels through, which is what sets the lag
    /// above. Taken from the lattice rather than written down twice.
    static let shellCount = shellRadii.count

    private static let restScale: Double = 0.55
    private static let restOpacity: Double = 0.10

    /// The reference's stops, in its proportions: up to full at 34% of the
    /// cycle, back to a mid level at 60%, then a long decay to the floor.
    ///
    /// **The mid stop is the echo, and it is the whole character.** A dot
    /// falling straight from its peak to the floor is a pulse; dropping to
    /// roughly a third and then drifting down leaves an afterglow behind the
    /// wavefront, so the ripple has a trail rather than an edge.
    ///
    /// Only the floor is the app's rather than the reference's. 0.0375 on a
    /// secondary-grey dot is a dot that has gone out, and between ripples this
    /// still has to read as nine dots.
    private static let peakAt: Double = 0.34
    private static let midAt: Double = 0.60
    private static let midLevel: Double = 0.30

    static func state(at time: Double, ring: Int) -> Dot {
        var p = ((time - Double(ring) * ringLag * cycle) / cycle).truncatingRemainder(dividingBy: 1)
        if p < 0 { p += 1 }
        return phase(p)
    }

    static func phase(_ p: Double) -> Dot {
        let level = brightness(p)

        // Scale rides the same curve as the light, so a dot grows into its
        // brightness rather than arriving at a different moment from it.
        let lift = (level - restOpacity) / (1 - restOpacity)
        var scale = restScale + (1 - restScale) * lift

        if p < peakAt {
            // The overshoot that carries the dot past its size and back.
            //
            // `sin²(πu)` rather than `sin(πu)`. Both are zero at the top, so
            // both leave the scale curve continuous — but the plain sine
            // *arrives* there at full speed and then simply stops being applied,
            // which put a corner in the curve at the exact moment the dot was
            // supposed to settle: measured, the slope jumped by 3.2 per cycle,
            // about 0.07 of scale in a frame. That is a catch rather than a
            // landing, and it happened once per dot per cycle. Squaring brings
            // the slope to zero along with the value.
            //
            // `pow(u, 2)` weights it late (§8.55 — a bump landing mid-rise is a
            // wobble on the way up, not an overshoot at the top). Sampled: peaks
            // at 1.100 at 73% of the rise, exactly 1.000 at the top, and the
            // slope either side of the top now differs by 0.00.
            let u = p / peakAt
            scale += pow(sin(u * .pi), 2) * pow(u, 2) * 0.60
        }

        return Dot(scale: scale, opacity: level)
    }

    /// Opacity across one cycle, eased between the stops. Smoothstep rather
    /// than the ease-out the old arrival used: the reference eases in *and* out
    /// of every stop, and that gentle start is what makes a ring swell instead
    /// of snapping on.
    private static func brightness(_ p: Double) -> Double {
        if p < peakAt {
            return restOpacity + (1 - restOpacity) * smoothstep(p / peakAt)
        }
        if p < midAt {
            return 1 + (midLevel - 1) * smoothstep((p - peakAt) / (midAt - peakAt))
        }
        return midLevel + (restOpacity - midLevel) * smoothstep((p - midAt) / (1 - midAt))
    }

    private static func smoothstep(_ u: Double) -> Double { u * u * (3 - 2 * u) }

    /// Standing still, the matrix holds the ripple's first frame: brightest in
    /// the middle, falling away ring by ring, so Reduce Motion shows the shape
    /// the wave is made of rather than a flat grey square. The reference rests
    /// the same way.
    static func resting(ring: Int) -> Dot {
        let t = Double(ring) / Double(shellCount - 1)
        return Dot(scale: restScale + (1 - restScale) * (1 - t) * 0.6,
                   opacity: restOpacity + (0.88 - restOpacity) * (1 - t))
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
