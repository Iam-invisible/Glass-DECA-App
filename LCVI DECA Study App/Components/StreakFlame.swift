//
//  StreakFlame.swift
//  LCVI DECA Study App
//
//  A layered streak flame. Static paths use independent transforms so the
//  permanent animation remains inexpensive. The fire grows until day seven;
//  an inactive streak shows cooling smoke instead.
//

import SwiftUI

// MARK: - The flame's outline

/// Static teardrop transformed by the containing layers.
struct FlameShape: Shape {
    func path(in r: CGRect) -> Path {
        let w = r.width, h = r.height
        var p = Path()
        p.move(to: CGPoint(x: r.minX + w * 0.50, y: r.minY))
        // Right shoulder to base.
        p.addQuadCurve(to: CGPoint(x: r.minX + w * 0.98, y: r.minY + h * 0.64),
                       control: CGPoint(x: r.minX + w * 0.76, y: r.minY + h * 0.28))
        p.addQuadCurve(to: CGPoint(x: r.minX + w * 0.50, y: r.minY + h),
                       control: CGPoint(x: r.minX + w * 0.98, y: r.minY + h * 0.94))
        // Left base to tip.
        p.addQuadCurve(to: CGPoint(x: r.minX + w * 0.02, y: r.minY + h * 0.64),
                       control: CGPoint(x: r.minX + w * 0.02, y: r.minY + h * 0.94))
        p.addQuadCurve(to: CGPoint(x: r.minX + w * 0.50, y: r.minY),
                       control: CGPoint(x: r.minX + w * 0.24, y: r.minY + h * 0.28))
        p.closeSubpath()
        return p
    }
}

// MARK: - Ink

/// Charred wood uses the same neutral values in both colour schemes.
private enum LogInk {
    static let body = Color(lightHex: 0x4C4C4E, darkHex: 0x4C4C4E)
    static let lit  = Color(lightHex: 0x6E6E70, darkHex: 0x6E6E70)
}

// MARK: - The scene

struct StreakFlame: View {
    /// The scene's height. The flame takes the top 70% and the logs the rest.
    var size: CGFloat = 26
    /// Days. 0 draws smoke; the fire reaches full height at 7.
    var streak: Int

    @Environment(\.glassReduceMotion) private var reduceMotion

    /// A streak can start, grow or break while Study is mounted under a
    /// session. Every loop only starts when `running` changes, and the views a
    /// new level inserts arrive already in their running pose, so setting
    /// `running` again does nothing: the fire froze, and a changed tip height
    /// cancelled the smoke and sparks (§8.69). A new identity per level gives
    /// the scene a fresh `running` that `onAppear` arms from the start pose.
    /// Clamped at 7, where the level stops changing, so a longer run does not
    /// restart the loops for nothing. Reduce Motion is in the key so turning
    /// it on stops loops that are already running.
    var body: some View {
        FlameScene(size: size, streak: streak)
            .id("\(min(max(streak, 0), 7))-\(reduceMotion)")
    }
}

private struct FlameScene: View {
    let size: CGFloat
    let streak: Int

    @Environment(\.glassReduceMotion) private var reduceMotion

    @State private var running = false

    private var isLit: Bool { streak > 0 }
    /// 0 at no streak, 1 from seven days on.
    private var level: Double { min(1, max(0, Double(streak) / 7)) }

    /// The scene's width; what the logs span.
    private var w: CGFloat { size * 0.86 }
    /// Narrower than the scene so the full streak stays taller than it is wide.
    private var flameW: CGFloat { size * 0.52 }
    private var flameH: CGFloat { size * 0.74 }
    private var logH: CGFloat { size * 0.30 }

    var body: some View {
        ZStack(alignment: .bottom) {
            if isLit { emberGlow }
            if isLit { flame }
            logs
        }
        .frame(width: w, height: size, alignment: .bottom)
        // Let smoke and sparks overflow without changing the flame's layout.
        .overlay(alignment: .bottom) { updraft }
        .decorative()
        .onAppear { running = true }
    }

    // MARK: Flame

    /// Three teardrops, dimmest and widest at the back.
    ///
    /// The core is held back until the fire is worth a core; below about three
    /// days it would be a bright dot inside something too small to contain it.
    private var flame: some View {
        let grown = 0.42 + 0.58 * level
        return ZStack(alignment: .bottom) {
            layer(scale: 1.00, tint: Palette.flame.opacity(0.55),
                  pulse: 0.9, sway: 1.7, lean: 0.16)
            layer(scale: 0.74, tint: Palette.flame,
                  pulse: 1.3, sway: 1.1, lean: 0.22)
            layer(scale: 0.42, tint: Palette.flameCore,
                  pulse: 1.9, sway: 2.3, lean: 0.26)
                .opacity(max(0, (level - 0.30) / 0.70))
                .offset(y: -flameH * 0.06)
        }
        .frame(width: flameW, height: flameH, alignment: .bottom)
        .scaleEffect(x: 0.80 + 0.20 * grown, y: grown, anchor: .bottom)
        .offset(y: -logH * 0.58)
    }

    private func layer(scale: CGFloat, tint: Color,
                       pulse: Double, sway: Double, lean: CGFloat) -> some View {
        let h = flameH * scale
        return FlameShape()
            .fill(tint)
            .frame(width: flameW * scale, height: h)
            // Height first: fire breathes along its own axis, not evenly.
            .scaleEffect(x: running ? 0.94 : 1.04,
                         y: running ? 1.10 : 0.92,
                         anchor: .bottom)
            .animation(loop(pulse), value: running)
            // Then the lean. Sheared about the foot, so the base never moves.
            .transformEffect(shear(running ? lean : -lean, height: h))
            .animation(loop(sway), value: running)
    }

    /// Shear about the bottom edge: `x' = x + s·(y − h)`.
    private func shear(_ s: CGFloat, height h: CGFloat) -> CGAffineTransform {
        reduceMotion ? .identity
                     : CGAffineTransform(a: 1, b: 0, c: s, d: 1, tx: -s * h, ty: 0)
    }

    // MARK: Embers and logs

    /// Blurred ember light below the logs.
    private var emberGlow: some View {
        Ellipse()
            .fill(Palette.flame)
            .frame(width: w * 0.72, height: logH * 0.9)
            .blur(radius: size * 0.12)
            .opacity(0.30 + 0.45 * level)
            .offset(y: -logH * 0.18)
            .scaleEffect(running ? 1.08 : 0.94)
            .animation(loop(1.45), value: running)
    }

    /// Crossed logs lit from the top-right.
    private var logs: some View {
        ZStack {
            log(angle: -14, dx: -w * 0.06, dy: 0)
            log(angle: 13, dx: w * 0.07, dy: -logH * 0.16)
        }
        .frame(width: w, height: logH, alignment: .bottom)
    }

    private func log(angle: Double, dx: CGFloat, dy: CGFloat) -> some View {
        Capsule(style: .continuous)
            .fill(LinearGradient(colors: [LogInk.lit, LogInk.body],
                                 startPoint: .topTrailing, endPoint: .bottomLeading))
            .frame(width: w * 0.80, height: logH * 0.42)
            .rotationEffect(.degrees(angle))
            .offset(x: dx, y: dy)
    }

    // MARK: Smoke

    /// Rising smoke and sparks fade through one mask. This avoids iOS 17-only
    /// keyframe APIs. An inactive streak shows smoke without sparks.
    private var updraft: some View {
        ZStack(alignment: .bottom) {
            if isLit {
                heatHaze
                wisp(dx: -w * 0.08, drift: w * 0.22, period: 3.7,
                     scale: 0.20, from: tipY, rise: size * 0.62, opacity: 0.26)
                wisp(dx: w * 0.10, drift: -w * 0.18, period: 5.1,
                     scale: 0.15, from: tipY, rise: size * 0.74, opacity: 0.22)
                sparks
            } else {
                wisp(dx: -w * 0.10, drift: w * 0.20, period: 3.1,
                     scale: 0.34, from: -logH * 0.55, rise: size * 0.62, opacity: 0.42)
                wisp(dx: w * 0.06, drift: -w * 0.16, period: 4.3,
                     scale: 0.26, from: -logH * 0.55, rise: size * 0.62, opacity: 0.42)
                wisp(dx: w * 0.16, drift: w * 0.10, period: 5.3,
                     scale: 0.20, from: -logH * 0.55, rise: size * 0.62, opacity: 0.42)
            }
        }
        .frame(width: w * 1.4, height: size * 1.5, alignment: .bottom)
        .mask(LinearGradient(colors: [.clear, .black.opacity(0.42), .black],
                             startPoint: .top, endPoint: .bottom))
        .allowsHitTesting(false)
    }

    /// Where the flame's tip is, so smoke leaves from the fire rather than from
    /// the logs. It moves with the streak, because the flame does.
    private var tipY: CGFloat { -(logH * 0.58 + flameH * (0.42 + 0.58 * level) * 0.78) }

    private func wisp(dx: CGFloat, drift: CGFloat, period: Double, scale: CGFloat,
                      from: CGFloat, rise riseBy: CGFloat, opacity: Double) -> some View {
        Circle()
            .fill(Palette.textSecondary.opacity(opacity))
            .frame(width: w * scale, height: w * scale)
            .blur(radius: size * 0.07)
            .offset(x: running ? dx + drift : dx,
                    y: running ? from - riseBy : from)
            .scaleEffect(running ? 1.9 : 0.5)
            .animation(rise(period), value: running)
    }

    /// Sparks shrink as they rise. Delays offset their loop phases.
    private var sparks: some View {
        ZStack(alignment: .bottom) {
            spark(dx: -w * 0.12, drift: w * 0.16, period: 1.9, delay: 0.0)
            spark(dx: w * 0.04, drift: w * 0.10, period: 2.3, delay: 0.7)
            spark(dx: w * 0.14, drift: -w * 0.12, period: 2.9, delay: 1.4)
        }
        // A one-day fire does not throw sparks. This is the clearest of the
        // level's four tells, so it is held back hardest.
        .opacity(max(0, (level - 0.25) / 0.75))
    }

    private func spark(dx: CGFloat, drift: CGFloat, period: Double, delay: Double) -> some View {
        Circle()
            .fill(Palette.flameCore)
            .frame(width: size * 0.06, height: size * 0.06)
            .offset(x: running ? dx + drift : dx,
                    y: running ? tipY - size * 0.70 : tipY + flameH * 0.18)
            .scaleEffect(running ? 0.30 : 1.0)
            .animation(rise(period)?.delay(delay), value: running)
    }

    /// Radial heat haze that fades at every edge without a shader or blur pass.
    private var heatHaze: some View {
        Ellipse()
            .fill(RadialGradient(colors: [Palette.flame.opacity(0.13), .clear],
                                 center: .bottom,
                                 startRadius: 0,
                                 endRadius: flameH * 1.15))
            .frame(width: flameW * 1.55, height: flameH * 1.45)
            .offset(y: tipY + flameH * 0.30)
            .scaleEffect(x: running ? 1.12 : 0.90,
                         y: running ? 1.18 : 0.92, anchor: .bottom)
            .animation(loop(2.1), value: running)
            .opacity(0.25 + 0.45 * level)
    }

    // MARK: Timing

    /// A back-and-forth loop. Doubled by `autoreverses`, so the periods quoted
    /// in the header are these numbers twice over.
    private func loop(_ duration: Double) -> Animation? {
        guard isLit, !reduceMotion else { return nil }
        return .easeInOut(duration: duration).repeatForever(autoreverses: true)
    }

    /// One-way, because smoke does not come back down. The reset is invisible
    /// because the mask has already faded the wisp to nothing by then.
    private func rise(_ duration: Double) -> Animation? {
        reduceMotion ? nil
                     : .easeOut(duration: duration).repeatForever(autoreverses: false)
    }
}
