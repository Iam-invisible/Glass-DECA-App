//
//  LiquidReveal.swift
//  LCVI DECA Study App
//
//  Holds a finished AI answer until the thinking matrix's wave is reborn at the
//  centre, then gathers the dots into a glass drop — iOS 27's Siri orb, dark in
//  dark mode and frosted in light —
//  which pulses once and spreads like liquid into the shape of the answer, and
//  clears.
//

import SwiftUI

// MARK: - Timing

/// Where the drop comes from, and the beats it runs to.
enum LiquidBurst {
    /// The dots gather into the drop over this. Longer than the matrix's own
    /// `coreRise`, which the metaball burst used to take, because the reveal
    /// was asked to be slower and this is the first beat of it.
    static let gather: Double = 0.36
    /// The drop swells once and settles, which is iOS 27's listening pulse.
    static let pulseEnd: Double = 0.74
    /// The drop starts to spread before the pulse has quite finished, so the
    /// two read as one movement rather than a pause and a second action.
    static let spreadStart: Double = 0.58
    /// The far side of the answer starts moving this much later than the near
    /// side, which is what makes it flow out rather than scale up.
    static let stagger: Double = 0.34
    /// The glass clears between these, and the answer is left as the app draws it.
    static let clearStart: Double = 1.55
    static let total: Double = 2.2

    /// Centre of a default `ThinkingMatrix` at the leading edge of an
    /// `AIThinkingRow`, in the coordinate space of whatever replaces it.
    static let inRow = BurstOrigin.point(CGPoint(x: 10, y: 10))

    /// The same, for the sites where the waiting row sat inside a card and the
    /// answer that replaces it does not, so the field was a card's padding
    /// further in than the answer's own top-leading corner.
    static func inCard(padding: CGFloat = 16) -> BurstOrigin {
        .point(CGPoint(x: padding + 10, y: padding + 10))
    }

    /// For the two waits whose matrix lives **inside a busy `PrimaryButton`**
    /// and whose answer appears in a block below it. The drop forms on the
    /// block's own top edge, roughly under the button's dot field, which is
    /// iOS 27's drop falling out of the Dynamic Island in miniature.
    ///
    /// Approximate on purpose, and it cannot be otherwise: `PrimaryButton`
    /// centres its contents, so the title's length moves the field. 0.35 is
    /// where it lands for the titles these two actually use.
    static let underButton = BurstOrigin.unit(UnitPoint(x: 0.35, y: 0))
}

/// Where the dot field was, in the answer's own coordinate space.
enum BurstOrigin {
    /// A fixed point down and in from the answer's top-leading corner.
    case point(CGPoint)
    /// A fraction of the answer's own box, for an answer whose width is not
    /// known until it has been laid out.
    case unit(UnitPoint)

    func resolved(in size: CGSize) -> CGPoint {
        switch self {
        case .point(let p): return p
        case .unit(let u):  return CGPoint(x: size.width * u.x, y: size.height * u.y)
        }
    }
}

/// The shape the drop spreads into, relative to the answer's own frame.
///
/// iOS 27's Siri spreads into a panel of its own. Here the thing the model made
/// is the answer, so the drop spreads into the answer's outline — which is also
/// the only outline this view can draw on: an overlay inside a scroll view
/// cannot reach the screen, and would sit under every bar if it did.
struct LightEdge {
    /// How far outside the answer the outline runs.
    var outset: CGFloat
    var radius: CGFloat

    /// The answer is one card, so the drop fills the card exactly.
    static let card = LightEdge(outset: 0, radius: Metrics.cardRadius)
    /// The answer is a stack of cards, or a label over them. The drop fills just
    /// past them, at a radius concentric with their corners.
    static let cards = LightEdge(outset: 8, radius: Metrics.cardRadius + 8)
    /// The answer is text inside a card. The drop fills the text's area, inside
    /// the card's own padding.
    static let text = LightEdge(outset: 8, radius: Metrics.controlRadius)
}

// MARK: - The reveal

/// Wraps an AI wait and the answer that replaces it.
///
/// Five beats, after iOS 27's Siri — which dropped the rainbow round the
/// screen's edge for a floating orb of dark Liquid Glass that falls out of the
/// Dynamic Island, keeps Siri's colours only inside itself, pulses while it
/// listens, and opens into a dark translucent panel holding the answer:
///
/// 1. **Hold.** The answer waits for `ThinkingMatrix.nextCore(after:)` — the
///    frame the ripple is reborn at the centre — so the dots are gathering from
///    a known shape. Computed, not guessed: the matrix is a pure function of the
///    clock.
/// 2. **Gather.** The 21 dots fall into the core and become a drop of dark
///    glass, with the colours moving inside it and a thin coloured rim.
/// 3. **Pulse.** It swells once and settles.
/// 4. **Spread.** It flows out into the answer's outline. Every point of its
///    edge runs on its own spring, starting later the further it has to go, so
///    the near side arrives first and the far side catches up; the edge
///    overshoots and settles back, and a ripple runs round it while it moves.
///    The answer is revealed inside it, under the glass.
/// 5. **Clear.** The glass thins away and leaves the answer as the app draws it.
///
/// **No shader in any of it.** The shape is a `Path` rebuilt each frame and
/// both layers are `Canvas`, which is iOS 15. §5's rule stands: a `.metal` file
/// is a build failure on this install, and `colorEffect` is iOS 17 — which is
/// also why the glass does not refract what is behind it the way Apple's does.
/// It is lit at the rim and on the top-right edge, and that is as far as glass
/// goes without a shader. Dark mode is iOS 27's dark glass; light mode, which
/// iOS 27's Siri does not have, was asked for, and is frosted light glass
/// casting a soft shadow.
///
/// Affordable because it is **transient**: 2.2s once per answer. The answer
/// itself renders **once**; only the mask and the glass redraw per frame, which
/// is why their `TimelineView`s are inside them and not around the body.
///
/// **Slower than it was, on request, and the cost is stated**: the answer is
/// readable through thinning glass from about 1.6s after the hold and clear at
/// 2.2s, where the metaball burst had it clear at 0.7s. On top of that is the
/// hold, which is up to 0.82s and 0.41s on average.
struct AIAnswerReveal<Answer: View, Waiting: View>: View {
    /// True once the answer is ready to show. Flipping it starts the hold.
    let isReady: Bool
    /// Centre of the dot field in the answer's own coordinate space. The default
    /// is the matrix at the leading edge of an `AIThinkingRow`: a 20pt field, so
    /// its middle sits 10 in from the top-leading corner.
    var origin: BurstOrigin = LiquidBurst.inRow
    /// The outline the drop spreads into. See `LightEdge`.
    var edge: LightEdge = .text
    /// Called `true` when the answer lands and `false` when the drop begins.
    ///
    /// The two button-driven waits show their matrix **inside** a busy
    /// `PrimaryButton`, which this view does not own. They OR this into
    /// `isBusy`, so the dots are still rippling at the instant the drop forms
    /// out of them — without it the button returns to rest the moment the model
    /// finishes and the drop arrives out of nothing.
    var onHold: (Bool) -> Void = { _ in }

    @ViewBuilder var answer: () -> Answer
    @ViewBuilder var waiting: () -> Waiting

    @Environment(\.glassReduceMotion) private var reduceMotion
    /// A screen reader gains nothing from a visual reveal and should not be held
    /// behind one. Read separately from Reduce Motion because the two are
    /// different people: VoiceOver runs without it often enough to matter.
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver

    private enum Phase: Equatable {
        case waiting
        /// Absolute time the drop began.
        case revealing(start: Double)
        case shown
    }

    @State private var phase: Phase = .waiting
    @State private var waitingShown = true
    /// Guards the timers against a second answer arriving mid-reveal. Same
    /// family as §8.3 — a view outliving the event that configured it.
    @State private var run = 0

    var body: some View {
        ZStack(alignment: .topLeading) {
            // Kept mounted through the reveal rather than removed at the start
            // of it: the label fades while the dots gather, so the row does not
            // pop out from under its own animation.
            if phase != .shown {
                waiting()
                    .opacity(waitingShown ? 1 : 0)
                    .accessibilityHidden(!waitingShown)
            }

            if phase != .waiting {
                // The conditionals are *inside* the mask and the overlay on
                // purpose. Applying and removing a modifier above the content is
                // §8.66's trap, and it would re-identify the whole answer and
                // re-lay out the prose at the exact moment the reveal finishes.
                answer()
                    .mask {
                        if case .revealing(let start) = phase {
                            DropMask(start: start, origin: origin, edge: edge)
                        } else {
                            Color.white
                        }
                    }
                    .overlay {
                        if case .revealing(let start) = phase {
                            DropGlass(start: start, origin: origin, edge: edge)
                        }
                    }
            }
        }
        .onAppear {
            // An answer already in hand on mount — coming back to a screen that
            // cached one — was never waited for, so it does not get a reveal.
            if isReady {
                phase = .shown
                waitingShown = false
            }
        }
        .onChange(of: isReady) { ready in
            if ready { begin() } else { reset() }
        }
    }

    private func begin() {
        guard phase == .waiting else { return }
        guard !reduceMotion, !voiceOver else {
            phase = .shown
            waitingShown = false
            onHold(false)
            return
        }

        run &+= 1
        let token = run
        let now = Date().timeIntervalSinceReferenceDate
        let start = ThinkingMatrix.nextCore(after: now)
        onHold(true)

        after(start - now) {
            guard token == run else { return }
            onHold(false)
            // The container springs to the answer's height while the drop is
            // still forming, which is the order the effect wants: the space
            // opens, and then the drop flows into it.
            withAnimation(Motion.reveal) { phase = .revealing(start: start) }
            withAnimation(.easeOut(duration: LiquidBurst.gather)) { waitingShown = false }

            after(LiquidBurst.total) {
                guard token == run else { return }
                // Drops both `TimelineView`s, so nothing redraws once there is
                // nothing left to draw.
                phase = .shown
            }
        }
    }

    private func reset() {
        run &+= 1
        phase = .waiting
        waitingShown = true
        onHold(false)
    }

    /// `keyframeAnimator` and `PhaseAnimator` are both iOS 17 against a 16.4
    /// floor, so beats are timed the way §6 already times the day arc's.
    private func after(_ delay: Double, _ work: @escaping () -> Void) {
        guard delay > 0 else { return work() }
        DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: work)
    }
}

extension AIAnswerReveal where Waiting == AIThinkingRow {
    /// The common case: an `AIThinkingRow` waiting on one answer.
    init(isReady: Bool,
         label: String,
         detail: String? = nil,
         tint: Color = Palette.textSecondary,
         origin: BurstOrigin = LiquidBurst.inRow,
         edge: LightEdge = .text,
         @ViewBuilder answer: @escaping () -> Answer) {
        self.init(isReady: isReady,
                  origin: origin,
                  edge: edge,
                  onHold: { _ in },
                  answer: answer,
                  waiting: { AIThinkingRow(label: label, detail: detail, tint: tint) })
    }
}

// MARK: - The drop

/// The drop's outline on one frame, shared by the mask and the glass so the two
/// cannot disagree about where it is.
private struct DropShape {
    let path: Path
    /// The exact outline the drop is spreading into.
    let outline: Path
    /// Radius of the drop while it is still a drop.
    let orb: CGFloat
    /// How far the spread has got, 0 to 1, on the undelayed spring.
    let spread: Double
    /// 0 until the glass starts to clear, 1 once it has.
    let clear: Double

    /// Resting radius of the drop. Fills the 20pt dot field it forms from with
    /// a little to spare, so it reads as the dots having merged rather than as
    /// something replacing them.
    static let orbRadius: CGFloat = 15

    /// Points round the edge. Enough that a corner 500pt from the drop still
    /// gets several, since they are spaced by angle from the drop, not by
    /// distance along the outline.
    private static let rays = 144

    /// The spring every point of the edge runs on. 0.62 damping is above §5's
    /// 0.5 floor and overshoots about 8%, which is the difference between a
    /// liquid settling and a shape scaling; the overshoot is capped in points
    /// below so a tall answer does not bulge 30pt over its neighbours.
    private static let response: Double = 0.78
    private static let damping: Double = 0.62
    private static let maxBulge: CGFloat = 9

    init(elapsed t: Double, origin: CGPoint, answer: CGRect, edge: LightEdge) {
        let bounds = answer.insetBy(dx: -edge.outset, dy: -edge.outset)
        let radius = min(edge.radius, bounds.width / 2, bounds.height / 2)
        outline = Path(roundedRect: bounds, cornerRadius: radius, style: .continuous)

        // The drop forms, swells once, and settles.
        let grow = Self.ease(Self.unit(t, 0, LiquidBurst.gather))
        let swell = sin(.pi * Self.ease(Self.unit(t, LiquidBurst.gather - 0.06, LiquidBurst.pulseEnd)))
        orb = Self.orbRadius * CGFloat(grow * (1 + 0.16 * swell))

        spread = min(1, Self.spring(t - LiquidBurst.spreadStart))
        clear = Self.ease(Self.unit(t, LiquidBurst.clearStart, LiquidBurst.total))

        // Rays leave from the drop, pulled inside the outline, because the drop
        // can sit *on* it — under a button it forms on the answer's top edge,
        // and a ray from a point on the outline has nowhere to go.
        let inset = min(12, bounds.width / 2 - 1, bounds.height / 2 - 1)
        let safe = bounds.insetBy(dx: max(0, inset), dy: max(0, inset))
        let from = CGPoint(x: min(max(origin.x, safe.minX), safe.maxX),
                           y: min(max(origin.y, safe.minY), safe.maxY))
        let core = bounds.insetBy(dx: radius, dy: radius)

        var reach = [CGFloat](repeating: 0, count: Self.rays)
        for i in 0..<Self.rays {
            let a = 2 * Double.pi * Double(i) / Double(Self.rays)
            reach[i] = Self.hit(from: from, dx: CGFloat(cos(a)), dy: CGFloat(sin(a)),
                                core: core, radius: radius,
                                limit: hypot(bounds.width, bounds.height) + 2)
        }
        let farthest = max(1, reach.max() ?? 1)

        // A ripple runs round the edge while it moves: two waves at different
        // counts and speeds, so it never repeats as one shape. It rises and
        // dies with the spread, and is nothing at rest.
        let travel = Self.unit(t, LiquidBurst.spreadStart, LiquidBurst.clearStart)
        let ripple = CGFloat(6 * sin(.pi * travel) * (1 - travel))
        let orbWobble = CGFloat(0.9 * swell)

        var points: [CGPoint] = []
        points.reserveCapacity(Self.rays)
        for i in 0..<Self.rays {
            let a = 2 * Double.pi * Double(i) / Double(Self.rays)
            let dx = CGFloat(cos(a)), dy = CGFloat(sin(a))
            let target = CGPoint(x: from.x + dx * reach[i], y: from.y + dy * reach[i])

            let wave = CGFloat(sin(4 * a + 7 * t) + 0.6 * sin(7 * a - 5 * t))
            let lip = orb + orbWobble * wave
            let start = CGPoint(x: origin.x + dx * lip, y: origin.y + dy * lip)

            let delay = LiquidBurst.stagger * Double(reach[i] / farthest)
            let p = Self.spring(t - LiquidBurst.spreadStart - delay)
            let reached = CGFloat(min(p, 1))
            let bulge = CGFloat(max(0, p - 1)) * min(Self.maxBulge / 0.08, reach[i])

            let push = bulge + ripple * wave * CGFloat(min(p, 1)) * CGFloat(1 - clear)
            points.append(CGPoint(x: start.x + (target.x - start.x) * reached + dx * push,
                                  y: start.y + (target.y - start.y) * reached + dy * push))
        }
        path = Self.smooth(points)
    }

    // MARK: Arithmetic

    /// Step response of a damped spring, 0 before it starts.
    private static func spring(_ t: Double) -> Double {
        guard t > 0 else { return 0 }
        let w = 2 * Double.pi / response
        let z = damping
        let root = (1 - z * z).squareRoot()
        let wd = w * root
        return 1 - exp(-z * w * t) * (cos(wd * t) + z / root * sin(wd * t))
    }

    /// Distance along a ray to a rounded rectangle's edge, which is where the
    /// distance to its inner core rectangle equals the corner radius. The shape
    /// is convex and the ray starts inside it, so that crossing is unique and
    /// bisection finds it.
    private static func hit(from p: CGPoint, dx: CGFloat, dy: CGFloat,
                            core: CGRect, radius: CGFloat, limit: CGFloat) -> CGFloat {
        func outside(_ d: CGFloat) -> Bool {
            let x = p.x + dx * d, y = p.y + dy * d
            let ox = max(core.minX - x, 0, x - core.maxX)
            let oy = max(core.minY - y, 0, y - core.maxY)
            return ox * ox + oy * oy > radius * radius
        }
        var lo: CGFloat = 0, hi = limit
        for _ in 0..<18 {
            let mid = (lo + hi) / 2
            if outside(mid) { hi = mid } else { lo = mid }
        }
        return lo
    }

    /// A closed Catmull-Rom curve through the points, so the edge is liquid
    /// rather than a polygon.
    private static func smooth(_ pts: [CGPoint]) -> Path {
        var path = Path()
        let n = pts.count
        guard n > 2 else { return path }
        path.move(to: pts[0])
        for i in 0..<n {
            let p0 = pts[(i - 1 + n) % n], p1 = pts[i]
            let p2 = pts[(i + 1) % n], p3 = pts[(i + 2) % n]
            path.addCurve(to: p2,
                          control1: CGPoint(x: p1.x + (p2.x - p0.x) / 6, y: p1.y + (p2.y - p0.y) / 6),
                          control2: CGPoint(x: p2.x - (p3.x - p1.x) / 6, y: p2.y - (p3.y - p1.y) / 6))
        }
        path.closeSubpath()
        return path
    }

    static func unit(_ t: Double, _ a: Double, _ b: Double) -> Double {
        min(1, max(0, (t - a) / (b - a)))
    }

    static func ease(_ u: Double) -> Double { u * u * (3 - 2 * u) }
}

/// The drop as a mask over the answer.
///
/// While the glass clears, the exact outline and then the whole frame fade in
/// underneath it. The spline is a close fit to the rounded rectangle, not an
/// exact one, and a card's shadow reaches outside it — handing over in one
/// frame would pop both.
private struct DropMask: View {
    let start: Double
    let origin: BurstOrigin
    let edge: LightEdge

    var body: some View {
        TimelineView(.animation) { context in
            Canvas { graphics, size in
                let answer = CGRect(origin: .zero, size: size)
                let drop = DropShape(elapsed: context.date.timeIntervalSinceReferenceDate - start,
                                     origin: origin.resolved(in: size),
                                     answer: answer,
                                     edge: edge)
                graphics.fill(drop.path, with: .color(.white))
                if drop.clear > 0 {
                    var exact = graphics
                    exact.opacity = drop.clear
                    exact.fill(drop.outline, with: .color(.white))
                    exact.opacity = drop.clear * drop.clear
                    exact.fill(Path(answer), with: .color(.white))
                }
            }
        }
    }
}

// MARK: - The glass

/// Siri's colours as iOS 27 uses them — only inside the drop — and the glass
/// they sit in.
///
/// **This is §5a's fifth carve-out.** Pink, purple, blue and gold, from the
/// WWDC26 art the new Siri was built to match. It stays a carve-out rather than
/// a leak because it is on screen for about two seconds per answer, never at
/// rest, and never marks anything.
///
/// **Two sets, because the glass is two materials.** iOS 27's Siri is dark only;
/// a light version was asked for, so in light mode the drop is frosted light
/// glass instead. Pale colours glow on dark glass and vanish on light glass, so
/// the light set is the same four hues taken down to where they read on white.
///
/// Measured against the three state colours in the matching scheme, every stop
/// is at least ΔE2000 **16.0** away in dark (gold to the flame) and **22.7** in
/// light (gold to the flame again). Under colour-blind simulation the nearest
/// pairs are **5.9** in dark (pink to wrong-answer red) and **6.3** in light
/// (pink to the flame). Neither sits beside a mark: the colours are inside a
/// moving drop.
enum AILight {
    private static let darkColors = palette([0xFF6FAE, 0xA57BFF, 0x5B86FF, 0xFFC766])
    private static let lightColors = palette([0xE8468F, 0x8456EE, 0x3A6BEE, 0xD9961C])

    static func colors(_ scheme: ColorScheme) -> [Color] {
        scheme == .dark ? darkColors : lightColors
    }

    /// The rim, a ring of all four, back to the first.
    static func rim(_ scheme: ColorScheme) -> Gradient {
        let c = colors(scheme)
        return Gradient(colors: c + [c[0]])
    }

    /// Dark: `deep` taken almost to black, so it is dark glass rather than a
    /// black hole. Light: a cool white just above the card (`#ECF4FA`), so the
    /// drop is a lighter layer lying on the card — frosted glass reads as
    /// raised, not as a hole cut in it.
    static func glass(_ scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color(red: 0.02, green: 0.045, blue: 0.09)
            : Color(red: 0.975, green: 0.985, blue: 1.0)
    }

    private static func palette(_ hexes: [UInt32]) -> [Color] {
        hexes.map { hex in
            Color(red: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255)
        }
    }
}

/// The glass drawn over the answer: the dots falling in, the dark drop with its
/// colours, the thin lit rim, and the highlight on its top-right edge.
private struct DropGlass: View {
    let start: Double
    let origin: BurstOrigin
    let edge: LightEdge

    @Environment(\.colorScheme) private var scheme

    /// Room outside the outline for the rim's glow and, in light mode, the
    /// shadow the glass casts.
    private static let bleed: CGFloat = 16

    var body: some View {
        let margin = edge.outset + Self.bleed
        TimelineView(.animation) { context in
            Canvas { graphics, size in
                let answer = CGRect(x: margin, y: margin,
                                    width: max(0, size.width - margin * 2),
                                    height: max(0, size.height - margin * 2))
                draw(&graphics, answer: answer,
                     elapsed: context.date.timeIntervalSinceReferenceDate - start)
            }
        }
        .padding(-margin)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func draw(_ graphics: inout GraphicsContext, answer: CGRect, elapsed t: Double) {
        guard answer.width > 1, answer.height > 1, t >= 0 else { return }
        let local = origin.resolved(in: answer.size)
        let core = CGPoint(x: answer.minX + local.x, y: answer.minY + local.y)
        let drop = DropShape(elapsed: t, origin: core, answer: answer, edge: edge)
        let fade = 1 - drop.clear

        let dark = scheme == .dark
        let colors = AILight.colors(scheme)

        drawDots(&graphics, core: core, elapsed: t, colors: colors)
        guard fade > 0.005, drop.orb > 0.5 else { return }

        // Light glass on a light card has almost no step to show its edge, so
        // it casts a soft shadow, which is how a light surface says it is
        // raised (§5's elevation rule). Offset down, because the light is above
        // and to the right. Dark glass does not: a shadow does nothing on black.
        if !dark {
            var shadow = graphics
            shadow.opacity = fade * 0.14
            shadow.addFilter(.blur(radius: 6))
            shadow.translateBy(x: -1, y: 3)
            shadow.fill(drop.path, with: .color(Color(red: 0.06, green: 0.28, blue: 0.49)))
        }

        // The glass. Thinner once it has spread, so the answer starts showing
        // through before it clears, which is what a translucent panel does.
        // Light glass is thinner from the start: frosted over dark text, the
        // words show through as shapes, which is what frosted glass is.
        var body = graphics
        body.opacity = fade * (dark ? 0.94 - 0.16 * drop.spread : 0.9 - 0.2 * drop.spread)
        body.fill(drop.path, with: .color(AILight.glass(scheme)))

        // The colours, inside the drop only. They circle the core while it is
        // a drop and stretch and thin out as it spreads, so by the time the
        // answer is readable they are gone — iOS 27 keeps them to the orb.
        let inside = pow(1 - drop.spread, 1.4) * fade
        if inside > 0.01 {
            let r = drop.orb * CGFloat(1 + 3 * drop.spread)
            var colour = graphics
            // Saturated colour over white is louder than pale colour over
            // black at the same alpha, so the light set is held back.
            colour.opacity = inside * (dark ? 1 : 0.7)
            colour.clip(to: drop.path)
            colour.addFilter(.blur(radius: max(2, r * 0.45)))
            colour.drawLayer { layer in
                for (i, c) in colors.enumerated() {
                    let a = t * (1.6 + 0.35 * Double(i)) * (i.isMultiple(of: 2) ? 1 : -1) + Double(i) * 1.57
                    let orbit = r * 0.42
                    let centre = CGPoint(x: core.x + CGFloat(cos(a)) * orbit,
                                         y: core.y + CGFloat(sin(a)) * orbit)
                    let size = r * 0.72
                    layer.fill(Path(ellipseIn: CGRect(x: centre.x - size, y: centre.y - size,
                                                      width: size * 2, height: size * 2)),
                               with: .color(c.opacity(0.85)))
                }
            }
        }

        // The rim: a thin glow in Siri's colours turning round the edge, the
        // way iOS 27 lights the Dynamic Island's perimeter.
        let turn = Angle.degrees(t / 3.2 * 360)
        let rim = GraphicsContext.Shading.conicGradient(AILight.rim(scheme), center: core, angle: turn)
        var glow = graphics
        glow.opacity = fade * 0.75
        glow.addFilter(.blur(radius: 3))
        glow.drawLayer { layer in layer.stroke(drop.path, with: rim, lineWidth: 3) }

        var line = graphics
        line.opacity = fade * 0.9
        line.stroke(drop.path, with: rim, lineWidth: 1.1)

        // Light on the top-right edge, where every material in the app is lit
        // from (§5a). The stroke is the gradient's mask, so it has no edge of
        // its own. White does nothing on white, so light glass shows its
        // thickness the other way: a white inner edge where the light enters,
        // and the far edge, bottom-left, a shade darker where it leaves.
        let bounds = drop.path.boundingRect
        let lit = CGPoint(x: bounds.maxX, y: bounds.minY)
        let middle = CGPoint(x: bounds.midX, y: bounds.midY)
        var shine = graphics
        shine.opacity = fade * (dark ? 0.55 : 0.9)
        if !dark { shine.clip(to: drop.path) }
        shine.stroke(drop.path,
                     with: .linearGradient(Gradient(colors: [.white, .white.opacity(0)]),
                                           startPoint: lit, endPoint: middle),
                     lineWidth: dark ? 1.2 : 3)
        if !dark {
            var far = graphics
            far.opacity = fade * 0.18
            far.stroke(drop.path,
                       with: .linearGradient(Gradient(colors: [Color(red: 0.06, green: 0.28, blue: 0.49),
                                                               Color(red: 0.06, green: 0.28, blue: 0.49).opacity(0)]),
                                             startPoint: CGPoint(x: bounds.minX, y: bounds.maxY),
                                             endPoint: middle),
                       lineWidth: 1)
        }
    }

    /// The matrix's dots, falling into the core in Siri's colours and shrinking
    /// as the drop grows out of them.
    private func drawDots(_ graphics: inout GraphicsContext, core: CGPoint, elapsed t: Double, colors: [Color]) {
        let u = DropShape.unit(t, 0, LiquidBurst.gather)
        guard u < 1 else { return }
        let pull = CGFloat(u * u)
        let field: CGFloat = 20
        let pitch = ThinkingMatrix.pitch(for: field)
        let dot = ThinkingMatrix.dotSize(for: field) / 2 * CGFloat(1 - 0.6 * u)

        var dots = graphics
        dots.opacity = 1 - DropShape.ease(u)
        for (n, cell) in ThinkingMatrix.cells.enumerated() {
            let x = core.x + CGFloat(cell.x) * pitch * (1 - pull)
            let y = core.y + CGFloat(cell.y) * pitch * (1 - pull)
            dots.fill(Path(ellipseIn: CGRect(x: x - dot, y: y - dot, width: dot * 2, height: dot * 2)),
                      with: .color(colors[n % colors.count]))
        }
    }
}
