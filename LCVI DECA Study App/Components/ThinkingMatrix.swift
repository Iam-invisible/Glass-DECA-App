//
//  ThinkingMatrix.swift
//  LCVI DECA Study App
//
//  A 21-dot AI loading indicator. Five square-lattice shells pulse from the
//  centre using one deterministic `TimelineView`; Reduce Motion shows a static state.
//

import SwiftUI

struct ThinkingMatrix: View {
    /// Overall diameter of the dot field.
    var size: CGFloat = 20
    var tint: Color = Palette.textSecondary

    @Environment(\.glassReduceMotion) private var reduceMotion

    /// Dot size and the pitch derived from it. Both defer to the statics below
    /// so the burst that replaces this field can lay its own dots on the same
    /// lattice rather than restating the arithmetic.
    private var dotSize: CGFloat { Self.dotSize(for: size) }
    private var pitch: CGFloat { Self.pitch(for: size) }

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

    /// Squared radii that mask a circular 21-dot shape from a 5x5 lattice.
    static let shellRadii = [0, 1, 2, 4, 5]

    static func shell(x: Int, y: Int) -> Int? {
        shellRadii.firstIndex(of: x * x + y * y)
    }

    /// The 21 cells of a 5×5 grid that survive the mask, in reading order.
    /// Rows of 3, 5, 5, 5, 3, which is how a dot matrix has always drawn a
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

    /// Duration of one ripple cycle, matched to the app's other short motions.
    private static let cycle: Double = 0.82

    /// Evenly spaces ring peaks across the cycle to avoid a pause between waves.
    private static let ringLag: Double = 1.0 / Double(shellCount)

    /// How many shells the wave travels through, which is what sets the lag
    /// above. Taken from the lattice rather than written down twice.
    static let shellCount = shellRadii.count

    private static let restScale: Double = 0.55
    private static let restOpacity: Double = 0.10

    /// Brightness stops: quick rise, mid-level echo, then a long decay.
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
            // Squared sine returns the overshoot to zero with a flat slope.
            let u = p / peakAt
            scale += pow(sin(u * .pi), 2) * pow(u, 2) * 0.60
        }

        return Dot(scale: scale, opacity: level)
    }

    /// Opacity across one cycle, eased into and out of each stop.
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

    // MARK: Handles for the burst that replaces this field

    /// Lattice geometry for a field of `size`.
    static func dotSize(for size: CGFloat) -> CGFloat { size * 0.163 }
    static func pitch(for size: CGFloat) -> CGFloat { (size - dotSize(for: size)) / 4 }

    /// The next moment the wave is reborn at the centre — ring 0 at phase 0,
    /// the instant it starts echoing out.
    ///
    /// Exact rather than a guess at where the animation has got to, because
    /// `state(at:ring:)` is a pure function of absolute time and the view is
    /// driven by `TimelineView(.animation)` reading the same clock. Nothing
    /// anywhere holds a start date to subtract.
    static func nextCore(after time: Double) -> Double {
        ((time / cycle).rounded(.down) + 1) * cycle
    }

    /// How long the core takes to reach full brightness. The burst gathers over
    /// exactly this, so the dots arrive at the centre as the centre lights.
    static var coreRise: Double { peakAt * cycle }

    /// Longest a caller can be held waiting for the next core moment.
    static var cycleLength: Double { cycle }

    /// Static ripple frame used when Reduce Motion is enabled.
    static func resting(ring: Int) -> Dot {
        let t = Double(ring) / Double(shellCount - 1)
        return Dot(scale: restScale + (1 - restScale) * (1 - t) * 0.6,
                   opacity: restOpacity + (0.88 - restOpacity) * (1 - t))
    }
}

// MARK: - The row

/// Shared AI loading row with the matrix and a shimmering label.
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
