//
//  IntroLiquidView.swift
//  LCVI DECA Study App
//
//  The Liquid launch reveal. Drops of glossy liquid fly in from the edges of
//  the screen, stick to one another like goop, and pool into "Glass". The word
//  wobbles as it sets and lands on the intro audio's peak.
//
//  The goop is metaballs drawn in Core Graphics, the way §4's earlier AI
//  reveal was: a `Canvas` layer of discs is blurred and then
//  `alphaThreshold`ed, which draws necks between nearby drops instead of a
//  pile of circles. `GraphicsContext` filters are iOS 15, so this clears the
//  16.4 floor with no Metal (§5). Affordable because it is transient.
//
//  The blur is kept small against the drops on purpose. A blur wide against
//  its own disc flattens the peak under the threshold and the drop vanishes
//  mid-flight (§4 records that trap). At 0.05 of the word's height against
//  drops of 0.09 to 0.15 the ratio stays under 0.6, and drops still merge
//  because they converge on the same letters.
//

import SwiftUI

// MARK: - Mark

/// "Glass" pulled together out of liquid, at a given time into the reveal.
/// Shared by the launch intro, the Shop preview and the Shop row.
///
/// Fills whatever it is given, so the drops have room to fly in from the
/// edges, and fits the word into a centred box `widthFraction` of the width.
/// Every distance is a multiple of the word's height, so the same reveal
/// works at 46pt in a Shop row and full screen at launch.
struct GoopMark: View {
    /// Seconds into the reveal. Past `settled` it draws the finished word.
    var time: Double
    var widthFraction: CGFloat = 0.78

    /// When the word has set: the audio's peak.
    static let landing: Double = 2.4
    static let settled: Double = 3.4

    static let word = WordGlyphs.glass
    private var word: WordGlyphs { Self.word }

    /// Drop count. Enough to read as goop, few enough for an A11.
    private static let dropCount = 44

    /// Where each drop ends up, in the word's own glyph space: points inside
    /// the letters on a regular grid, taken at an even stride so every letter
    /// gets its share. Built once.
    private static let targets: [CGPoint] = {
        let b = word.bounds
        guard b.width > 0 else { return [] }
        let step = b.width / 70
        var inside: [CGPoint] = []
        var y = b.minY + step / 2
        while y < b.maxY {
            var x = b.minX + step / 2
            while x < b.maxX {
                let p = CGPoint(x: x, y: y)
                if word.glyphs.contains(where: { $0.contains(p) }) { inside.append(p) }
                x += step
            }
            y += step
        }
        guard !inside.isEmpty else { return [] }
        return (0..<dropCount).map { inside[($0 * inside.count) / dropCount] }
    }()

    var body: some View {
        GeometryReader { geo in
            let size = geo.size
            let rect = wordRect(in: size)
            let h = max(1, rect.height)
            let squash = wobble(time)

            ZStack {
                Canvas { ctx, size in drawBody(&ctx, size: size, rect: rect, h: h) }
                // Gloss and the landing sweep are drawn over the body, inside
                // the same goop mask.
                Canvas { ctx, _ in drawGloss(&ctx, size: size, rect: rect, h: h) }
            }
            .mask {
                Canvas { ctx, _ in drawGoop(&ctx, rect: rect, h: h) }
            }
            .shadow(color: Palette.shadow.opacity(0.28), radius: h * 0.14, y: h * 0.08)
            // A jelly landing: wider and shorter, then back, about the base
            // of the word.
            .scaleEffect(x: 1 + 0.05 * squash, y: 1 - 0.07 * squash,
                         anchor: UnitPoint(x: 0.5, y: rect.maxY / max(1, size.height)))
        }
        .accessibilityHidden(true)
    }

    private func wordRect(in size: CGSize) -> CGRect {
        let b = word.bounds
        guard b.width > 0, b.height > 0 else { return .zero }
        let width = size.width * widthFraction
        let height = width * b.height / b.width
        return CGRect(x: (size.width - width) / 2, y: (size.height - height) / 2,
                      width: width, height: height)
    }

    // MARK: Goop layer (the mask)

    private func drawGoop(_ ctx: inout GraphicsContext, rect: CGRect, h: CGFloat) {
        let t = time
        // Sharpens as the word sets, so the edge goes from soft goop to the
        // letterform.
        let blur = h * (0.05 - 0.035 * smoothstep(1.9, Self.landing, t))
        ctx.addFilter(.alphaThreshold(min: 0.5, color: .white))
        ctx.addFilter(.blur(radius: blur))
        ctx.drawLayer { layer in
            // The word pools in under the drops. Below the threshold it shows
            // nothing on its own, so it fills first where drops have gathered.
            let pooled = smoothstep(0.85, 1.9, t)
            if pooled > 0 {
                let transform = word.transform(into: rect)
                var path = Path()
                for glyph in word.glyphs { path.addPath(Path(glyph), transform: transform) }
                layer.fill(path, with: .color(.white.opacity(pooled)))
            }
            for i in 0..<Self.targets.count {
                let drop = self.drop(i, rect: rect, h: h)
                guard drop.radius > 0.2 else { continue }
                layer.fill(Path(ellipseIn: CGRect(x: drop.centre.x - drop.radius,
                                                  y: drop.centre.y - drop.radius,
                                                  width: drop.radius * 2,
                                                  height: drop.radius * 2)),
                           with: .color(.white))
            }
        }
    }

    // MARK: Colour inside the mask

    private func drawBody(_ ctx: inout GraphicsContext, size: CGSize, rect: CGRect, h: CGFloat) {
        ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .color(Palette.accent))
        // Darker toward the foot of the word: the liquid's depth.
        ctx.fill(Path(rect.insetBy(dx: -h, dy: -h * 0.6)),
                 with: .linearGradient(Gradient(colors: [.black.opacity(0), .black.opacity(0.22)]),
                                       startPoint: CGPoint(x: rect.midX, y: rect.midY),
                                       endPoint: CGPoint(x: rect.midX, y: rect.maxY + h * 0.2)))
    }

    private func drawGloss(_ ctx: inout GraphicsContext, size: CGSize, rect: CGRect, h: CGFloat) {
        let t = time
        // The wet top: light falling from above, strongest at the top edge.
        ctx.fill(Path(rect.insetBy(dx: -h, dy: -h * 0.6)),
                 with: .linearGradient(Gradient(colors: [.white.opacity(0.5), .white.opacity(0)]),
                                       startPoint: CGPoint(x: rect.midX, y: rect.minY - h * 0.1),
                                       endPoint: CGPoint(x: rect.midX, y: rect.minY + h * 0.5)))

        // A specular on each drop, toward the top-right where §5a puts the
        // light. It fades as the drop melts into the word, or the letters
        // would end up spotted.
        for i in 0..<Self.targets.count {
            let drop = self.drop(i, rect: rect, h: h)
            let shine = drop.radius * 0.32
            guard shine > 0.3, drop.loose > 0.05 else { continue }
            let c = CGPoint(x: drop.centre.x + drop.radius * 0.35, y: drop.centre.y - drop.radius * 0.38)
            ctx.fill(Path(ellipseIn: CGRect(x: c.x - shine, y: c.y - shine * 0.8,
                                            width: shine * 2, height: shine * 1.6)),
                     with: .color(.white.opacity(0.7 * drop.loose)))
        }

        // One bright sweep across the word as it lands.
        let sweep = smoothstep(Self.landing - 0.05, Self.landing + 0.7, t)
        if sweep > 0, sweep < 1 {
            let x = rect.minX - h * 2 + (rect.width + h * 4) * sweep
            var band = Path()
            band.move(to: CGPoint(x: x - h * 0.2, y: rect.maxY + h))
            band.addLine(to: CGPoint(x: x + h * 0.5, y: rect.minY - h))
            band.addLine(to: CGPoint(x: x + h * 1.0, y: rect.minY - h))
            band.addLine(to: CGPoint(x: x + h * 0.3, y: rect.maxY + h))
            band.closeSubpath()
            var soft = ctx
            soft.addFilter(.blur(radius: h * 0.12))
            soft.fill(band, with: .color(.white.opacity(0.55 * sin(.pi * sweep))))
        }
    }

    // MARK: Drops

    private struct Drop {
        var centre: CGPoint
        var radius: CGFloat
        /// 1 while the drop is its own thing, 0 once it has melted in.
        var loose: Double
    }

    /// Where drop `i` is at `time`. Arithmetic on the index, never
    /// `hashValue`, so the reveal is the same every launch (§8.35).
    private func drop(_ i: Int, rect: CGRect, h: CGFloat) -> Drop {
        let n = Self.targets.count
        let t = time
        let target = Self.targets[i].applying(word.transform(into: rect))
        let centre = CGPoint(x: rect.midX, y: rect.midY)

        // Arrivals are scrambled across the word rather than left to right.
        let delay = 0.08 + Double((i * 7) % n) / Double(n) * 0.8
        let travel = 0.85 + Double((i * 5) % 9) * 0.04
        let u = min(max((t - delay) / travel, 0), 1)
        let arrived = delay + travel

        // In from beyond the frame, every direction, by the golden angle.
        let angle = Double(i) * 2.39996 + 0.4
        let reach = max(rect.width, h * 6) * (0.75 + 0.08 * Double(i % 5))
        let start = CGPoint(x: centre.x + CGFloat(cos(angle)) * reach,
                            y: centre.y + CGFloat(sin(angle)) * reach)
        // A curved path, alternating sides, so the drops swirl in.
        let mid = CGPoint(x: (start.x + target.x) / 2, y: (start.y + target.y) / 2)
        let dx = target.x - start.x, dy = target.y - start.y
        let side: CGFloat = i % 2 == 0 ? 0.35 : -0.35
        let control = CGPoint(x: mid.x - dy * side, y: mid.y + dx * side)

        // Ease out with a small overshoot past the target, then back.
        let e = easeOutBack(u)
        var p: CGPoint
        if e <= 1 {
            let s = CGFloat(e), r = 1 - s
            p = CGPoint(x: r * r * start.x + 2 * r * s * control.x + s * s * target.x,
                        y: r * r * start.y + 2 * r * s * control.y + s * s * target.y)
        } else {
            let k = CGFloat(e - 1) * 0.6
            p = CGPoint(x: target.x + (target.x - control.x) * k,
                        y: target.y + (target.y - control.y) * k)
        }

        // Jiggle once landed, dying away.
        if t > arrived {
            let decay = CGFloat(exp(-(t - arrived) * 3.2))
            p.x += CGFloat(sin(t * 11 + Double(i))) * h * 0.035 * decay
            p.y += CGFloat(cos(t * 9 + Double(i) * 1.7)) * h * 0.035 * decay
        }

        let base = h * (0.09 + 0.06 * CGFloat((i * 3) % 5) / 4)
        let melt = smoothstep(arrived + 0.15, arrived + 0.9, t)
        let gone = smoothstep(1.95, Self.landing - 0.05, t)
        let radius = u <= 0 ? 0 : base * CGFloat(1 - 0.8 * melt) * CGFloat(1 - gone)
        return Drop(centre: p, radius: radius, loose: (1 - melt) * (1 - gone))
    }

    private func easeOutBack(_ u: Double) -> Double {
        let c1 = 1.2, c3 = c1 + 1
        let v = u - 1
        return 1 + c3 * v * v * v + c1 * v * v
    }

    /// The landing as a damped bounce: positive is wide and short. Zero
    /// before the landing and after it has rung out.
    private func wobble(_ t: Double) -> CGFloat {
        let s = t - Self.landing
        guard s > 0, s < 1.2 else { return 0 }
        return CGFloat(sin(s * 2 * .pi / 0.36) * exp(-s * 5.5))
    }
}

private func smoothstep(_ a: Double, _ b: Double, _ x: Double) -> Double {
    let u = min(max((x - a) / (b - a), 0), 1)
    return u * u * (3 - 2 * u)
}

// MARK: - Clock

/// Runs a `GoopMark` from `start`, and stops redrawing once it has settled.
/// `start == nil` draws the finished word.
struct GoopClock: View {
    var start: Date?
    var widthFraction: CGFloat = 0.78

    var body: some View {
        TimelineView(.animation(minimumInterval: nil, paused: start == nil)) { timeline in
            let t = start.map { timeline.date.timeIntervalSince($0) } ?? GoopMark.settled
            GoopMark(time: min(t, GoopMark.settled), widthFraction: widthFraction)
        }
    }
}

// MARK: - Intro

struct IntroLiquidView: View {
    var onFinish: () -> Void

    @Environment(\.glassReduceMotion) private var reduceMotion

    @State private var backdrop: Double = 0
    @State private var drift = false
    @State private var start: Date?
    @State private var markOpacity: Double = 1
    @State private var scale: CGFloat = 1
    @State private var leaving = false
    @State private var finished = false
    @State private var sequence: Task<Void, Error>?

    var body: some View {
        ZStack {
            IntroBackdrop(opacity: backdrop, drift: drift)
            GoopClock(start: start, widthFraction: 0.74)
                .ignoresSafeArea()
                .scaleEffect(scale)
                .opacity(markOpacity)
        }
        .opacity(leaving ? 0 : 1)
        .contentShape(Rectangle())
        .onTapGesture { finish(skipped: true) }
        .onAppear(perform: run)
        .onDisappear { sequence?.cancel() }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Glass")
        .accessibilityAddTraits(.isButton)
        .accessibilityHint("Double tap to skip")
        .accessibilityAction { finish(skipped: true) }
    }

    // MARK: Choreography

    private func run() {
        guard sequence == nil else { return }
        SoundEffects.intro()

        guard !reduceMotion else {
            // The finished word, faded in. `start` stays nil.
            markOpacity = 0
            withAnimation(.easeOut(duration: 0.5)) { backdrop = 1; markOpacity = 1 }
            sequence = Task { @MainActor in
                try await sleep(2.8)
                finish()
            }
            return
        }

        sequence = Task { @MainActor in
            withAnimation(.easeOut(duration: 0.6)) { backdrop = 1 }
            drift = true
            start = Date()

            // Soft taps as the first drops and then the bulk of them land.
            try await sleep(1.0)
            Haptics.impact(.soft, intensity: 0.5)
            try await sleep(0.5)
            Haptics.impact(.soft, intensity: 0.6)

            // The word sets on the audio's peak.
            try await sleep(GoopMark.landing - 1.5)
            Haptics.impact(.medium, intensity: 0.85)

            try await sleep(1.9)
            finish()
        }
    }

    private func sleep(_ seconds: Double) async throws {
        try await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000))
    }

    private func finish(skipped: Bool = false) {
        guard !finished else { return }
        finished = true
        sequence?.cancel()
        if skipped {
            SoundEffects.stop(.intro, fadeDuration: reduceMotion ? 0.2 : 0.45)
        }

        guard !reduceMotion else { onFinish(); return }
        withAnimation(.easeIn(duration: 0.45)) {
            leaving = true
            scale = 1.05
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.45, execute: onFinish)
    }
}

// MARK: - Shop preview

/// The Liquid intro at card size, on the same clock as the launch screen.
/// Runs on appear and again whenever `playToken` changes.
struct GoopReveal: View {
    let playToken: Int

    @Environment(\.glassReduceMotion) private var reduceMotion
    @State private var start: Date?
    @State private var run: Task<Void, Never>?

    var body: some View {
        GoopClock(start: start, widthFraction: 0.7)
            .frame(height: 150)
            .onAppear { play() }
            .onChange(of: playToken) { _ in play() }
            .onDisappear { run?.cancel(); run = nil; start = nil }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Drops of liquid pooling into the word Glass")
    }

    private func play() {
        run?.cancel()
        guard !reduceMotion else { start = nil; return }
        start = Date()
        // Stop redrawing once it has set.
        run = Task { @MainActor in
            try? await Task.sleep(nanoseconds: UInt64(GoopMark.settled * 1_000_000_000))
            guard !Task.isCancelled else { return }
            start = nil
        }
    }
}
