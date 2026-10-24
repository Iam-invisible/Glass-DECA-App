//
//  IntroLiquidView.swift
//  LCVI DECA Study App
//
//  The Liquid launch reveal. A sheet of glossy goop drops down the screen as
//  if down a pane of glass, slides over "Glass", and falls away. The letters
//  are sticky: goop clings to them, strings stretch back to the falling sheet
//  and snap, and what is left on the letters gathers into drips that swell,
//  pinch off and fall.
//
//  It is the third version, and the first two are worth knowing so neither is
//  rebuilt. Drops flying in from every side and pooling into the word read
//  as not liquid at all. Streams pouring into each letter like a mould read
//  as scripted. This one is asked for as a sheet that obeys the physics of a
//  viscous liquid.
//
//  The physics is closed-form rather than simulated, so every frame is a pure
//  function of time and the Shop row can draw any moment exactly. Two
//  stepping simulations were prototyped first and rejected: a thin-film model
//  either never cleared the glass or ran like water, and a spring mesh tore
//  into sand. What is modelled instead:
//
//  - The sheet falls under gravity against drag, so it starts slow and
//    reaches a terminal speed: d(t) = v(t − (1 − e^(−kt))/k).
//  - Its leading edge fingers, and the fingers grow as it falls. Columns run
//    at slightly different speeds, which is what makes a falling viscous
//    front lumpy rather than straight.
//  - Where the sheet has slid over a letter, goop clings: a lip under each
//    letter and a heap on top. Strings stretch from the letter to the sheet's
//    trailing edge as it falls away, thin as they lengthen, and snap at a
//    length that varies.
//  - A drip is a viscous thread hanging under its own weight. Its strain rate
//    grows with its length, so dL/dt = kL² and L(t) = L₀ / (1 − kL₀t): slow
//    at first, then accelerating into a pinch. A pinched drop falls under
//    gravity, and the stub left behind grows a smaller drip.
//
//  Drawn as metaballs: every shape goes into one `Canvas` layer that is
//  blurred and `alphaThreshold`ed, so a drip, its lip and the letter join with
//  necks. `.drawingGroup()` puts the blur on the GPU (§5's no-Metal rule is
//  about compiling shaders, not this). Without it the simulator skipped whole
//  seconds of an earlier version.
//

import SwiftUI

// MARK: - Mark

/// "Glass" with goop falling over it, at a given time into the reveal.
/// Shared by the launch intro, the Shop preview and the Shop row.
///
/// Fills whatever it is given, so the sheet falls from its top edge, and
/// fits the word into a centred box `widthFraction` of the width. Every
/// distance is a multiple of the word's height, so the same reveal works at
/// 46pt in a Shop row and full screen at launch.
struct GoopMark: View {
    var time: Double
    var widthFraction: CGFloat = 0.78

    /// The audio's peak, by which the sheet has gone and the drips are forming.
    static let landing: Double = 2.4
    /// Drips hanging and stretching. The still for the Shop row and for
    /// Reduce Motion.
    static let rest: Double = 2.45
    /// The last drop is off the bottom.
    static let end: Double = 4.4

    static let word = WordGlyphs.glass

    var body: some View {
        GeometryReader { geo in
            let layout = GoopLayout.make(size: geo.size, widthFraction: widthFraction)
            let goop = layout.goop(at: time)
            let h = layout.h

            ZStack {
                Canvas { ctx, size in
                    ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .color(Palette.accent))
                }
                Canvas { ctx, size in drawLight(&ctx, size: size, goop: goop, layout: layout, t: time) }
            }
            .mask {
                Canvas { ctx, _ in
                    ctx.addFilter(.alphaThreshold(min: 0.5, color: .white))
                    ctx.addFilter(.blur(radius: layout.spacing * 0.45))
                    ctx.drawLayer { layer in
                        layer.fill(goop, with: .color(.white))
                    }
                }
            }
            .drawingGroup()
            .shadow(color: Palette.shadow.opacity(0.28), radius: h * 0.14, y: h * 0.08)
        }
        .accessibilityHidden(true)
    }

    /// Light from the top-right, where §5a puts it for every material: a lit
    /// rim on the edges that face it and a darker one on those that face away,
    /// made by subtracting a blurred, shifted copy of the goop. The word also
    /// gets a wet top.
    private func drawLight(_ ctx: inout GraphicsContext, size: CGSize, goop: Path, layout: GoopLayout, t: Double) {
        let h = layout.h
        let all = Path(CGRect(origin: .zero, size: size))
        ctx.drawLayer { rim in
            rim.fill(all, with: .color(.white.opacity(0.5)))
            rim.blendMode = .destinationOut
            rim.addFilter(.blur(radius: h * 0.06))
            rim.translateBy(x: -h * 0.045, y: h * 0.06)
            rim.fill(goop, with: .color(.black))
        }
        ctx.drawLayer { shade in
            shade.fill(all, with: .color(.black.opacity(0.22)))
            shade.blendMode = .destinationOut
            shade.addFilter(.blur(radius: h * 0.08))
            shade.translateBy(x: h * 0.05, y: -h * 0.07)
            shade.fill(goop, with: .color(.black))
        }
        // The wet top is the letters' own, so it is clipped to them (across
        // the whole box it drew a light stripe over the passing sheet), and
        // it comes up only once the sheet has cleared them, or the word
        // showed through the sheet.
        let clear = layout.clearsWord
        let shine = 0.35 * min(1, max(0, (t - clear) / 0.3))
        guard shine > 0 else { return }
        let rect = layout.wordRect
        ctx.clip(to: layout.word)
        ctx.fill(Path(rect.insetBy(dx: -h, dy: -h * 0.4)),
                 with: .linearGradient(Gradient(colors: [.white.opacity(shine), .white.opacity(0)]),
                                       startPoint: CGPoint(x: rect.midX, y: rect.minY - h * 0.1),
                                       endPoint: CGPoint(x: rect.midX, y: rect.minY + h * 0.45)))
    }
}

// MARK: - Layout and physics

/// Everything about the reveal that depends only on the size it is drawn at,
/// worked out once and cached, plus the physics as a function of time.
final class GoopLayout {
    let size: CGSize
    let wordRect: CGRect
    /// The word's height. Every distance below is a multiple of it.
    let h: CGFloat
    /// Distance between the sheet's columns.
    let spacing: CGFloat
    let word: Path
    private let columns: [CGFloat]
    /// Where each column crosses ink: the top and bottom of the letter it
    /// passes over, or nil in the gaps and outside the word.
    private let ink: [(top: CGFloat, bottom: CGFloat)?]
    /// Columns that grow drips: ink columns at the peaks of a smooth field,
    /// at least four apart, so drips come in clumps rather than as a comb.
    private let sites: [Int]

    private static var cache: [String: GoopLayout] = [:]

    static func make(size: CGSize, widthFraction: CGFloat) -> GoopLayout {
        let key = "\(Int(size.width))x\(Int(size.height))x\(Int(widthFraction * 100))"
        if let hit = cache[key] { return hit }
        let made = GoopLayout(size: size, widthFraction: widthFraction)
        if cache.count > 8 { cache.removeAll() }
        cache[key] = made
        return made
    }

    private init(size: CGSize, widthFraction: CGFloat) {
        self.size = size
        let glyphs = GoopMark.word
        let b = glyphs.bounds
        let width = size.width * widthFraction
        let height = b.width > 0 ? width * b.height / b.width : 0
        let rect = CGRect(x: (size.width - width) / 2, y: (size.height - height) / 2,
                          width: width, height: height)
        wordRect = rect
        h = max(1, height)
        spacing = h * 0.09

        let transform = glyphs.transform(into: rect)
        var path = Path()
        var placed: [CGPath] = []
        for glyph in glyphs.glyphs {
            var t = transform
            if let p = glyph.copy(using: &t) { placed.append(p); path.addPath(Path(p)) }
        }
        word = path

        let over = h * 0.5
        var xs: [CGFloat] = []
        var x = -over
        while x <= size.width + over { xs.append(x); x += spacing }
        columns = xs

        let step = max(0.5, h / 48)
        ink = xs.map { x in
            guard x >= rect.minX, x <= rect.maxX else { return nil }
            var top: CGFloat?, bottom: CGFloat?
            var y = rect.minY - step
            while y <= rect.maxY + step {
                let p = CGPoint(x: x, y: y)
                if placed.contains(where: { $0.contains(p) }) {
                    if top == nil { top = y }
                    bottom = y
                }
                y += step
            }
            guard let top, let bottom else { return nil }
            return (top, bottom)
        }

        var picked: [Int] = []
        var last = -99
        for i in 1..<max(1, xs.count - 1) where ink[i] != nil {
            let f = Self.noise(Double(i) * 1.3, 5.1)
            if f >= Self.noise(Double(i - 1) * 1.3, 5.1), f >= Self.noise(Double(i + 1) * 1.3, 5.1),
               f > -0.2, i - last >= 4 {
                picked.append(i)
                last = i
            }
        }
        sites = picked
    }

    // MARK: Physics

    /// When the sheet's trailing edge has passed the bottom of the word.
    var clearsWord: Double {
        time(toFall: wordRect.maxY - (-h * 0.2 - sheetLength), speed: 0.93)
    }

    /// Terminal speed and drag rate, in word heights per second.
    private var terminal: CGFloat { h * 11 }
    private let drag: Double = 5
    private var sheetLength: CGFloat { h * 4 }
    private var gravity: CGFloat { h * 38 }

    /// Distance fallen from rest against drag.
    private func fallen(_ t: Double) -> CGFloat {
        guard t > 0 else { return 0 }
        return terminal * CGFloat(t - (1 - exp(-drag * t)) / drag)
    }

    /// When a column moving at `speed` has fallen `distance`. Monotonic, so a
    /// bisection is exact enough and cheap.
    private func time(toFall distance: CGFloat, speed: CGFloat) -> Double {
        guard distance > 0 else { return 0 }
        var lo = 0.0, hi = 12.0
        for _ in 0..<32 {
            let mid = (lo + hi) / 2
            if fallen(mid) * speed < distance { lo = mid } else { hi = mid }
        }
        return hi
    }

    /// A smooth field across the columns: three sines, never `hashValue`, so
    /// the reveal is the same on every launch (§8.35).
    static func noise(_ u: Double, _ seed: Double) -> Double {
        sin(u * 0.29 + seed) * 0.5 + sin(u * 0.71 + seed * 2.1) * 0.3 + sin(u * 1.73 + seed * 3.3) * 0.2
    }

    /// Every shape of goop at `t`, and the word once the sheet has reached it,
    /// as one path for the threshold to melt together.
    func goop(at t: Double) -> Path {
        var path = Path()
        let w0 = spacing * 1.8
        let start = -h * 0.2

        for (i, x) in columns.enumerated() {
            let u = Double(i) * 0.55
            let lump = CGFloat(max(0, Self.noise(u, 1.3))) * h * 1.6
            let speed = 1 + CGFloat(Self.noise(u, 4.2)) * 0.07
            let d = fallen(t) * speed
            // The fingers on the leading edge grow as it falls.
            let grow = min(1, d / (h * 8))
            let bottom = start + d + lump * (0.3 + 0.7 * grow)
            let top = start - sheetLength + d
            if bottom > -h, top < size.height + h {
                capsule(&path, x: x, from: top, to: bottom, width: w0)
            }

            guard let ink = ink[i], bottom >= ink.top else { continue }
            // Goop left on the letter: a heap on top once the sheet has slid
            // past it, a lip underneath once it has cleared the letter.
            if t > time(toFall: ink.top - (start - sheetLength), speed: speed) {
                let heap = h * CGFloat(0.04 + 0.05 * (Self.noise(Double(i) * 1.7, 3.3) + 1) / 2)
                circle(&path, x: x, y: ink.top + heap * 0.2, r: heap)
            }
            if t > time(toFall: ink.bottom - (start - sheetLength), speed: speed) {
                let lip = h * CGFloat(0.045 + 0.03 * (Self.noise(Double(i) * 2.1, 8.8) + 1) / 2)
                circle(&path, x: x, y: ink.bottom + lip * 0.3, r: lip)
                // A string back to the falling sheet, thinning as it
                // stretches, until it snaps.
                let snap = h * CGFloat(0.6 + 1.6 * (Self.noise(Double(i) * 0.9, 9.4) + 1) / 2)
                let length = top - ink.bottom
                if length > 0, length < snap {
                    let s = length / snap
                    let neck = w0 * 0.55 * pow(1 - s, 0.6)
                    taper(&path, x: x, from: ink.bottom, to: top, top: neck, bottom: neck * 1.6)
                }
            }
        }

        for i in sites { drips(&path, column: i, at: t, width: w0) }

        if t > time(toFall: wordRect.minY - start, speed: 1) { path.addPath(word) }
        return path
    }

    /// One site's drips: each a thread hanging under its own weight that
    /// lengthens as L₀ / (1 − kL₀t), pinches at a length, and falls.
    private func drips(_ path: inout Path, column i: Int, at t: Double, width w0: CGFloat) {
        guard let ink = ink[i] else { return }
        let x = columns[i]
        let u = Double(i) * 0.55
        let speed = 1 + CGFloat(Self.noise(u, 4.2)) * 0.07
        var t0 = time(toFall: ink.bottom - (-h * 0.2 - sheetLength), speed: speed) + 0.05
        var k = 5.0 / Double(h) * (1 + 0.4 * Self.noise(Double(i) * 1.9, 6.6))
        var l0 = Double(h) * 0.14

        for generation in 0..<3 {
            guard t >= t0 else { return }
            let g = CGFloat(generation)
            let lmax = Double(h) * 0.9 * Double(1 - 0.2 * g)
            let pinch = t0 + (1 / (k * l0)) * (1 - l0 / lmax)
            if t < pinch {
                let length = CGFloat(l0 / (1 - k * l0 * (t - t0)))
                let p = CGFloat((t - t0) / (pinch - t0))
                let bulb = h * (0.09 + 0.08 * p) * (1 - 0.25 * g)
                let neck = w0 * 0.9 * pow(1 - p, 0.45) * (1 - 0.2 * g)
                taper(&path, x: x, from: ink.bottom, to: ink.bottom + length - bulb * 0.6,
                      top: neck, bottom: bulb * 1.4)
                circle(&path, x: x, y: ink.bottom + length, r: bulb)
                return
            }
            // Pinched: the drop falls under gravity from where it let go.
            let s = CGFloat(t - pinch)
            let y = ink.bottom + CGFloat(lmax) + h * 2 * s + 0.5 * gravity * s * s
            let bulb = h * 0.16 * (1 - 0.25 * g)
            if y - bulb * 2 < size.height + h {
                capsule(&path, x: x, from: y - bulb * 1.6, to: y + bulb, width: bulb * 2)
            }
            t0 = pinch + 0.1
            l0 *= 0.85
            k *= 1.15
        }
    }

    // MARK: Shapes

    private func capsule(_ path: inout Path, x: CGFloat, from top: CGFloat, to bottom: CGFloat, width: CGFloat) {
        guard bottom > top else { return }
        path.addRoundedRect(in: CGRect(x: x - width / 2, y: top, width: width, height: bottom - top),
                            cornerSize: CGSize(width: width / 2, height: width / 2))
    }

    private func circle(_ path: inout Path, x: CGFloat, y: CGFloat, r: CGFloat) {
        guard r > 0 else { return }
        path.addEllipse(in: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2))
    }

    private func taper(_ path: inout Path, x: CGFloat, from top: CGFloat, to bottom: CGFloat,
                       top wt: CGFloat, bottom wb: CGFloat) {
        guard bottom > top else { return }
        path.move(to: CGPoint(x: x - wt / 2, y: top))
        path.addLine(to: CGPoint(x: x + wt / 2, y: top))
        path.addLine(to: CGPoint(x: x + wb / 2, y: bottom))
        path.addLine(to: CGPoint(x: x - wb / 2, y: bottom))
        path.closeSubpath()
    }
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

/// The launch screen's clock, which is not the wall clock: the goop runs at
/// 0.4 speed while the sheet slides off the word and the strings snap, the
/// way a film slows for the one moment that matters, and is back to full
/// speed by the audio's peak. Ramps in and out over 0.15s of goop time, so
/// there is no jolt.
enum GoopTime {
    static let slowFrom = 1.1
    static let slowTo = 1.62
    static let slow = 0.4
    private static let ramp = 0.15
    private static let step = 0.002

    private static func speed(_ s: Double) -> Double {
        func smooth(_ a: Double, _ b: Double, _ x: Double) -> Double {
            let u = min(max((x - a) / (b - a), 0), 1)
            return u * u * (3 - 2 * u)
        }
        let into = smooth(slowFrom - ramp, slowFrom, s)
        let out = smooth(slowTo, slowTo + ramp, s)
        return 1 - (1 - slow) * into * (1 - out)
    }

    /// Goop time at each 2ms of real time, integrated once.
    private static let table: [Double] = {
        var out: [Double] = [0]
        var s = 0.0
        for _ in 0..<4000 {
            s += speed(s) * step
            out.append(s)
        }
        return out
    }()

    static func goop(atReal r: Double) -> Double {
        guard r > 0 else { return 0 }
        let i = r / step
        let lo = Int(i)
        guard lo + 1 < table.count else { return table.last! + (r - Double(table.count - 1) * step) }
        let f = i - Double(lo)
        return table[lo] * (1 - f) + table[lo + 1] * f
    }
}

/// The camera: a slow push-in, a shudder when the sheet hits the word, a
/// small bump on the audio's peak, and a lens flare across the word as it
/// lands. Pure functions of real time.
private struct GoopCamera {
    let r: Double

    /// When the sheet's leading edge reaches the word, in real time.
    static let contact = 0.8
    static let landing = GoopMark.landing

    var scale: CGFloat {
        let push = 1 + 0.07 * CGFloat(ease(min(1, r / 5)))
        return push * (1 + 0.018 * CGFloat(decay(r - Self.landing, rate: 7)))
    }

    var shake: CGSize {
        let s = r - Self.contact
        guard s > 0, s < 0.5 else { return .zero }
        let a = 5 * CGFloat(exp(-s * 9))
        return CGSize(width: a * CGFloat(sin(s * 71)), height: a * 0.7 * CGFloat(cos(s * 53)))
    }

    var flare: Double {
        let s = r - (Self.landing - 0.08)
        guard s > 0 else { return 0 }
        if s < 0.12 { return s / 0.12 }
        return max(0, 1 - (s - 0.12) / 0.9)
    }

    /// The word's own light, coming up as the sheet clears it.
    var glow: Double { min(1, max(0, (r - 1.6) / 0.8)) }

    private func ease(_ u: Double) -> Double { u * u * (3 - 2 * u) }
    private func decay(_ s: Double, rate: Double) -> Double {
        s > 0 ? sin(min(s, 0.12) / 0.12 * .pi / 2) * exp(-s * rate) : 0
    }
}

struct IntroLiquidView: View {
    var onFinish: () -> Void

    @Environment(\.glassReduceMotion) private var reduceMotion

    @State private var backdrop: Double = 0
    @State private var drift = false
    @State private var start: Date?
    @State private var bars: CGFloat = 0
    @State private var markOpacity: Double = 1
    @State private var leaving = false
    @State private var finished = false
    @State private var sequence: Task<Void, Error>?

    var body: some View {
        GeometryReader { geo in
            ZStack {
                IntroBackdrop(opacity: backdrop, drift: drift)

                TimelineView(.animation(minimumInterval: nil, paused: start == nil)) { timeline in
                    let real = start.map { timeline.date.timeIntervalSince($0) } ?? 99
                    let camera = GoopCamera(r: real)
                    let goopTime = start == nil ? GoopMark.rest : GoopTime.goop(atReal: real)
                    // The light and the flare are wider than the screen, so
                    // they are a background and an overlay on the mark rather
                    // than siblings in a stack: as siblings they widened it
                    // and pushed the word off the right edge (§8.71).
                    GoopMark(time: min(goopTime, GoopMark.end), widthFraction: 0.74)
                        .frame(width: geo.size.width, height: geo.size.height)
                        .background { wordLight(camera: camera, size: geo.size) }
                        .overlay { flare(camera: camera, size: geo.size) }
                    .scaleEffect(start == nil ? 1 : camera.scale)
                    .offset(start == nil ? .zero : camera.shake)
                }
                .opacity(markOpacity)

                letterbox(size: geo.size)
            }
        }
        .ignoresSafeArea()
        // A title sequence is shot in the dark, whatever the phone's setting.
        // Every palette role resolves to its dark value inside.
        .environment(\.colorScheme, .dark)
        .statusBarHidden(true)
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

    // MARK: Shots

    /// Black bars top and bottom, the frame of a wide film on a tall phone.
    private func letterbox(size: CGSize) -> some View {
        let bar = size.height * 0.11 * bars
        return VStack(spacing: 0) {
            Color.black.frame(height: bar)
            Spacer(minLength: 0)
            Color.black.frame(height: bar)
        }
        .allowsHitTesting(false)
    }

    /// A pool of light behind the word once the sheet has cleared it, in the
    /// accent, so the word reads as lit rather than printed.
    private func wordLight(camera: GoopCamera, size: CGSize) -> some View {
        Ellipse()
            .fill(Palette.accent.opacity(0.28 * camera.glow))
            .frame(width: size.width * 0.95, height: size.width * 0.42)
            .blur(radius: 46)
            .allowsHitTesting(false)
    }

    /// An anamorphic streak across the word as it lands: a hairline with a
    /// wide soft glow, and a bright point toward the top-right where the
    /// light comes from (§5a).
    private func flare(camera: GoopCamera, size: CGSize) -> some View {
        let a = camera.flare
        return ZStack {
            Capsule()
                .fill(Palette.accent.opacity(0.55 * a))
                .frame(width: size.width * 1.4, height: 18)
                .blur(radius: 14)
            Capsule()
                .fill(Color.white.opacity(0.85 * a))
                .frame(width: size.width * 1.2 * (0.6 + 0.4 * a), height: 1.5)
                .blur(radius: 0.6)
            Circle()
                .fill(Color.white.opacity(0.9 * a))
                .frame(width: 16, height: 16)
                .blur(radius: 6)
                .offset(x: size.width * 0.26, y: -size.width * 0.07)
        }
        .blendMode(.plusLighter)
        .allowsHitTesting(false)
    }

    // MARK: Choreography

    private func run() {
        guard sequence == nil else { return }
        SoundEffects.intro()

        guard !reduceMotion else {
            // The coated word with its drips hanging, in the dark and framed,
            // faded in. No camera and no slow motion.
            markOpacity = 0
            bars = 1
            withAnimation(.easeOut(duration: 0.5)) { backdrop = 1; markOpacity = 1 }
            sequence = Task { @MainActor in
                try await sleep(2.8)
                finish()
            }
            return
        }

        sequence = Task { @MainActor in
            // Cut to black quickly, the way a title sequence opens.
            withAnimation(.easeOut(duration: 0.25)) { backdrop = 1 }
            withAnimation(.timingCurve(0.2, 0, 0, 1, duration: 0.8)) { bars = 1 }
            drift = true
            start = Date()

            // The sheet hits the word: a heavy thud, then a softer one as it
            // settles.
            try await sleep(GoopCamera.contact)
            Haptics.impact(.heavy, intensity: 0.7)
            try await sleep(0.12)
            Haptics.impact(.soft, intensity: 0.5)

            // The audio's peak, as the slow motion ends and the flare crosses.
            try await sleep(GoopCamera.landing - GoopCamera.contact - 0.12)
            Haptics.impact(.rigid, intensity: 0.8)

            try await sleep(2.1)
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
        // The bars open as the scene fades, so the app arrives full frame.
        withAnimation(.easeIn(duration: 0.5)) {
            leaving = true
            bars = 0
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5, execute: onFinish)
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
            .accessibilityLabel("A sheet of liquid falling over the word Glass, clinging to it and dripping off")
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
