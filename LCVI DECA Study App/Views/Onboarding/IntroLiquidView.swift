//
//  IntroLiquidView.swift
//  LCVI DECA Study App
//
//  The Liquid launch reveal. "Glass" rises out of a pool of blue liquid,
//  seen from above at an angle. Sheets of liquid hang off the letters as they
//  lift clear, tear into strings and fall back, and what is left gathers into
//  drips that fall into the pool. Rings spread from where the word broke the
//  surface and from every drip, and the word is reflected in the pool once it
//  is out.
//
//  `PoolView` moves the camera, a setting of this intro rather than an intro
//  of its own. Angled is what is described above. Side is level with the
//  surface: the pool is a body of liquid under a line, rings are waves running
//  along it, and the word is seen through the side of the liquid instead of
//  reflected. Overhead looks straight down: the word comes up toward you,
//  growing with perspective, a film of liquid runs off it, beads slide off its
//  edges and fall back, and its shadow moves away from it as it rises.
//
//  It is the fourth version. The first three are worth knowing so none is
//  rebuilt: drops flying in from every side and pooling into the word read as
//  not liquid at all; streams pouring into each letter like a mould read as
//  scripted; and a sheet of goop falling down the screen over the word was
//  replaced on request by this one.
//
//  Every frame is a pure function of time, so the Shop row can draw any moment
//  exactly:
//
//  - The word rises on a smootherstep with a small sin² bob near the top
//    (§8.58: zero slope at both ends of the bob, so there is no catch where
//    it starts or stops). It starts fully under the surface, seen as a faint
//    shape through the liquid, and ends hovering a little above it.
//  - Each column of ink drags a sheet of liquid up behind it. The sheet thins
//    as it stretches and snaps at a length that varies smoothly along the
//    word, so it tears in patches rather than all at once.
//  - A drip is a viscous thread hanging under its own weight, L(t) =
//    L₀ / (1 − kL₀t): slow at first, then accelerating into a pinch. The drop
//    falls under gravity into the pool, and the stub grows a smaller drip.
//
//  The liquid on the word is drawn as metaballs: every shape goes into one
//  `Canvas` layer that is blurred and `alphaThreshold`ed, so a drip, a sheet
//  and the letter join with necks. `.drawingGroup()` puts it on the GPU.
//

import SwiftUI

// MARK: - Mark

/// "Glass" rising out of a pool, at a given time into the reveal. Shared by
/// the launch intro, the Shop preview and the Shop row.
///
/// Fills whatever it is given and fits the word into a box `widthFraction` of
/// the width, with the word, the gap under it and its reflection centred
/// together. Every distance is a multiple of the word's height, so the same
/// reveal works at 46pt in a Shop row and full screen at launch.
struct PoolMark: View {
    var time: Double
    var widthFraction: CGFloat = 0.74
    var view: PoolView = .angled

    /// Out of the pool, with drips still hanging. The still for the Shop row
    /// and for Reduce Motion.
    static let rest: Double = 1.75
    /// The last ring has settled.
    static let end: Double = 3.1

    static let word = WordGlyphs.glass

    var body: some View {
        GeometryReader { geo in
            let layout = PoolLayout.make(size: geo.size, widthFraction: widthFraction, view: view)
            let liquid = layout.liquid(at: time)

            ZStack {
                Canvas { ctx, size in layout.drawPool(&ctx, size: size, at: time) }

                ZStack {
                    Canvas { ctx, size in
                        ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .color(Palette.accent))
                    }
                    Canvas { ctx, size in drawLight(&ctx, size: size, liquid: liquid, layout: layout, t: time) }
                }
                .opacity(layout.inkOpacity(at: time))
                .mask {
                    Canvas { ctx, size in
                        // Nothing under the surface: what is below it is in
                        // the pool, drawn as the shape seen through it. From
                        // straight above there is no line to clip at; the word
                        // is out once it has come up through the surface.
                        if view != .overhead {
                            ctx.clip(to: Path(CGRect(x: 0, y: 0, width: size.width, height: layout.surface)))
                        }
                        ctx.addFilter(.alphaThreshold(min: 0.5, color: .white))
                        ctx.addFilter(.blur(radius: layout.spacing * 0.45))
                        ctx.drawLayer { layer in
                            layout.fill(&layer, liquid, at: time, with: .white)
                        }
                    }
                }
            }
            .drawingGroup()
        }
        .accessibilityHidden(true)
    }

    /// Light from the top-right, where §5a puts it for every material: a lit
    /// rim on the edges that face it and a darker one on those that face away,
    /// made by subtracting a blurred, shifted copy of the liquid. The letters
    /// come out wet on top.
    private func drawLight(_ ctx: inout GraphicsContext, size: CGSize, liquid: Path, layout: PoolLayout, t: Double) {
        let h = layout.h
        let all = Path(CGRect(origin: .zero, size: size))
        ctx.drawLayer { rim in
            rim.fill(all, with: .color(.white.opacity(0.5)))
            rim.blendMode = .destinationOut
            rim.addFilter(.blur(radius: h * 0.06))
            rim.translateBy(x: -h * 0.045, y: h * 0.06)
            layout.fill(&rim, liquid, at: t, with: .black)
        }
        ctx.drawLayer { shade in
            shade.fill(all, with: .color(.black.opacity(0.22)))
            shade.blendMode = .destinationOut
            shade.addFilter(.blur(radius: h * 0.08))
            shade.translateBy(x: h * 0.05, y: -h * 0.07)
            layout.fill(&shade, liquid, at: t, with: .black)
        }
        let shine = 0.35 * min(1, max(0, (t - PoolMotion.firstBeat(layout.view)) / 0.4))
        guard shine > 0 else { return }
        let rect = layout.placedRect(at: t)
        ctx.clip(to: layout.placedWord(at: t))
        ctx.fill(Path(rect.insetBy(dx: -h, dy: -h * 0.4)),
                 with: .linearGradient(Gradient(colors: [.white.opacity(shine), .white.opacity(0)]),
                                       startPoint: CGPoint(x: rect.midX, y: rect.minY - h * 0.1),
                                       endPoint: CGPoint(x: rect.midX, y: rect.minY + h * 0.45)))
    }
}

// MARK: - Motion

/// How far the word sits below where it ends, in word heights, as a function
/// of time. The same at every size, so the intro's haptics can be timed to it.
enum PoolMotion {
    static let start = 0.3
    static let rise = 1.2
    /// Fully under: the top of the word 0.12 of its height below the surface.
    static let depth = 1.5
    /// How far the word hovers above the surface at the end.
    static let gap = 0.38
    private static let bob = 0.05
    private static let bobFrom = 0.84
    private static let bobLength = 0.8

    static func offset(_ t: Double) -> Double {
        let tau = t - start
        guard tau > 0 else { return depth }
        let u = min(1, tau / rise)
        let s = u * u * u * (u * (u * 6 - 15) + 10)
        let b = min(1, max(0, (tau - bobFrom) / bobLength))
        let bump = pow(sin(.pi * b), 2)
        return depth * (1 - s) - bob * bump
    }

    /// The first time the offset falls to `value`.
    static func time(whenOffset value: Double) -> Double {
        var t = start
        while t < start + rise + bobLength, offset(t) > value { t += 0.001 }
        return t
    }

    /// The tops of the letters break the surface.
    static let breaksSurface = time(whenOffset: depth - 0.12)
    /// The sheets under the word stretch to their middle length and tear.
    static let tears = time(whenOffset: gap - 0.19)

    // MARK: From straight above

    /// How high the camera sits over the pool, in word heights, when it looks
    /// straight down. Close enough that rising reads as the word coming
    /// toward you, far enough that it does not balloon.
    private static let eye = 6.0

    /// From above the word lies flat, so all of it comes through the surface
    /// at once: when its height above the surface reaches zero.
    static let surfaces = time(whenOffset: gap)

    /// How big the word looks from straight above at `t`, as a fraction of
    /// where it ends: farther away is smaller. About 0.79 at the bottom of the
    /// pool and 1 hovering above it.
    static func scale(_ t: Double) -> CGFloat {
        CGFloat((eye - gap) / (eye - (gap - offset(t))))
    }

    /// The same, for something sitting on the surface itself.
    static let surfaceScale = CGFloat((eye - gap) / eye)

    /// The two moments the intro marks with a tap: the word breaking the
    /// surface, then the liquid on it letting go.
    static func firstBeat(_ view: PoolView) -> Double {
        view == .overhead ? surfaces : breaksSurface
    }

    static func secondBeat(_ view: PoolView) -> Double {
        view == .overhead ? surfaces + 0.42 : tears
    }
}

// MARK: - Layout

/// Everything about the reveal that depends only on the size it is drawn at,
/// worked out once and cached, plus the liquid as a function of time.
final class PoolLayout {
    let size: CGSize
    let view: PoolView
    /// The word where it ends, hovering above the surface.
    let wordRect: CGRect
    /// The word's height. Every distance below is a multiple of it.
    let h: CGFloat
    /// Distance between the liquid's columns.
    let spacing: CGFloat
    let word: Path
    /// Where the pool's surface meets the word.
    let surface: CGFloat
    /// The far edge of the pool, where it fades into the backdrop.
    private let horizon: CGFloat
    private let columns: [CGFloat]
    /// The top and bottom of the ink each column crosses, nil between letters.
    private let ink: [(top: CGFloat, bottom: CGFloat)?]
    /// How far each column's sheet stretches before it snaps, and when.
    private let snapLength: [CGFloat]
    private let snapTime: [Double]
    private let drips: [Drip]
    private let dripColumns: Set<Int>
    private let rings: [Ring]
    /// From straight above: beads of liquid that gather on the letters'
    /// edges, slide off and fall back into the pool.
    private let beads: [Bead]

    private struct Bead {
        /// On a letter's edge, in the word's resting frame.
        let origin: CGPoint
        /// -1 off a top edge, 1 off a bottom edge.
        let direction: CGFloat
        let start: Double
        let detach: Double
        let land: Double
        let radius: CGFloat
    }

    private struct Drip {
        let column: Int
        let start: Double
        let pinch: Double
        let land: Double
        let l0: CGFloat
        let lmax: CGFloat
        let generation: Int
    }

    private struct Ring {
        let time: Double
        let x: CGFloat
        /// Half the width of what made it: the word, or zero for a drip.
        let half: CGFloat
        let strength: Double
        /// Only from straight above, where a ring is not on one line: its
        /// centre's height and half the height of what made it.
        var y: CGFloat = 0
        var halfY: CGFloat = 0
    }

    private static var cache: [String: PoolLayout] = [:]

    static func make(size: CGSize, widthFraction: CGFloat, view: PoolView) -> PoolLayout {
        let key = "\(Int(size.width))x\(Int(size.height))x\(Int(widthFraction * 100))x\(view.rawValue)"
        if let hit = cache[key] { return hit }
        let made = PoolLayout(size: size, widthFraction: widthFraction, view: view)
        if cache.count > 8 { cache.removeAll() }
        cache[key] = made
        return made
    }

    /// In word heights per second, squared and plain.
    private static let gravity: CGFloat = 30
    private static let dropSpeed: CGFloat = 1.5

    private init(size: CGSize, widthFraction: CGFloat, view: PoolView) {
        self.size = size
        self.view = view
        let glyphs = PoolMark.word
        let b = glyphs.bounds
        let width = size.width * widthFraction
        let height = b.width > 0 ? width * b.height / b.width : 0
        let h = max(1, height)
        self.h = h
        // The word, the gap under it and what is below the surface (its
        // reflection, or the liquid seen from the side) are centred together.
        // From straight above the word is the whole picture and is centred
        // on its own.
        let block = view == .overhead ? height : height * (1 + CGFloat(PoolMotion.gap) + 0.9)
        let rect = CGRect(x: (size.width - width) / 2, y: (size.height - block) / 2,
                          width: width, height: height)
        wordRect = rect
        spacing = h * 0.09
        let surface = rect.maxY + h * CGFloat(PoolMotion.gap)
        self.surface = surface
        switch view {
        case .angled:   horizon = max(0, rect.minY - h * 2.5)
        case .side:     horizon = surface
        case .overhead: horizon = 0
        }

        let transform = glyphs.transform(into: rect)
        var path = Path()
        var placed: [CGPath] = []
        for glyph in glyphs.glyphs {
            var t = transform
            if let p = glyph.copy(using: &t) { placed.append(p); path.addPath(Path(p)) }
        }
        word = path

        var xs: [CGFloat] = []
        var x = rect.minX
        while x <= rect.maxX { xs.append(x); x += spacing }
        columns = xs

        let step = max(0.5, h / 48)
        let ink: [(top: CGFloat, bottom: CGFloat)?] = xs.map { x in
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
        self.ink = ink

        func bottom(_ i: Int, at t: Double) -> CGFloat {
            (ink[i]?.bottom ?? rect.maxY) + CGFloat(PoolMotion.offset(t)) * h
        }

        // Each sheet snaps at a length that varies smoothly along the word, so
        // it tears in patches.
        let lengths = xs.indices.map { i in
            h * CGFloat(0.08 + 0.22 * (Self.noise(Double(i) * 0.8, 9.4) + 1) / 2)
        }
        snapLength = lengths
        let snaps: [Double] = xs.indices.map { i in
            guard ink[i] != nil else { return 0 }
            var t = PoolMotion.start
            while t < 4, surface - bottom(i, at: t) < lengths[i] { t += 0.002 }
            return t
        }
        snapTime = snaps

        // Drips grow at a few columns, at least seven apart, where a smooth
        // field peaks, so they come in clumps rather than as a comb.
        var made: [Drip] = []
        var last = -99
        for i in 1..<max(1, xs.count - 1) where ink[i] != nil {
            let f = Self.noise(Double(i) * 1.3, 5.1)
            guard f >= Self.noise(Double(i - 1) * 1.3, 5.1), f >= Self.noise(Double(i + 1) * 1.3, 5.1),
                  f > -0.1, i - last >= 7 else { continue }
            last = i
            var t0 = snaps[i]
            var l0 = min(h * 0.12, max(h * 0.05, lengths[i] * 0.45))
            let generations = f > 0.3 ? 3 : 2
            for g in 0..<generations {
                let lmax = min(h * 0.24, h * CGFloat(PoolMotion.gap - 0.06)) * (1 - 0.2 * CGFloat(g))
                let hang = 0.3 * (1 + 0.5 * Double(g)) * (1 + 0.25 * Self.noise(Double(i) * 1.9, 6.6))
                let pinch = t0 + hang
                // The drop lets go at the end of its thread and falls into
                // the pool: solve ½gs² + vs = distance.
                let fall = max(0, surface - (bottom(i, at: pinch) + lmax)) / h
                let a = Self.gravity / 2, v = Self.dropSpeed
                let s = (-v + (v * v + 4 * a * fall).squareRoot()) / (2 * a)
                made.append(Drip(column: i, start: t0, pinch: pinch, land: pinch + Double(s),
                                 l0: l0, lmax: lmax, generation: g))
                t0 = pinch + 0.14 + 0.1 * Double(g)
                l0 *= 0.85
            }
        }
        drips = made
        dripColumns = Set(made.map(\.column))

        let mid = rect.midX, half = rect.width / 2
        let tears = PoolMotion.tears
        var spread: [Ring] = [
            Ring(time: 0.4, x: mid, half: half * 0.8, strength: 0.45),
            Ring(time: PoolMotion.breaksSurface, x: mid, half: half, strength: 1),
            Ring(time: PoolMotion.breaksSurface + 0.3, x: mid, half: half, strength: 0.75),
            Ring(time: tears, x: mid, half: half, strength: 0.9),
            Ring(time: tears + 0.32, x: mid, half: half, strength: 0.55),
        ]
        spread += made.map {
            Ring(time: $0.land, x: xs[$0.column], half: 0, strength: 1 - 0.25 * Double($0.generation))
        }

        // From straight above: beads gather where a smooth field peaks along
        // the word, at least five columns apart, each on the top or the
        // bottom edge of the letter under it, and slide off away from the
        // word. Each lands in the pool with a ring of its own.
        var gathered: [Bead] = []
        if view == .overhead {
            let surfaces = PoolMotion.surfaces
            var previous = -99
            for i in 1..<max(1, xs.count - 1) {
                guard let edge = ink[i] else { continue }
                let f = Self.noise(Double(i) * 1.1, 2.7)
                guard f >= Self.noise(Double(i - 1) * 1.1, 2.7), f >= Self.noise(Double(i + 1) * 1.1, 2.7),
                      f > -0.2, i - previous >= 5 else { continue }
                previous = i
                let below = Self.noise(Double(i) * 2.3, 3.7) > -0.15
                let start = surfaces + 0.04 + 0.22 * (Self.noise(Double(i) * 1.7, 4.2) + 1) / 2
                let detach = start + 0.34 + 0.12 * (f + 1) / 2
                gathered.append(Bead(origin: CGPoint(x: xs[i], y: below ? edge.bottom : edge.top),
                                     direction: below ? 1 : -1,
                                     start: start, detach: detach, land: detach + 0.26,
                                     radius: h * CGFloat(0.045 + 0.03 * (f + 1) / 2)))
            }
            let s0 = PoolMotion.surfaceScale
            let halfX = rect.width / 2 * s0, halfY = rect.height / 2 * s0
            spread = [
                Ring(time: 0.4, x: mid, half: halfX * 0.8, strength: 0.4, y: rect.midY, halfY: halfY * 0.8),
                Ring(time: surfaces - 0.02, x: mid, half: halfX, strength: 1, y: rect.midY, halfY: halfY),
                Ring(time: surfaces + 0.3, x: mid, half: halfX, strength: 0.7, y: rect.midY, halfY: halfY),
            ]
            spread += gathered.map { bead in
                let landed = CGPoint(x: bead.origin.x, y: bead.origin.y + bead.direction * h * 0.16)
                    .applying(Self.overheadTransform(s0, around: rect))
                return Ring(time: bead.land, x: landed.x, half: 0, strength: 0.9, y: landed.y, halfY: 0)
            }
        }
        beads = gathered
        rings = spread
    }

    /// How far the word sits below where it ends, in points.
    func offset(at t: Double) -> CGFloat { CGFloat(PoolMotion.offset(t)) * h }

    /// Scales about the word's centre, which is the middle of the picture:
    /// what is farther from a camera looking straight down looks smaller.
    private static func overheadTransform(_ scale: CGFloat, around rect: CGRect) -> CGAffineTransform {
        CGAffineTransform(translationX: rect.midX, y: rect.midY)
            .scaledBy(x: scale, y: scale)
            .translatedBy(x: -rect.midX, y: -rect.midY)
    }

    /// The word as it is drawn at `t`: lifted in the angled and side views,
    /// scaled toward you from above.
    func placedWord(at t: Double) -> Path {
        view == .overhead
            ? word.applying(Self.overheadTransform(PoolMotion.scale(t), around: wordRect))
            : word.offsetBy(dx: 0, dy: offset(at: t))
    }

    func placedRect(at t: Double) -> CGRect {
        view == .overhead
            ? wordRect.applying(Self.overheadTransform(PoolMotion.scale(t), around: wordRect))
            : wordRect.offsetBy(dx: 0, dy: offset(at: t))
    }

    /// How much of the word itself is drawn. From straight above it is all
    /// under the surface until it comes through, then it clears in a moment
    /// as the liquid over it runs off; from an angle or the side the surface
    /// line does that job.
    func inkOpacity(at t: Double) -> Double {
        guard view == .overhead else { return 1 }
        return min(1, max(0, (t - PoolMotion.surfaces) / 0.12))
    }

    /// A smooth field across the columns: three sines, never `hashValue`, so
    /// the reveal is the same on every launch (§8.35).
    static func noise(_ u: Double, _ seed: Double) -> Double {
        sin(u * 0.29 + seed) * 0.5 + sin(u * 0.71 + seed * 2.1) * 0.3 + sin(u * 1.73 + seed * 3.3) * 0.2
    }

    // MARK: The liquid on the word

    /// The word and every shape of liquid on it at `t`, as one path for the
    /// threshold to melt together. Anything below the surface is clipped off.
    func liquid(at t: Double) -> Path {
        if view == .overhead { return overheadLiquid(at: t) }
        let dy = offset(at: t)
        var path = word.offsetBy(dx: 0, dy: dy)
        let w0 = spacing * 1.8
        let under = surface + h * 0.1

        for (i, x) in columns.enumerated() {
            guard let ink = ink[i] else { continue }
            let top = ink.top + dy, bottom = ink.bottom + dy

            if top < surface, bottom >= surface {
                // Crossing the surface: a wet collar where the letter comes
                // out of it.
                capsule(&path, x: x, from: surface - h * 0.07, to: under, width: w0 * 1.3)
            } else if bottom < surface {
                let length = surface - bottom
                let snap = snapLength[i]
                if length < snap {
                    // A sheet dragged up behind the letter, thinning as it
                    // stretches, with a foot where it meets the pool.
                    let s = length / snap
                    let neck = w0 * 0.7 * pow(1 - s, 0.6)
                    taper(&path, x: x, from: bottom, to: surface - h * 0.04, top: neck, bottom: neck)
                    taper(&path, x: x, from: surface - h * 0.05, to: under, top: neck, bottom: w0 * 1.6)
                } else {
                    let tau = t - snapTime[i]
                    // The stub falls back into the pool.
                    let stub = snap * 0.5 * pow(max(0, 1 - CGFloat(tau) / 0.22), 2)
                    if stub > 0 {
                        taper(&path, x: x, from: surface - stub, to: under, top: w0 * 0.5, bottom: w0 * 1.4)
                    }
                    // The upper part pulls back into the letter, unless this
                    // column grows drips.
                    let hang = snap * 0.45 * CGFloat(exp(-tau * 7))
                    if hang > h * 0.01, !dripColumns.contains(i) {
                        taper(&path, x: x, from: bottom, to: bottom + hang, top: w0 * 0.8, bottom: w0 * 0.6)
                        circle(&path, x: x, y: bottom + hang, r: w0 * 0.4)
                    }
                }
                // A lip of liquid along the underside that drains as the word
                // settles.
                let drain = max(0, 1 - max(0, t - snapTime[i]) / 1.2)
                let lip = h * CGFloat(0.03 + 0.03 * (Self.noise(Double(i) * 2.1, 8.8) + 1) / 2) * CGFloat(drain)
                circle(&path, x: x, y: bottom + lip * 0.2, r: lip)
            }
        }

        for drip in drips { draw(drip, into: &path, at: t, width: w0) }
        return path
    }

    /// From straight above: the word with a film of liquid over it that runs
    /// off its edges, and beads that gather on the edges, slide off and fall
    /// away into the pool. Nothing until the word comes through the surface.
    private func overheadLiquid(at t: Double) -> Path {
        let surfaces = PoolMotion.surfaces
        guard t >= surfaces else { return Path() }
        let scale = PoolMotion.scale(t)
        let toScreen = Self.overheadTransform(scale, around: wordRect)
        let placed = word.applying(toScreen)
        var path = placed

        for bead in beads where t >= bead.start && t < bead.land {
            let grow = min(1, (t - bead.start) / 0.22)
            let g = CGFloat(grow * grow * (3 - 2 * grow))
            var out = h * 0.06 * g
            var r = bead.radius * g
            var at = toScreen
            if t >= bead.detach {
                // Off the edge and falling: it moves on outward a little,
                // shrinks as it drops away from the camera and toward the
                // surface, and is gone as it lands.
                let p = CGFloat((t - bead.detach) / (bead.land - bead.detach))
                out += h * 0.10 * p
                r *= pow(max(0, 1 - p), 0.7)
                let s = PoolMotion.scale(bead.detach)
                at = Self.overheadTransform(s + (PoolMotion.surfaceScale - s) * p, around: wordRect)
            }
            let centre = CGPoint(x: bead.origin.x, y: bead.origin.y + bead.direction * out).applying(at)
            circle(&path, x: centre.x, y: centre.y, r: r * scale)
        }
        return path
    }

    /// From straight above, the film of liquid over the word: thick as it
    /// comes up, draining to nothing. Zero in the other views.
    func film(at t: Double) -> CGFloat {
        guard view == .overhead, t >= PoolMotion.surfaces else { return 0 }
        let width = h * 0.2 * CGFloat(exp(-(t - PoolMotion.surfaces) * 3.0)) * PoolMotion.scale(t)
        return width > h * 0.012 ? width : 0
    }

    /// Draws the liquid, and the film as a stroke round the word. The film is
    /// not added into the liquid path: a stroked outline winds the opposite
    /// way to the glyph inside it, so under the non-zero rule the two cancel
    /// where they overlap and the word comes out full of holes. Drawn
    /// separately, the threshold melts it into the letters.
    func fill(_ ctx: inout GraphicsContext, _ liquid: Path, at t: Double, with colour: Color) {
        ctx.fill(liquid, with: .color(colour))
        let film = film(at: t)
        guard film > 0 else { return }
        ctx.stroke(placedWord(at: t), with: .color(colour),
                   style: StrokeStyle(lineWidth: film, lineCap: .round, lineJoin: .round))
    }

    /// One drip: a thread that lengthens as L₀ / (1 − kL₀t) until it pinches,
    /// then a drop falling into the pool.
    private func draw(_ drip: Drip, into path: inout Path, at t: Double, width w0: CGFloat) {
        guard t >= drip.start, t < drip.land + 0.05, let ink = ink[drip.column] else { return }
        let x = columns[drip.column]
        let g = CGFloat(drip.generation)
        if t < drip.pinch {
            let bottom = ink.bottom + offset(at: t)
            // k is chosen so the thread reaches lmax exactly at the pinch.
            let span = drip.pinch - drip.start
            let l0 = Double(drip.l0)
            let k = (1 - l0 / Double(drip.lmax)) / (l0 * span)
            let length = CGFloat(l0 / (1 - k * l0 * (t - drip.start)))
            let p = CGFloat((t - drip.start) / span)
            let bulb = h * (0.04 + 0.035 * p) * (1 - 0.2 * g)
            let neck = w0 * 0.8 * pow(1 - p, 0.45) * (1 - 0.2 * g)
            taper(&path, x: x, from: bottom, to: bottom + length - bulb * 0.6, top: neck, bottom: bulb * 1.4)
            circle(&path, x: x, y: bottom + length, r: bulb)
            return
        }
        let s = CGFloat(t - drip.pinch)
        let from = ink.bottom + offset(at: drip.pinch) + drip.lmax
        let y = from + h * (Self.dropSpeed * s + 0.5 * Self.gravity * s * s)
        let bulb = h * 0.07 * (1 - 0.2 * g)
        capsule(&path, x: x, from: y - bulb * 1.7, to: y + bulb, width: bulb * 2)
    }

    // MARK: The pool

    /// Everything that is not the word: the pool, seen from wherever `view`
    /// puts the camera.
    func drawPool(_ ctx: inout GraphicsContext, size: CGSize, at t: Double) {
        switch view {
        case .angled:   drawAngledPool(&ctx, size: size, at: t)
        case .side:     drawSidePool(&ctx, size: size, at: t)
        case .overhead: drawOverheadPool(&ctx, size: size, at: t)
        }
    }

    /// Level with the surface, the pool is a body of liquid under a line, and
    /// a ring is a wave running along that line. There is no reflection to
    /// see from here; the word is seen through the side of the liquid while
    /// it is under.
    private func drawSidePool(_ ctx: inout GraphicsContext, size: CGSize, at t: Double) {
        let accent = Palette.accent

        // Each ring is a pair of crests running outward along the surface,
        // with a trough either side so it reads as a wave rather than a bump.
        func lift(_ x: CGFloat) -> CGFloat {
            var y: CGFloat = 0
            for ring in rings {
                let age = t - ring.time
                guard age > 0, age < 2.4 else { continue }
                let wide = ring.half > 0
                let a = ring.strength * exp(-age * 1.4) * min(1, age / 0.08)
                let amp = h * (wide ? 0.045 : 0.03) * CGFloat(a)
                let crest = ring.half + h * (wide ? 1.8 : 0.7) * CGFloat(1 - exp(-age * 1.3)) + h * 0.02
                let d = (abs(x - ring.x) - crest) / (h * (wide ? 0.22 : 0.12))
                y += amp * exp(-d * d) * cos(d * 2.4)
            }
            return y
        }

        let step = max(2, size.width / 140)
        var line = Path()
        var x: CGFloat = 0
        line.move(to: CGPoint(x: 0, y: surface - lift(0)))
        while x < size.width {
            x = min(size.width, x + step)
            line.addLine(to: CGPoint(x: x, y: surface - lift(x)))
        }
        var body = line
        body.addLine(to: CGPoint(x: size.width, y: size.height))
        body.addLine(to: CGPoint(x: 0, y: size.height))
        body.closeSubpath()
        ctx.fill(body, with: .linearGradient(
            Gradient(colors: [accent.opacity(0.26), accent.opacity(0.07)]),
            startPoint: CGPoint(x: 0, y: surface),
            endPoint: CGPoint(x: 0, y: max(surface + 1, size.height))))

        // The part still in the liquid, clearer than from above because it
        // is seen through the side rather than down through the depth.
        let moved = placedWord(at: t)
        if placedRect(at: t).maxY > surface {
            var seen = ctx
            seen.clip(to: body)
            seen.fill(moved, with: .linearGradient(
                Gradient(colors: [accent.opacity(0.5), accent.opacity(0)]),
                startPoint: CGPoint(x: 0, y: surface),
                endPoint: CGPoint(x: 0, y: surface + h * 1.8)))
        }

        let width = h * 0.024
        ctx.stroke(line.offsetBy(dx: 0, dy: width * 0.8), with: .color(accent.opacity(0.45)), lineWidth: width)
        ctx.stroke(line, with: .color(.white.opacity(0.65)), lineWidth: width * 0.7)
    }

    /// From straight above, the pool fills the picture and a ring is a real
    /// ring. The word is seen down through the liquid, small and soft with
    /// depth, until it comes through; once it is out it casts a shadow on
    /// the surface, down and to the left of the light, that moves away from
    /// it as it rises.
    private func drawOverheadPool(_ ctx: inout GraphicsContext, size: CGSize, at t: Double) {
        let accent = Palette.accent
        let centre = CGPoint(x: wordRect.midX, y: wordRect.midY)
        ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .radialGradient(
            Gradient(stops: [
                .init(color: accent.opacity(0.2), location: 0),
                .init(color: accent.opacity(0.12), location: 0.55),
                .init(color: accent.opacity(0), location: 1),
            ]),
            center: centre, startRadius: 0, endRadius: max(size.width, size.height) * 0.75))

        let surfaces = PoolMotion.surfaces
        let height = PoolMotion.gap - PoolMotion.offset(t)
        let moved = placedWord(at: t)

        if height > 0 {
            let seen = min(1, (t - surfaces) / 0.2)
            let s0 = PoolMotion.surfaceScale
            let shadow = word
                .applying(Self.overheadTransform(s0, around: wordRect))
                .offsetBy(dx: -h * 0.25 * CGFloat(height), dy: h * 0.3 * CGFloat(height))
            ctx.drawLayer { layer in
                layer.addFilter(.blur(radius: h * (0.04 + 0.12 * CGFloat(height))))
                layer.fill(shadow, with: .color(.black.opacity(0.16 * seen)))
            }
        }

        for ring in rings {
            let age = t - ring.time
            guard age > 0, age < 2.4 else { continue }
            let wide = ring.half > 0
            let a = ring.strength * exp(-age * (wide ? 1.5 : 2.2)) * min(1, age / 0.08)
            let reach = h * (wide ? 1.6 : 0.6) * CGFloat(1 - exp(-age * (wide ? 1.5 : 2.6))) + h * 0.03
            let rect = CGRect(x: ring.x - ring.half - reach, y: ring.y - ring.halfY - reach,
                              width: (ring.half + reach) * 2, height: (ring.halfY + reach) * 2)
            let corner = min(rect.width, rect.height) / 2
            let shape = Path(roundedRect: rect, cornerSize: CGSize(width: corner, height: corner))
            let line = h * (wide ? 0.028 : 0.018)
            ctx.stroke(shape.offsetBy(dx: -line * 0.4, dy: line * 0.6),
                       with: .color(accent.opacity(0.25 * a)), lineWidth: line)
            ctx.stroke(shape, with: .color(.white.opacity(0.6 * a)), lineWidth: line)
        }

        // Down through the liquid: dimmer and softer the deeper it is, and
        // gone once the word itself is drawn.
        let left = 1 - inkOpacity(at: t)
        if height < 0.1, left > 0 {
            let depth = CGFloat(max(0, -height))
            ctx.drawLayer { layer in
                layer.addFilter(.blur(radius: h * (0.01 + 0.07 * depth)))
                layer.fill(moved, with: .color(accent.opacity(0.42 * Double(1 - min(0.8, depth / 1.4)) * left)))
            }
        }
    }

    /// From above at an angle: the pool's surface, the rings on it, the word
    /// seen through it while it is under, and its reflection once it is out.
    private func drawAngledPool(_ ctx: inout GraphicsContext, size: CGSize, at t: Double) {
        let accent = Palette.accent
        let pool = CGRect(x: 0, y: horizon, width: size.width, height: size.height - horizon)
        let depth = max(1, size.height - horizon)
        let fade = min(0.9, h * 2 / depth)
        ctx.fill(Path(pool), with: .linearGradient(
            Gradient(stops: [
                .init(color: accent.opacity(0), location: 0),
                .init(color: accent.opacity(0.1), location: fade),
                .init(color: accent.opacity(0.24), location: 1),
            ]),
            startPoint: CGPoint(x: pool.midX, y: pool.minY),
            endPoint: CGPoint(x: pool.midX, y: pool.maxY)))

        var energy = 0.0
        for ring in rings {
            let age = t - ring.time
            guard age > 0, age < 2.4 else { continue }
            let wide = ring.half > 0
            let a = ring.strength * exp(-age * (wide ? 1.5 : 2.2)) * min(1, age / 0.08)
            energy += wide ? a : a * 0.3
            let reach = h * (wide ? 1.5 : 0.45) * CGFloat(1 - exp(-age * (wide ? 1.5 : 2.6))) + h * 0.03
            let halfWidth = ring.half + reach
            // Seen from above at an angle, a ring is squashed to a third.
            let halfHeight = reach * 0.3 + (wide ? h * 0.05 : 0)
            let rect = CGRect(x: ring.x - halfWidth, y: surface - halfHeight,
                              width: halfWidth * 2, height: halfHeight * 2)
            let shape = Path(roundedRect: rect,
                             cornerSize: CGSize(width: min(halfWidth, halfHeight * 2.2), height: halfHeight))
            let line = h * (wide ? 0.028 : 0.018)
            ctx.stroke(shape.offsetBy(dx: 0, dy: line * 0.6),
                       with: .color(accent.opacity(0.25 * a)), lineWidth: line)
            ctx.stroke(shape, with: .color(.white.opacity(0.6 * a)), lineWidth: line)
        }

        let dy = offset(at: t)
        let moved = word.offsetBy(dx: 0, dy: dy)

        // The part still under the surface, dimmed by the depth of liquid
        // over it.
        if wordRect.maxY + dy > surface {
            var seen = ctx
            seen.clip(to: Path(CGRect(x: 0, y: surface, width: size.width, height: size.height - surface)))
            seen.fill(moved, with: .linearGradient(
                Gradient(colors: [accent.opacity(0.32), accent.opacity(0)]),
                startPoint: CGPoint(x: 0, y: surface),
                endPoint: CGPoint(x: 0, y: surface + h * 1.2)))
        }

        // The reflection: the word mirrored in the surface, a little
        // shortened by the angle, broken into strips that ripple sideways
        // while there are rings on the water.
        guard wordRect.minY + dy < surface else { return }
        let wobble = h * CGFloat(0.006 + 0.05 * min(1.6, energy))
        // Thin enough, and the wave long enough against them, that
        // neighbouring strips move together and the edges read as a ripple
        // rather than as scan lines.
        let strips = 44
        let stripHeight = h * 1.15 / CGFloat(strips)
        for j in 0..<strips {
            let f = Double(j) / Double(strips)
            let y0 = surface + CGFloat(j) * stripHeight
            var strip = ctx
            strip.clip(to: Path(CGRect(x: 0, y: y0, width: size.width, height: stripHeight + 0.5)))
            let dx = wobble * CGFloat(sin(f * 16 - t * 7) * (0.4 + 0.6 * f))
            strip.translateBy(x: dx, y: surface)
            strip.scaleBy(x: 1, y: -0.9)
            strip.translateBy(x: 0, y: -surface)
            strip.fill(moved, with: .color(accent.opacity(0.3 * pow(1 - f, 1.4))))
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

/// Runs a `PoolMark` from `start`. With no start it draws `still`.
struct PoolClock: View {
    var start: Date?
    var still: Double = PoolMark.rest
    var widthFraction: CGFloat = 0.74
    var view: PoolView = .angled

    var body: some View {
        TimelineView(.animation(minimumInterval: nil, paused: start == nil)) { timeline in
            let t = start.map { timeline.date.timeIntervalSince($0) } ?? still
            PoolMark(time: min(t, PoolMark.end), widthFraction: widthFraction, view: view)
        }
    }
}

// MARK: - Intro

struct IntroLiquidView: View {
    var view: PoolView = .angled
    var onFinish: () -> Void

    @Environment(\.glassReduceMotion) private var reduceMotion

    @State private var backdrop: Double = 0
    @State private var drift = false
    @State private var start: Date?
    @State private var markOpacity: Double = 1
    @State private var leaving = false
    @State private var finished = false
    @State private var sequence: Task<Void, Error>?

    var body: some View {
        ZStack {
            IntroBackdrop(opacity: backdrop, drift: drift)
            // Before the clock starts, the word is still under the surface.
            PoolClock(start: start, still: reduceMotion ? PoolMark.rest : 0, view: view)
                .opacity(markOpacity)
        }
        .ignoresSafeArea()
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
            // The word out of the pool with its drips hanging, faded in.
            markOpacity = 0
            withAnimation(.easeOut(duration: 0.5)) { backdrop = 1; markOpacity = 1 }
            sequence = Task { @MainActor in
                try await sleep(2.6)
                finish()
            }
            return
        }

        sequence = Task { @MainActor in
            withAnimation(.easeOut(duration: 0.4)) { backdrop = 1 }
            drift = true
            start = Date()

            // The letters break the surface.
            try await sleep(PoolMotion.firstBeat(view))
            Haptics.impact(.soft, intensity: 0.6)

            // The sheets under the word tear, or from above, the beads let go.
            try await sleep(PoolMotion.secondBeat(view) - PoolMotion.firstBeat(view))
            Haptics.impact(.medium, intensity: 0.6)

            // The audio's peak, as the drips fall.
            try await sleep(2.4 - PoolMotion.secondBeat(view))
            Haptics.impact(.rigid, intensity: 0.5)

            try await sleep(0.4)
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
        withAnimation(.easeIn(duration: 0.5)) { leaving = true }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5, execute: onFinish)
    }
}

// MARK: - Shop preview

/// The Liquid intro at card size, on the same clock as the launch screen.
/// Runs on appear and again whenever `playToken` changes, then holds the
/// finished word.
struct PoolReveal: View {
    let playToken: Int
    var view: PoolView = .angled

    @Environment(\.glassReduceMotion) private var reduceMotion
    @State private var start: Date?
    @State private var still = PoolMark.rest
    @State private var run: Task<Void, Never>?

    var body: some View {
        PoolClock(start: start, still: still, widthFraction: 0.7, view: view)
            .frame(height: 170)
            .onAppear { play() }
            .onChange(of: playToken) { _ in play() }
            .onChange(of: view) { _ in play() }
            .onDisappear { run?.cancel(); run = nil; start = nil }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("The word Glass rising out of a pool of liquid and dripping back into it")
    }

    private func play() {
        run?.cancel()
        guard !reduceMotion else { start = nil; still = PoolMark.rest; return }
        start = Date()
        // Stop redrawing once the last ring has settled.
        run = Task { @MainActor in
            try? await Task.sleep(nanoseconds: UInt64(PoolMark.end * 1_000_000_000))
            guard !Task.isCancelled else { return }
            still = PoolMark.end
            start = nil
        }
    }
}
