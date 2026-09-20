//
//  StreakFlame.swift
//  LCVI DECA Study App
//
//  A fire that is built rather than drawn: two logs, a layered flame that grows
//  with the run, and smoke off the embers when there is no run at all.
//
//  §6 records that `StreakBadge` carried "a permanent slow flicker while a
//  streak is alive — a flame that only moves when the count changes is a
//  picture of a flame", and calls losing it a real loss. This is the third
//  answer to that. The second was two `flame.fill` glyphs scaling out of phase,
//  and it was reported as not good enough — correctly, because **a symbol that
//  changes size is a symbol that changes size.** Fire does something else: its
//  tip leans while its base stays put, and its layers do that independently.
//
//  **Three things carry it, and none of them is a redraw.**
//
//  1. **Shear, not rotation.** Each layer is sheared about its own base with
//     `CGAffineTransform(a: 1, b: 0, c: s, d: 1, tx: -s * height, ty: 0)`, which
//     leaves the foot planted and swings the tip. Rotation pivots the whole
//     shape and reads as a rigid object waving; shear is what a flame does.
//  2. **Layers at their own rates.** Three teardrops — a dim envelope, the
//     body, and a hot core — each with its own scale and its own shear, so they
//     separate and recombine instead of moving as one.
//  3. **Everything is a transform on a static path.** `FlameShape` has no
//     `animatableData` on purpose: an `Animatable` shape rebuilds its path every
//     frame, and this one sits on the home screen permanently rather than during
//     a wait. §6's rule is transforms on already-rasterised layers, and that is
//     what makes a permanent loop affordable on an A11.
//
//  **Six periods, all coprime**: 0.9 / 1.3 / 1.9 on the scales and 1.1 / 1.7 /
//  2.3 on the shears, which `autoreverses` doubles. Sharing a multiple makes
//  layers resynchronise and collapse into one movement; at 9·13·19·11·17·23 the
//  combination does not come round again in any session.
//
//  **The fire grows with the run and peaks at seven.** `level` is
//  `min(1, streak / 7)`, and it drives the flame's height, which layers are lit
//  at all, and how hot the embers read. One day is a flicker between the logs;
//  seven is a fire. Above seven nothing changes — a streak is a habit by then
//  and a dial that keeps growing would have to keep growing forever.
//
//  **No streak draws smoke, not nothing.** Logs with a wisp coming off them say
//  "this went out and can be lit again", where an empty space says only that
//  something is missing. The wisps rise and the *container* fades them through
//  a gradient mask — SwiftUI cannot keyframe an opacity at this deployment
//  target (`keyframeAnimator` is iOS 17), so the fade is a static mask the
//  wisp travels through rather than a value being animated.
//

import SwiftUI

// MARK: - The flame's outline

/// One teardrop. Deliberately **not** `Animatable` — see the note above.
struct FlameShape: Shape {
    func path(in r: CGRect) -> Path {
        let w = r.width, h = r.height
        var p = Path()
        p.move(to: CGPoint(x: r.minX + w * 0.50, y: r.minY))
        // Down the right: out to the shoulder, then in to the foot.
        p.addQuadCurve(to: CGPoint(x: r.minX + w * 0.98, y: r.minY + h * 0.64),
                       control: CGPoint(x: r.minX + w * 0.76, y: r.minY + h * 0.28))
        p.addQuadCurve(to: CGPoint(x: r.minX + w * 0.50, y: r.minY + h),
                       control: CGPoint(x: r.minX + w * 0.98, y: r.minY + h * 0.94))
        // And back up the left.
        p.addQuadCurve(to: CGPoint(x: r.minX + w * 0.02, y: r.minY + h * 0.64),
                       control: CGPoint(x: r.minX + w * 0.02, y: r.minY + h * 0.94))
        p.addQuadCurve(to: CGPoint(x: r.minX + w * 0.50, y: r.minY),
                       control: CGPoint(x: r.minX + w * 0.24, y: r.minY + h * 0.28))
        p.closeSubpath()
        return p
    }
}

// MARK: - Ink

/// Charred wood, and it is the same in both schemes on purpose — a log is an
/// object rather than a surface, which is the carve-out `CoinInk` already takes.
/// `slate` is the palette's one neutral and it is what a burnt log is, so this
/// is not a sixth colour arriving by the back door.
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

    @State private var running = false

    private var isLit: Bool { streak > 0 }
    /// 0 at no streak, 1 from seven days on.
    private var level: Double { min(1, max(0, Double(streak) / 7)) }

    /// The scene's width — what the logs span.
    private var w: CGFloat { size * 0.86 }
    /// **The flame is narrower than the scene, and that took a render to find.**
    /// At the scene's own width the silhouette came out *wider than it was
    /// tall* at a full streak, which reads as a dome sitting on the logs rather
    /// than as fire. 0.52 against a 0.74 height is the proportion that reads.
    private var flameW: CGFloat { size * 0.52 }
    private var flameH: CGFloat { size * 0.74 }
    private var logH: CGFloat { size * 0.30 }

    var body: some View {
        ZStack(alignment: .bottom) {
            if isLit { emberGlow }
            if !isLit { smoke }
            if isLit { flame }
            logs
        }
        .frame(width: w, height: size, alignment: .bottom)
        .decorative()
        .onAppear { running = true }
        // A streak can start or break while this is on screen. Without it the
        // scene would keep whichever state it mounted with until the next
        // launch, since `onAppear` has already fired.
        .onChange(of: streak) { _ in running = true }
    }

    // MARK: Flame

    /// Three teardrops, dimmest and widest at the back.
    ///
    /// The core is held back until the fire is worth a core — below about three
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

    /// The heat sitting in the wood. Blurred, under everything, and it is the
    /// only part of the scene that says the logs are burning rather than
    /// standing near something that is.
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

    /// Two crossed logs. Lit along the top because §5a fixes the light at the
    /// top-right for every material in the app, and wood is a material.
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

    /// Three wisps off a dead fire.
    ///
    /// **The mask is doing the fade, not an animation.** `keyframeAnimator` is
    /// iOS 17 and this target is 16.4, so an opacity cannot go 0 → peak → 0 in
    /// one value. The wisps only rise and spread; the container fades them out
    /// toward the top, so the loop's reset happens where the mask has already
    /// taken them to nothing — §8.49's trick, in a different shape.
    private var smoke: some View {
        ZStack(alignment: .bottom) {
            wisp(dx: -w * 0.10, drift: w * 0.20, period: 3.1, scale: 0.34)
            wisp(dx: w * 0.06, drift: -w * 0.16, period: 4.3, scale: 0.26)
            wisp(dx: w * 0.16, drift: w * 0.10, period: 5.3, scale: 0.20)
        }
        .frame(width: w, height: size * 0.82, alignment: .bottom)
        .mask(LinearGradient(colors: [.clear, .black.opacity(0.55), .black],
                              startPoint: .top, endPoint: .bottom))
        .offset(y: -logH * 0.55)
    }

    private func wisp(dx: CGFloat, drift: CGFloat, period: Double, scale: CGFloat) -> some View {
        Circle()
            .fill(Palette.textSecondary.opacity(0.42))
            .frame(width: w * scale, height: w * scale)
            .blur(radius: size * 0.07)
            .offset(x: running ? dx + drift : dx,
                    y: running ? -size * 0.62 : 0)
            .scaleEffect(running ? 1.9 : 0.5)
            .animation(rise(period), value: running)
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
