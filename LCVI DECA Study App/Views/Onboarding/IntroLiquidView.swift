//
//  IntroLiquidView.swift
//  LCVI DECA Study App
//
//  The Liquid launch reveal. Glossy liquid drips down from the top of the
//  screen into each letter of "Glass" and fills it from the bottom up, like a
//  mould. The surface sloshes as it rises, the streams break off, and the word
//  sets on the intro audio's peak. Then a few drops gather under the letters,
//  stretch, and fall away.
//
//  It is the second version. The first flew drops in from every side and
//  pooled them into the word, and was rejected as not reading as liquid.
//
//  The liquid is metaballs drawn in Core Graphics, the way §4's earlier AI
//  reveal was: one `Canvas` layer of shapes is blurred and then
//  `alphaThreshold`ed, so a stream, the pool it lands in and a hanging drop
//  join with necks rather than overlapping. `GraphicsContext` filters and
//  `clip(to:)` are iOS 15, which clears the 16.4 floor with no Metal (§5).
//  Affordable because it is transient.
//
//  The blur is kept small against the thinnest shape on purpose: a blur wide
//  against its own stroke flattens the peak under the threshold and the shape
//  vanishes (§4 records that trap). A stream is at its thinnest 0.078 of the
//  word's height, where a swelling pinches it at the top, and the blur is at
//  most 0.035 of it.
//

import SwiftUI

// MARK: - Mark

/// "Glass" filled with liquid, at a given time into the reveal. Shared by the
/// launch intro, the Shop preview and the Shop row.
///
/// Fills whatever it is given, so the streams fall from its top edge, and
/// fits the word into a centred box `widthFraction` of the width. Every
/// distance is a multiple of the word's height, so the same reveal works at
/// 46pt in a Shop row and full screen at launch. A pure function of `time`.
struct GoopMark: View {
    var time: Double
    var widthFraction: CGFloat = 0.78

    /// The word has set: the audio's peak.
    static let landing: Double = 2.4
    /// Drops hanging from the letters, mid-stretch. The still used for the
    /// Shop row and under Reduce Motion.
    static let rest: Double = 3.25
    /// The last drop has fallen off the bottom.
    static let end: Double = 4.4

    static let word = WordGlyphs.glass
    private var word: WordGlyphs { Self.word }

    /// When each letter's stream starts, in letter order. Not left to right:
    /// a little out of order reads as liquid finding its own way.
    private static let starts: [Double] = [0.12, 0.42, 0.27, 0.57, 0.72]
    private static let fall: Double = 0.42
    private static let pour: Double = 0.95
    private static let breakOff: Double = 0.26

    /// When letter `i`'s stream hits the bottom of its letter. The intro taps
    /// on these.
    static func impact(_ i: Int) -> Double { starts[min(i, starts.count - 1)] + fall }
    static var letterCount: Int { min(starts.count, word.glyphs.count) }

    var body: some View {
        GeometryReader { geo in
            let size = geo.size
            let rect = wordRect(in: size)
            let h = max(1, rect.height)
            let squash = wobble(time)

            ZStack {
                Canvas { ctx, size in drawBody(&ctx, size: size, rect: rect, h: h) }
                Canvas { ctx, size in drawGloss(&ctx, size: size, rect: rect, h: h) }
            }
            .mask {
                Canvas { ctx, size in drawLiquid(&ctx, size: size, rect: rect, h: h) }
            }
            // Rendered as one offscreen image. Without it the blur and the
            // threshold run on the CPU over the whole screen every frame, and
            // in the simulator the fill skipped from empty to full.
            .drawingGroup()
            .shadow(color: Palette.shadow.opacity(0.28), radius: h * 0.14, y: h * 0.08)
            // A jelly landing: wider and shorter, then back, about the base
            // of the word.
            .scaleEffect(x: 1 + 0.04 * squash, y: 1 - 0.06 * squash,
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

    // MARK: Liquid (the mask)

    private func drawLiquid(_ ctx: inout GraphicsContext, size: CGSize, rect: CGRect, h: CGFloat) {
        let t = time
        // Soft while it moves, sharpening into the letterform as it sets.
        let blur = h * (0.035 - 0.024 * smoothstep(1.9, Self.landing, t))
        ctx.addFilter(.alphaThreshold(min: 0.5, color: .white))
        ctx.addFilter(.blur(radius: blur))
        let transform = word.transform(into: rect)

        ctx.drawLayer { layer in
            for i in 0..<Self.letterCount {
                let glyph = Path(word.glyphs[i]).applying(transform)
                let box = glyph.boundingRect
                let stream = self.stream(i, box: box, h: h)

                // The letter, filled up to the surface.
                if stream.fill > 0 {
                    layer.drawLayer { letter in
                        letter.clip(to: surface(box: box, level: stream.level,
                                                slosh: stream.slosh, h: h, phase: Double(i)))
                        letter.fill(glyph, with: .color(.white))
                    }
                }

                // The stream: thin where it leaves the top and thicker as it
                // falls, with bulges running down it, and a rounder head while
                // it is falling.
                if stream.bottom > stream.top {
                    layer.fill(column(stream, h: h, phase: Double(i)), with: .color(.white))
                    if stream.headRadius > 0 {
                        layer.fill(circle(CGPoint(x: stream.x, y: stream.bottom - stream.headRadius * 0.6),
                                          stream.headRadius),
                                   with: .color(.white))
                    }
                }

                // A splat where it lands, spreading along the bottom of the
                // letter and sinking into the pool. Clipped to the letter, or
                // it hangs below it as a bar.
                let age = t - Self.impact(i)
                if age > 0, age < 0.35 {
                    let u = CGFloat(age / 0.35)
                    let r = h * 0.18 * (1 - u * 0.6)
                    layer.drawLayer { splat in
                        splat.clip(to: glyph)
                        splat.fill(Path(ellipseIn: CGRect(x: box.midX - r * (1 + u), y: box.maxY - r * 1.2,
                                                          width: r * 2 * (1 + u), height: r * 1.2)),
                                   with: .color(.white))
                    }
                }

                for splash in splashes(i, box: box, h: h) {
                    layer.fill(circle(splash.centre, splash.radius), with: .color(.white))
                }
            }

            for drip in drips(rect: rect, size: size, h: h) {
                layer.fill(Path(roundedRect: CGRect(x: drip.x - drip.neck / 2, y: drip.top,
                                                    width: drip.neck, height: max(0, drip.headY - drip.top)),
                                cornerRadius: drip.neck / 2),
                           with: .color(.white))
                layer.fill(circle(CGPoint(x: drip.x, y: drip.headY), drip.head), with: .color(.white))
            }
        }
    }

    /// The stream's outline: 0.10 of the word's height at the top widening to
    /// 0.18 at the bottom, about a letter's stroke, with swellings that
    /// travel down it.
    private func column(_ stream: Stream, h: CGFloat, phase: Double) -> Path {
        let top = stream.top, bottom = stream.bottom
        let length = max(1, bottom - top)
        let steps = max(4, Int(length / (h * 0.25)))
        func half(_ y: CGFloat) -> CGFloat {
            let along = (y - top) / length
            let base = h * (0.05 + 0.04 * along)
            let swell = 1 + 0.22 * sin(Double(y / h) * 3.2 - time * 13 + phase)
            return base * CGFloat(swell)
        }
        var p = Path()
        for k in 0...steps {
            let y = top + length * CGFloat(k) / CGFloat(steps)
            let point = CGPoint(x: stream.x - half(y), y: y)
            if k == 0 { p.move(to: point) } else { p.addLine(to: point) }
        }
        for k in stride(from: steps, through: 0, by: -1) {
            let y = top + length * CGFloat(k) / CGFloat(steps)
            p.addLine(to: CGPoint(x: stream.x + half(y), y: y))
        }
        p.closeSubpath()
        return p
    }

    /// Everything below a sloshing line at `level`, and wide enough to cover
    /// the letter however far it sloshes.
    private func surface(box: CGRect, level: CGFloat, slosh: CGFloat, h: CGFloat, phase: Double) -> Path {
        var p = Path()
        let pad = h * 0.3
        let left = box.minX - pad, right = box.maxX + pad
        p.move(to: CGPoint(x: left, y: box.maxY + pad))
        let steps = 14
        for k in 0...steps {
            let x = left + (right - left) * CGFloat(k) / CGFloat(steps)
            let wave = sin(Double(x / h) * 5.5 + time * 9 + phase) * 0.6
                + sin(Double(x / h) * 2.3 - time * 6 + phase * 1.7) * 0.4
            p.addLine(to: CGPoint(x: x, y: level + slosh * CGFloat(wave)))
        }
        p.addLine(to: CGPoint(x: right, y: box.maxY + pad))
        p.closeSubpath()
        return p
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

        // A lit edge down each stream, toward the top-right where §5a puts the
        // light, so it reads as a rod of liquid rather than a flat band.
        let transform = word.transform(into: rect)
        for i in 0..<Self.letterCount {
            let box = Path(word.glyphs[i]).applying(transform).boundingRect
            let stream = self.stream(i, box: box, h: h)
            guard stream.bottom > stream.top else { continue }
            let w = h * 0.14
            ctx.fill(Path(roundedRect: CGRect(x: stream.x + w * 0.1, y: stream.top,
                                              width: w * 0.16, height: stream.bottom - stream.top),
                          cornerRadius: w * 0.08),
                     with: .color(.white.opacity(0.4)))
        }

        // A specular on each hanging drop.
        for drip in drips(rect: rect, size: size, h: h) where drip.head > h * 0.02 {
            let s = drip.head * 0.34
            let c = CGPoint(x: drip.x + drip.head * 0.32, y: drip.headY - drip.head * 0.36)
            ctx.fill(Path(ellipseIn: CGRect(x: c.x - s, y: c.y - s * 0.8, width: s * 2, height: s * 1.6)),
                     with: .color(.white.opacity(0.7)))
        }

        // One bright sweep across the word as it sets.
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

    // MARK: Streams

    private struct Stream {
        var x: CGFloat
        /// Where the column starts and ends, top to bottom.
        var top: CGFloat
        var bottom: CGFloat
        var headRadius: CGFloat
        /// The surface's height and how much it sloshes.
        var level: CGFloat
        var slosh: CGFloat
        /// 0 until the stream lands, then how full the letter is.
        var fill: Double
    }

    /// Letter `i`'s stream and pool at `time`. Arithmetic on the index, never
    /// `hashValue`, so the reveal is the same every launch (§8.35).
    private func stream(_ i: Int, box: CGRect, h: CGFloat) -> Stream {
        let t = time
        let start = Self.starts[i]
        let landed = start + Self.fall
        let poured = landed + Self.pour
        let x = box.midX
        let sky = -h * 0.6

        // Falling under gravity: slow off the top, fast into the letter.
        let fallU = min(max((t - start) / Self.fall, 0), 1)
        let head = sky + (box.maxY - sky) * CGFloat(fallU * fallU)

        // Filling from the bottom up, eased so it slows as it brims.
        let fillU = min(max((t - landed) / Self.pour, 0), 1)
        let fill = 1 - pow(1 - fillU, 2.2)
        let level = box.maxY - (box.height + h * 0.08) * CGFloat(fill)

        // The stream thins away from the top once the pour is done.
        let breakU = min(max((t - poured) / Self.breakOff, 0), 1)
        let top = sky + (level - sky) * CGFloat(breakU * breakU)

        let bottom: CGFloat
        if t < start { bottom = sky }
        else if t < landed { bottom = head }
        else { bottom = level + h * 0.04 }

        // A big slosh as the stream lands, settling as the letter fills, and
        // a last ripple that dies away after.
        let slosh = h * CGFloat(0.05 * (1 - fill) + 0.02 * exp(-max(0, t - poured) * 4))

        return Stream(x: x, top: breakU >= 1 ? bottom : top, bottom: bottom,
                      headRadius: t < landed && t > start ? h * 0.13 : 0,
                      level: level, slosh: t < landed ? 0 : slosh,
                      fill: t < landed ? 0 : max(fill, 0.02))
    }

    private struct Splash {
        var centre: CGPoint
        var radius: CGFloat
    }

    /// Three droplets thrown up where a stream lands, falling back in.
    private func splashes(_ i: Int, box: CGRect, h: CGFloat) -> [Splash] {
        let age = time - Self.impact(i)
        guard age > 0, age < 0.42 else { return [] }
        let a = CGFloat(age)
        return (0..<3).map { k in
            let vx = h * CGFloat([-0.9, 0.15, 0.85][k])
            let vy = -h * CGFloat([1.7, 2.2, 1.5][k])
            let g = h * 9
            return Splash(centre: CGPoint(x: box.midX + vx * a,
                                          y: box.maxY - h * 0.05 + vy * a + 0.5 * g * a * a),
                          radius: h * 0.045 * CGFloat(1 - age / 0.42))
        }
    }

    // MARK: Hanging drops

    private struct Drip {
        var x: CGFloat
        var top: CGFloat
        var headY: CGFloat
        var head: CGFloat
        var neck: CGFloat
    }

    /// Drops that gather under three letters once the word has set, stretch,
    /// and fall off the bottom.
    private func drips(rect: CGRect, size: CGSize, h: CGFloat) -> [Drip] {
        let t = time
        let transform = word.transform(into: rect)
        // Under the G, the a and the last s, where the letters are round at
        // the bottom so a drop has somewhere to hang from.
        let picks: [(letter: Int, at: CGFloat, delay: Double)] = [(0, 0.55, 0.0), (2, 0.62, 0.22), (4, 0.45, 0.12)]
        return picks.compactMap { pick in
            guard pick.letter < Self.letterCount else { return nil }
            let box = Path(word.glyphs[pick.letter]).applying(transform).boundingRect
            let begin = Self.landing + 0.15 + pick.delay
            let stretchEnd = begin + 1.1
            guard t > begin else { return nil }
            let x = box.minX + box.width * pick.at
            let attach = box.maxY - h * 0.06

            if t < stretchEnd {
                // Swells and stretches, slowly then faster, like a drop
                // about to let go.
                let u = (t - begin) / (stretchEnd - begin)
                let length = h * CGFloat(0.12 + 0.48 * u * u)
                let head = h * CGFloat(0.05 + 0.05 * min(1, u * 1.6))
                return Drip(x: x, top: attach, headY: attach + length, head: head,
                            neck: h * CGFloat(0.07 - 0.035 * u))
            }

            // Let go: the head falls away and the neck springs back.
            let s = t - stretchEnd
            let headY = attach + h * 0.6 + h * CGFloat(0.5 * 14 * s * s + 0.6 * s)
            guard headY < size.height + h else { return nil }
            let back = max(0, 1 - s / 0.22)
            return Drip(x: x, top: attach, headY: headY, head: h * 0.1,
                        neck: h * 0.035 * CGFloat(back))
        }
    }

    private func circle(_ c: CGPoint, _ r: CGFloat) -> Path {
        Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2))
    }

    /// The landing as a damped bounce: positive is wide and short.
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

/// Runs a `GoopMark` from `start`. With no start it draws `still`.
struct GoopClock: View {
    var start: Date?
    var still: Double = GoopMark.rest
    var widthFraction: CGFloat = 0.78

    var body: some View {
        TimelineView(.animation(minimumInterval: nil, paused: start == nil)) { timeline in
            let t = start.map { timeline.date.timeIntervalSince($0) } ?? still
            GoopMark(time: min(t, GoopMark.end), widthFraction: widthFraction)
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
            // The filled word with its drops hanging, faded in.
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

            // A soft tap as each stream lands, in the order they land.
            var elapsed = 0.0
            let impacts = (0..<GoopMark.letterCount).map(GoopMark.impact).sorted()
            for at in impacts {
                try await sleep(at - elapsed)
                elapsed = at
                Haptics.impact(.soft, intensity: 0.5)
            }

            // The word sets on the audio's peak.
            try await sleep(GoopMark.landing - elapsed)
            Haptics.impact(.medium, intensity: 0.85)

            try await sleep(1.9)
            finish()
        }
    }

    private func sleep(_ seconds: Double) async throws {
        guard seconds > 0 else { return }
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
/// Runs on appear and again whenever `playToken` changes, then holds the
/// finished word.
struct GoopReveal: View {
    let playToken: Int

    @Environment(\.glassReduceMotion) private var reduceMotion
    @State private var start: Date?
    @State private var still = GoopMark.rest
    @State private var run: Task<Void, Never>?

    var body: some View {
        GoopClock(start: start, still: still, widthFraction: 0.7)
            .frame(height: 170)
            .onAppear { play() }
            .onChange(of: playToken) { _ in play() }
            .onDisappear { run?.cancel(); run = nil; start = nil }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Liquid dripping into the letters of the word Glass and filling them")
    }

    private func play() {
        run?.cancel()
        guard !reduceMotion else { start = nil; still = GoopMark.rest; return }
        start = Date()
        // Stop redrawing once the last drop has gone.
        run = Task { @MainActor in
            try? await Task.sleep(nanoseconds: UInt64(GoopMark.end * 1_000_000_000))
            guard !Task.isCancelled else { return }
            still = GoopMark.end
            start = nil
        }
    }
}
