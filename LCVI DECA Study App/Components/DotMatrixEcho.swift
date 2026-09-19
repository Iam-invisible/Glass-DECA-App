//
//  DotMatrixEcho.swift
//  LCVI DECA Study App
//
//  The "Core Echo" dot-matrix loader, ported to SwiftUI.
//
//  Source: https://dotmatrix.zzzzshawn.cloud — `dotm-3x3-6`, described there as
//  "Manhattan rings ripple outward from the center cell, expanding through the
//  3×3 grid in even steps." The timing below is that component's, read off its
//  registry entry at /r/dotm-3x3-6.json rather than eyeballed from the page, so
//  the motion is the same one and not an impression of it.
//
//  Licence — worth reading before this file moves anywhere.
//  github.com/zzzzshawn/matrix, "Copyright (c) 2026 dot-matrix contributors".
//  **Not MIT**, despite being described as open source: it is a custom
//  proprietary licence that permits use "in commercial and non-commercial
//  products" — which is what this is — but prohibits, without written consent,
//  publishing or presenting a component "as a standalone reusable component, or
//  claiming it as part of another component library or similar reusable
//  component collection", and prohibits selling or sublicensing one as an
//  independent offering.
//
//  Using it inside Glass is squarely permitted. Lifting this file into a shared
//  UI package, or listing it as a component Glass offers, is not.
//
//  Their own install route is `npx shadcn@latest add @dotmatrix/dotm-3x3-6`,
//  which wants React, Tailwind and a components.json — none of which an iOS
//  target has. Hence a port from the registry JSON rather than a dependency.
//
//  Why it replaces a `ProgressView`: §2.6 forbids system-drawn controls,
//  because iOS 16 and iOS 26 draw them differently — and `ProgressView` was
//  sitting in all three AI loading states, which is exactly the divergence that
//  rule exists to prevent. This also says something a spinner cannot: a spinner
//  is the same on every screen in every app, where a nine-dot matrix rippling
//  from its centre reads as *this* app thinking.
//
//  The port is a `TimelineView`, not a stack of `withAnimation` calls. The CSS
//  original is one keyframe track with a per-ring `animation-delay`, and the
//  faithful way to express that is a clock plus a pure function of time:
//  `opacity(at:ring:)` below is exactly the keyframe curve, sampled. It also
//  makes Reduce Motion trivial — there is no animation to cancel, only a
//  different function to call.
//

import SwiftUI

struct DotMatrixEcho: View {
    var size: CGFloat = 18
    var tint: Color = Palette.textSecondary

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// 3 dots and 2 gaps span the box. The source is 6pt dots with 1pt gaps in
    /// a 20pt box; these are the same proportions, so the matrix keeps its
    /// density at whatever size a caller asks for.
    private var dotSize: CGFloat { size * 0.30 }
    private var gap: CGFloat { size * 0.05 }

    var body: some View {
        Group {
            if reduceMotion {
                grid { Self.restingOpacity(ring: $0) }
            } else {
                TimelineView(.animation) { context in
                    let t = context.date.timeIntervalSinceReferenceDate
                    grid { Self.opacity(at: t, ring: $0) }
                }
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }

    private func grid(_ opacity: @escaping (Int) -> Double) -> some View {
        VStack(spacing: gap) {
            ForEach(0..<3, id: \.self) { row in
                HStack(spacing: gap) {
                    ForEach(0..<3, id: \.self) { col in
                        Circle()
                            .fill(tint)
                            .frame(width: dotSize, height: dotSize)
                            // Manhattan distance from the centre cell: 0 in the
                            // middle, 1 on the four edges, 2 on the corners.
                            // That is the ring, and the ring is the delay.
                            .opacity(opacity(abs(row - 1) + abs(col - 1)))
                    }
                }
            }
        }
    }
}

// MARK: - The curve

extension DotMatrixEcho {

    /// One loop at speed 1, before the component's own speed is applied.
    private static let baseCycle: Double = 1.5
    /// `dotm-3x3-6` ships at 1.75, and the CSS variable scales *inversely* with
    /// it — the live component reports 1/1.75.
    private static let speed: Double = 1.75
    private static var scale: Double { 1 / speed }

    /// `0.82 * cycle * speed` — about 703ms.
    private static var duration: Double { 0.82 * baseCycle * scale }
    /// `ring * 0.11 * cycle * speed` — about 94ms per ring. This is the whole
    /// echo: each ring starts its identical loop a beat after the one inside
    /// it, so the pulse appears to travel outward.
    private static var ringDelay: Double { 0.11 * baseCycle * scale }

    private static let restLevel: Double = 0.06
    private static let midLevel: Double = 0.38
    private static let peakLevel: Double = 1.0

    /// The keyframe track, sampled.
    ///
    /// The original is three stops — rest at 0% and 100%, peak at 34%, and a
    /// settle at 60% — with `ease-in-out` applied *between each pair*, which is
    /// how CSS animations time a multi-stop track. The asymmetry is the point:
    /// a fast rise, a fall to a plateau that is brighter than rest, then a slow
    /// return. A symmetric pulse reads as a throb; this reads as a strike and
    /// its decay.
    static func opacity(at time: Double, ring: Int) -> Double {
        // A positive CSS `animation-delay` starts the loop later, so subtract.
        let shifted = time - Double(ring) * ringDelay
        var p = shifted.truncatingRemainder(dividingBy: duration) / duration
        if p < 0 { p += 1 }

        let rest = 0.625 * restLevel
        let settle = 0.5 * (restLevel + midLevel)

        if p < 0.34 { return ease(rest, peakLevel, p / 0.34) }
        if p < 0.60 { return ease(peakLevel, settle, (p - 0.34) / 0.26) }
        return ease(settle, rest, (p - 0.60) / 0.40)
    }

    /// What the matrix looks like standing still: brightest at the core, dimmest
    /// at the corners. The source falls back to this same expression under
    /// Reduce Motion, so a student who turns motion off sees the shape the
    /// animation is made of rather than a blank square.
    static func restingOpacity(ring: Int) -> Double {
        0.06 + (1 - Double(ring) / 2) * 0.82
    }

    /// Smoothstep, standing in for CSS `ease-in-out`.
    private static func ease(_ a: Double, _ b: Double, _ t: Double) -> Double {
        let c = min(max(t, 0), 1)
        return a + (b - a) * (c * c * (3 - 2 * c))
    }
}

// MARK: - The row

/// What every AI loading state in the app now shows: the matrix, and the label
/// with a shine travelling through it.
///
/// `shimmering(_:)` exists for exactly this — "work with no progress to report"
/// — and it was applied in precisely one place in the app, on the Progress
/// screen. A local model's answer is the longest wait Glass ever asks a student
/// to sit through, and it was the one showing a stock spinner.
struct AIThinkingRow: View {
    let label: String

    var body: some View {
        HStack(spacing: 8) {
            DotMatrixEcho()
            Text(label)
                .font(.appFootnote)
                .foregroundStyle(Palette.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
                .shimmering(true)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
        // Tells VoiceOver this is a live status rather than a static line, so
        // it is re-read rather than announced once and forgotten.
        .accessibilityAddTraits(.updatesFrequently)
    }
}
