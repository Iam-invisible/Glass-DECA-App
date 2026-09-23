//
//  LiquidReveal.swift
//  LCVI DECA Study App
//
//  When an AI answer lands, the button that asked for it turns to glass and the
//  glass flows out of it into the answer, with light running along its edge —
//  iOS 27's Siri, which comes out of the Dynamic Island in white liquid light —
//  until it fills the answer, the light runs once round it, and it clears.
//

import SwiftUI

// MARK: - Timing

/// The beats the liquid runs to.
///
/// **Every travel beat here is 0.54 of the first oozing version** — 0.75, 0.8
/// and 0.9, each asked for as "a little faster". Scaled together rather than
/// trimmed one at a time, so the ooze keeps its shape: the fingers, the creep
/// from the first frame and the order the beats land in are all ratios, and all
/// survive a uniform scale.
enum LiquidBurst {
    /// The button's own drawing fades over this as the glass takes its shape.
    static let gather: Double = 0.17
    /// How long one point of the edge takes to reach the outline: 0.40s for
    /// the shortest trip, up to 0.71s for the longest. Every point runs for
    /// roughly the same time over very different distances, so the far side of
    /// the answer is the fastest part of the liquid — it pours out of the
    /// button toward the far edge rather than swelling evenly.
    static let travelNear: Double = 0.40
    static let travelFar: Double = 0.31
    /// Once it has filled, the light runs once round the edge.
    static let sweepStart: Double = 0.70
    static let sweepEnd: Double = 1.24
    /// The glass clears between these, and the answer is left as the app draws it.
    static let clearStart: Double = 1.03
    static let total: Double = 1.40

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

/// Where the liquid starts if no button reported where it is.
///
/// Only a fallback now. The liquid starts as the button that asked for the
/// answer (`aiRevealSource()`), and every call site marks one; this is what a
/// site that forgot would get — a small capsule of glass at this point.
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

// MARK: - Where the button is

/// The coordinate space an answer and the button that asked for it are both
/// measured in. Named rather than global, so neither frame moves when the page
/// scrolls and nothing re-renders on a scroll.
enum AIRevealSpace {
    static let name = "ai.reveal"
}

private struct AIRevealSourceKey: PreferenceKey {
    static var defaultValue: CGRect? = nil
    static func reduce(value: inout CGRect?, nextValue: () -> CGRect?) {
        value = nextValue() ?? value
    }
}

private struct AIRevealFrameKey: PreferenceKey {
    static var defaultValue: CGRect? = nil
    static func reduce(value: inout CGRect?, nextValue: () -> CGRect?) {
        value = nextValue() ?? value
    }
}

private struct AIRevealSourceEnvironmentKey: EnvironmentKey {
    static let defaultValue: CGRect? = nil
}

extension EnvironmentValues {
    /// The button's frame in `AIRevealSpace`, handed down to the reveal.
    fileprivate var aiRevealSource: CGRect? {
        get { self[AIRevealSourceEnvironmentKey.self] }
        set { self[AIRevealSourceEnvironmentKey.self] = newValue }
    }
}

extension View {
    /// Marks the button an AI answer flows out of.
    func aiRevealSource() -> some View {
        background(GeometryReader { geo in
            Color.clear.preference(key: AIRevealSourceKey.self,
                                   value: geo.frame(in: .named(AIRevealSpace.name)))
        })
    }

    /// Applied to something that contains both the button and the
    /// `AIAnswerReveal`. It measures the button, and hands its frame down to
    /// the reveal — a preference goes up and an environment value comes back
    /// down, because the two are usually siblings and cannot see each other.
    func aiRevealSpace() -> some View {
        modifier(AIRevealSpaceModifier())
    }
}

private struct AIRevealSpaceModifier: ViewModifier {
    @State private var source: CGRect?

    func body(content: Content) -> some View {
        content
            .environment(\.aiRevealSource, source)
            .onPreferenceChange(AIRevealSourceKey.self) { frame in
                if frame != source { source = frame }
            }
            .coordinateSpace(name: AIRevealSpace.name)
    }
}

// MARK: - The reveal

/// Wraps an AI wait and the answer that replaces it.
///
/// After iOS 27's Siri, which comes out of the Dynamic Island as dark Liquid
/// Glass lit by white light. Here the Dynamic Island is the button that asked:
///
/// 1. **The button turns to glass.** The liquid's first frame is the button's
///    own capsule, drawn exactly over it.
/// 2. **It pours out.** Every point of the capsule's edge flows to the matching
///    point of the answer's outline on its own eased curve, running ahead or
///    behind in slow lobes, so the edge advances in fingers that merge. The
///    far side of the answer is the fastest, so it pours rather than swells.
///    The answer is revealed inside the liquid, under glass.
/// 3. **Light.** The edge is the light: a white line and a glow, light soaked
///    into the glass behind it and spilling out onto the page, strongest while
///    it moves. Once it has filled, a highlight runs once round the edge.
/// 4. **Clear.** The glass thins away and leaves the answer as the app draws it.
///
/// **It no longer waits for the thinking matrix.** The earlier versions came
/// out of the dot field, so they held the answer until the ripple was back at
/// its centre. Asked to come out of the button instead, there is nothing to
/// wait for, and the reveal starts the frame the answer lands.
///
/// **Where the button is comes from `aiRevealSource()` and `aiRevealSpace()`**:
/// the button reports its frame, the space hands it down, and the reveal takes
/// it relative to itself at the moment it starts. So a site marks its button,
/// and wraps the button and the reveal in the space.
///
/// **No shader in any of it.** The shape is a `Path` rebuilt each frame and
/// both layers are `Canvas`, which is iOS 15. §5's rule stands: a `.metal` file
/// is a build failure on this install, and `colorEffect` is iOS 17 — which is
/// also why the glass does not refract what is behind it the way Apple's does.
/// Dark mode is iOS 27's dark glass with white light. Light mode, which iOS 27's
/// Siri does not have, is frosted light glass with the light in the palette's
/// own blues, because white light does nothing on a white card.
///
/// Affordable because it is **transient**: 1.4s once per answer. The answer
/// itself renders **once**; only the mask and the glass redraw per frame, which
/// is why their `TimelineView`s are inside them and not around the body.
struct AIAnswerReveal<Answer: View, Waiting: View>: View {
    /// True once the answer is ready to show. Flipping it starts the reveal.
    let isReady: Bool
    /// Where the liquid starts if no button reported its frame. See `BurstOrigin`.
    var origin: BurstOrigin = LiquidBurst.inRow
    /// The outline the liquid fills. See `LightEdge`.
    var edge: LightEdge = .text
    /// Called `false` when the reveal begins.
    ///
    /// Kept for the two sites whose button is outside this view: they OR it
    /// into the button's busy state. There is no hold any more, so it is only
    /// ever told `false`, the frame the answer lands.
    var onHold: (Bool) -> Void = { _ in }

    @ViewBuilder var answer: () -> Answer
    @ViewBuilder var waiting: () -> Waiting

    @Environment(\.glassReduceMotion) private var reduceMotion
    /// A screen reader gains nothing from a visual reveal and should not be held
    /// behind one. Read separately from Reduce Motion because the two are
    /// different people: VoiceOver runs without it often enough to matter.
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
    @Environment(\.aiRevealSource) private var source

    private enum Phase: Equatable {
        case waiting
        /// Absolute time the reveal began, and the button's frame in this
        /// view's own coordinates, taken at that moment.
        case revealing(start: Double, from: CGRect)
        case shown
    }

    @State private var phase: Phase = .waiting
    @State private var waitingShown = true
    /// This view's own frame in `AIRevealSpace`, for turning the button's frame
    /// into this view's coordinates.
    @State private var frame: CGRect?
    /// Guards the timer against a second answer arriving mid-reveal. Same
    /// family as §8.3 — a view outliving the event that configured it.
    @State private var run = 0

    var body: some View {
        ZStack(alignment: .topLeading) {
            // Kept mounted through the reveal rather than removed at the start
            // of it: it fades as the glass takes the button's shape, so nothing
            // pops out from under the liquid.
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
                        if case .revealing(let start, let from) = phase {
                            DropMask(start: start, from: from, edge: edge)
                        } else {
                            Color.white
                        }
                    }
                    .overlay {
                        if case .revealing(let start, let from) = phase {
                            DropGlass(start: start, from: from, edge: edge)
                        }
                    }
            }
        }
        .background(GeometryReader { geo in
            Color.clear.preference(key: AIRevealFrameKey.self,
                                   value: geo.frame(in: .named(AIRevealSpace.name)))
        })
        .onPreferenceChange(AIRevealFrameKey.self) { value in
            if value != frame { frame = value }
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

    /// The button's frame in this view's own coordinates, or a small capsule at
    /// `origin` if no button reported one.
    private var startFrame: CGRect {
        if let source, let frame {
            return source.offsetBy(dx: -frame.minX, dy: -frame.minY)
        }
        let size = frame?.size ?? CGSize(width: 40, height: 20)
        let point = origin.resolved(in: size)
        return CGRect(x: point.x - 20, y: point.y - 10, width: 40, height: 20)
    }

    private func begin() {
        guard phase == .waiting else { return }
        onHold(false)
        guard !reduceMotion, !voiceOver else {
            phase = .shown
            waitingShown = false
            return
        }

        run &+= 1
        let token = run
        let start = Date().timeIntervalSinceReferenceDate
        // The container springs to the answer's height while the liquid is
        // pouring, which is the order the effect wants: the space opens, and
        // the liquid flows into it.
        withAnimation(Motion.reveal) { phase = .revealing(start: start, from: startFrame) }
        withAnimation(.easeOut(duration: LiquidBurst.gather)) { waitingShown = false }

        DispatchQueue.main.asyncAfter(deadline: .now() + LiquidBurst.total) {
            guard token == run else { return }
            // Drops both `TimelineView`s, so nothing redraws once there is
            // nothing left to draw.
            phase = .shown
        }
    }

    private func reset() {
        run &+= 1
        phase = .waiting
        waitingShown = true
        onHold(false)
    }
}

extension AIAnswerReveal where Waiting == AIThinkingRow {
    /// A wait shown as a thinking row rather than a busy button. No site uses
    /// it now — each keeps its button on screen to flow out of — but it is the
    /// shape a new site without a button would want.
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

/// The AI button in its busy state, marked as the thing the answer flows out of.
/// The wait for the in-place sites, where the answer takes the button's place.
struct AIBusyButton: View {
    let title: String
    var systemImage: String = "sparkles"

    var body: some View {
        AIActionButton(title: title, systemImage: systemImage, isBusy: true) {}
            .aiRevealSource()
    }
}

// MARK: - The liquid

/// The liquid's outline on one frame, shared by the mask and the glass so the
/// two cannot disagree about where it is.
private struct DropShape {
    let path: Path
    /// The exact outline the liquid is filling.
    let outline: Path
    /// How far the liquid has got, 0 to 1, averaged over its edge.
    let spread: Double
    /// 0 until the glass starts to clear, 1 once it has.
    let clear: Double

    /// Points round the edge. Enough that a corner 500pt away still gets
    /// several, since they are spaced by angle, not by distance along the edge.
    private static let rays = 160

    /// `from` is the button's frame and `answer` the answer's, both in the same
    /// coordinates.
    init(elapsed t: Double, from: CGRect, answer: CGRect, edge: LightEdge) {
        let bounds = answer.insetBy(dx: -edge.outset, dy: -edge.outset)
        let radius = min(edge.radius, bounds.width / 2, bounds.height / 2)
        outline = Path(roundedRect: bounds, cornerRadius: radius, style: .continuous)
        clear = Self.ease(Self.unit(t, LiquidBurst.clearStart, LiquidBurst.total))

        // Both shapes are rounded rectangles — the button is one whose radius
        // is half its height — and both are convex, so each point of one can be
        // paired with the point of the other at the same angle from its own
        // centre. That pairing is what lets the button flow into the answer
        // wherever the two sit: in place, or one above the other.
        let buttonRadius = min(from.height, from.width) / 2
        let buttonCore = from.insetBy(dx: buttonRadius, dy: buttonRadius)
        let buttonCentre = CGPoint(x: from.midX, y: from.midY)
        let answerCore = bounds.insetBy(dx: radius, dy: radius)
        let answerCentre = CGPoint(x: bounds.midX, y: bounds.midY)

        var starts: [CGPoint] = []
        var targets: [CGPoint] = []
        var distances: [CGFloat] = []
        starts.reserveCapacity(Self.rays)
        targets.reserveCapacity(Self.rays)
        distances.reserveCapacity(Self.rays)
        for i in 0..<Self.rays {
            let a = 2 * Double.pi * Double(i) / Double(Self.rays)
            let dx = CGFloat(cos(a)), dy = CGFloat(sin(a))
            let s = Self.hit(from: buttonCentre, dx: dx, dy: dy, core: buttonCore,
                             radius: buttonRadius, limit: hypot(from.width, from.height) + 2)
            let r = Self.hit(from: answerCentre, dx: dx, dy: dy, core: answerCore,
                             radius: radius, limit: hypot(bounds.width, bounds.height) + 2)
            let start = CGPoint(x: buttonCentre.x + dx * s, y: buttonCentre.y + dy * s)
            let target = CGPoint(x: answerCentre.x + dx * r, y: answerCentre.y + dy * r)
            starts.append(start)
            targets.append(target)
            distances.append(hypot(target.x - start.x, target.y - start.y))
        }
        let farthest = max(1, distances.max() ?? 1)

        // A slow ripple along the edge after it lands: surface tension, dying
        // away. Nothing while it is flowing, when the lobes carry the shape.
        let settle = Self.unit(t, 0.54, LiquidBurst.clearStart + 0.16)
        let ripple = CGFloat(3.5 * sin(.pi * settle) * (1 - settle))

        // Where each point is on its way, in order. Every point runs on the
        // same curve and differs only in how long it takes, which is set by how
        // far it goes, so neighbours move at nearly the same rate and can never
        // overtake each other.
        var base: [CGPoint] = []
        var progress: [Double] = []
        base.reserveCapacity(Self.rays)
        progress.reserveCapacity(Self.rays)
        var total = 0.0
        for i in 0..<Self.rays {
            let distance = Double(distances[i] / farthest)
            let duration = LiquidBurst.travelNear + LiquidBurst.travelFar * distance
            let p = Self.viscous(Self.unit(t, 0, duration))
            total += p
            progress.append(p)
            let pc = CGFloat(p), start = starts[i], target = targets[i]
            base.append(CGPoint(x: start.x + (target.x - start.x) * pc,
                                y: start.y + (target.y - start.y) * pc))
        }
        let centroid = CGPoint(x: base.reduce(0) { $0 + $1.x } / CGFloat(Self.rays),
                               y: base.reduce(0) { $0 + $1.y } / CGFloat(Self.rays))

        // The ooze is a bulge of the edge, pushed out or drawn in along its own
        // normal: slow broad lobes that swell while the liquid moves and die
        // away as it lands.
        //
        // **It used to be a difference in timing, and that folded the edge.**
        // With some points leaving later than their neighbours, two points
        // travelling almost the same path could overtake one another. Simulated
        // with a button inside a card over a tall answer, the edge crossed
        // itself three times on the way down. A bulge along the normal cannot
        // reorder points along the edge; the same simulation, and a stress case
        // with a 60pt button over a 1,200pt answer, found no crossing at all.
        var points: [CGPoint] = []
        points.reserveCapacity(Self.rays)
        for i in 0..<Self.rays {
            let a = 2 * Double.pi * Double(i) / Double(Self.rays)
            // Low counts only — 2, 3 and 5 lobes round the whole edge, drifting
            // slowly — so the fingers are broad and soft. Higher counts make
            // spikes, which read as something breaking rather than flowing.
            let lobe = 0.5 * sin(2 * a + 0.9 * t + 0.7)
                + 0.33 * sin(3 * a - 0.6 * t + 2.1)
                + 0.17 * sin(5 * a + 1.3 * t)

            let previous = base[(i - 1 + Self.rays) % Self.rays], next = base[(i + 1) % Self.rays]
            let tx = next.x - previous.x, ty = next.y - previous.y
            let length = max(0.0001, hypot(tx, ty))
            var nx = ty / length, ny = -tx / length
            let point = base[i]
            if (point.x - centroid.x) * nx + (point.y - centroid.y) * ny < 0 { nx = -nx; ny = -ny }

            // Up to 14pt, and never more than a quarter of how far this point
            // has come, so the button's own outline is exact on the first frame.
            let p = progress[i]
            let reach = min(14, 0.25 * distances[i] * CGFloat(p)) * CGFloat(sin(.pi * p))
            let wave = CGFloat(sin(3 * a + 4 * t) + 0.5 * sin(5 * a - 3 * t))
            let push = CGFloat(lobe) * reach + ripple * wave * CGFloat(p) * CGFloat(1 - clear)
            points.append(CGPoint(x: point.x + nx * push, y: point.y + ny * push))
        }
        spread = total / Double(Self.rays)
        path = Self.smooth(points)
    }

    // MARK: Arithmetic

    /// Fastest in the middle and slow against the wall — mostly smootherstep,
    /// which lands with no jolt — with 30% of a straight line mixed in, so it
    /// moves from the first frame instead of waiting to get going.
    private static func viscous(_ u: Double) -> Double {
        0.3 * u + 0.7 * (u * u * u * (u * (6 * u - 15) + 10))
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

/// The liquid as a mask over the answer.
///
/// While the glass clears, the exact outline and then the whole frame fade in
/// underneath it. The spline is a close fit to the rounded rectangle, not an
/// exact one, and a card's shadow reaches outside it — handing over in one
/// frame would pop both.
private struct DropMask: View {
    let start: Double
    let from: CGRect
    let edge: LightEdge

    var body: some View {
        TimelineView(.animation) { context in
            Canvas { graphics, size in
                let answer = CGRect(origin: .zero, size: size)
                let drop = DropShape(elapsed: context.date.timeIntervalSinceReferenceDate - start,
                                     from: from, answer: answer, edge: edge)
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

// MARK: - The light

/// The glass and the light running through it.
///
/// **White light, not Siri's old colours.** iOS 27's glow is the WWDC26 art's:
/// bright white with faint hints of pink, blue, purple and orange, on dark. So in
/// dark mode the light is white, and the colour is only a sheen along the line —
/// pale enough that it reads as white light catching, not as colours. In light
/// mode white light does nothing on a white card, so the light is the palette's
/// own blues, `royal` and `sky`, and needs no carve-out at all.
///
/// §5a's fifth carve-out now covers only that dark-mode sheen. Its stops are
/// within a few points of white, so they sit nowhere near the state colours:
/// the nearest is the faint peach to the dark streak flame.
enum AILight {
    /// The glow along the edge and the light soaking into the glass behind it.
    static func glow(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(red: 0.84, green: 0.91, blue: 1.0) : hex(0x2A71B9)
    }

    /// The line itself, as a ring of colour that turns round the edge.
    static func line(_ scheme: ColorScheme) -> Gradient {
        scheme == .dark
            ? Gradient(colors: [0xFFFFFF, 0xE6DCFF, 0xFFFFFF, 0xD8E8FF, 0xFFFFFF, 0xFFE4EE, 0xFFFFFF, 0xFFEEDC, 0xFFFFFF].map { hex($0) })
            : Gradient(colors: [0x2A71B9, 0x61A1D7, 0x0F487C, 0x61A1D7, 0x2A71B9].map { hex($0) })
    }

    /// The bright highlight that runs once round the edge when it has filled.
    static func sweep(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? .white : hex(0x2A71B9)
    }

    /// Dark: `deep` taken almost to black, so it is dark glass rather than a
    /// black hole. Light: a cool white just above the card (`#ECF4FA`), so the
    /// liquid is a lighter layer lying on the card.
    static func glass(_ scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color(red: 0.02, green: 0.045, blue: 0.09)
            : Color(red: 0.975, green: 0.985, blue: 1.0)
    }

    private static func hex(_ value: UInt32) -> Color {
        Color(red: Double((value >> 16) & 0xFF) / 255,
              green: Double((value >> 8) & 0xFF) / 255,
              blue: Double(value & 0xFF) / 255)
    }
}

/// The glass drawn over the answer, with the light along its edge.
private struct DropGlass: View {
    let start: Double
    /// The button's frame, in the answer's coordinates.
    let from: CGRect
    let edge: LightEdge

    @Environment(\.colorScheme) private var scheme

    /// Room outside the outline for the light that spills onto the page and,
    /// in light mode, the shadow. The spill's blur reaches about 40pt past the
    /// edge; any less room and it is cut square at the canvas.
    private static let bleed: CGFloat = 48

    var body: some View {
        // The canvas has to reach the button as well as the answer, since the
        // liquid starts there — above the answer, for the two sites whose
        // button sits over it.
        let top = Self.bleed + max(edge.outset, -from.minY)
        let side = Self.bleed + max(edge.outset, -from.minX)
        let bottom = Self.bleed + edge.outset
        TimelineView(.animation) { context in
            Canvas { graphics, size in
                let answer = CGRect(x: side, y: top,
                                    width: max(0, size.width - side * 2),
                                    height: max(0, size.height - top - bottom))
                draw(&graphics, answer: answer,
                     button: from.offsetBy(dx: side, dy: top),
                     elapsed: context.date.timeIntervalSinceReferenceDate - start)
            }
        }
        .padding(EdgeInsets(top: -top, leading: -side, bottom: -bottom, trailing: -side))
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func draw(_ graphics: inout GraphicsContext, answer: CGRect, button: CGRect, elapsed t: Double) {
        guard answer.width > 1, answer.height > 1, t >= 0 else { return }
        let dark = scheme == .dark
        let drop = DropShape(elapsed: t, from: button, answer: answer, edge: edge)
        let fade = 1 - drop.clear
        let core = CGPoint(x: button.midX, y: button.midY)
        // The light is strongest while the liquid is moving and eases to a
        // resting glow once it has filled — light carried by the flow.
        let moving = 1 - DropShape.ease(DropShape.unit(drop.spread, 0.75, 1))
        let glow = AILight.glow(scheme)
        guard fade > 0.005 else { return }
        // Light glass on a light card has almost no step to show its edge, so
        // it casts a soft shadow, which is how a light surface says it is
        // raised (§5's elevation rule). Dark glass does not: a shadow does
        // nothing on black.
        if !dark {
            var shadow = graphics
            shadow.opacity = fade * 0.12
            shadow.addFilter(.blur(radius: 6))
            shadow.translateBy(x: -1, y: 3)
            shadow.fill(drop.path, with: .color(Color(red: 0.06, green: 0.28, blue: 0.49)))
        }

        // The glass. Thinner once it has filled, so the answer starts showing
        // through before it clears.
        var body = graphics
        body.opacity = fade * (dark ? 0.9 - 0.2 * drop.spread : 0.88 - 0.22 * drop.spread)
        body.fill(drop.path, with: .color(AILight.glass(scheme)))

        // The light is not a border. It fills the liquid from its edge in, and
        // spills out past it onto the page, the way light carried in glass
        // lights what it is lying on. Asked for as "more spill, not like just a
        // border"; the first version held all of it to a 34pt band inside the
        // edge and a 5pt glow on it, which read as an outline.

        // A wash through the whole body, so the glass itself is lit while the
        // liquid moves, not only its rim.
        var wash = graphics
        wash.opacity = fade * (dark ? 0.16 : 0.1) * (0.35 + 0.65 * moving)
        wash.fill(drop.path, with: .color(glow))

        // Light soaking in from the edge: a wide soft stroke of the edge, kept
        // inside it, so it follows every lobe exactly.
        var soak = graphics
        soak.opacity = fade * (dark ? 0.55 : 0.3) * (0.5 + 0.5 * moving)
        soak.clip(to: drop.path)
        soak.addFilter(.blur(radius: 26))
        soak.drawLayer { layer in layer.stroke(drop.path, with: .color(glow), lineWidth: 80) }

        // And spilling out: the same stroke, not clipped, and softer, so the
        // light falls off onto the page around the liquid.
        var spill = graphics
        spill.opacity = fade * (dark ? 0.42 : 0.24) * (0.45 + 0.55 * moving)
        spill.addFilter(.blur(radius: 18))
        spill.drawLayer { layer in layer.stroke(drop.path, with: .color(glow), lineWidth: 16) }

        // The bright glow on the edge itself.
        var halo = graphics
        halo.opacity = fade * (dark ? 0.95 : 0.6) * (0.55 + 0.45 * moving)
        halo.addFilter(.blur(radius: 6))
        halo.drawLayer { layer in layer.stroke(drop.path, with: .color(glow), lineWidth: 8) }

        // The line: white light with a sheen turning slowly along it.
        let turn = Angle.degrees(t / 4.5 * 360)
        var line = graphics
        line.opacity = fade * (dark ? 1 : 0.85)
        line.stroke(drop.path,
                    with: .conicGradient(AILight.line(scheme), center: core, angle: turn),
                    lineWidth: 1.6)

        // Once it has filled, a bright highlight runs once round the edge: a
        // narrow lit arc of a conic gradient, turned, so the light travels
        // round the outline rather than switching on.
        let lap = DropShape.unit(t, LiquidBurst.sweepStart, LiquidBurst.sweepEnd)
        if lap > 0, lap < 1 {
            let bounds = drop.path.boundingRect
            let centre = CGPoint(x: bounds.midX, y: bounds.midY)
            let head = Angle.degrees(-90 + 360 * DropShape.ease(lap))
            let bright = AILight.sweep(scheme)
            let arc = Gradient(stops: [
                .init(color: bright.opacity(0), location: 0),
                .init(color: bright.opacity(0), location: 0.82),
                .init(color: bright, location: 0.97),
                .init(color: bright.opacity(0), location: 1)
            ])
            let strength = fade * sin(.pi * lap)
            var sweep = graphics
            sweep.opacity = strength
            sweep.addFilter(.blur(radius: 4))
            sweep.drawLayer { layer in
                layer.stroke(drop.path, with: .conicGradient(arc, center: centre, angle: head), lineWidth: 6)
            }
            var tip = graphics
            tip.opacity = strength
            tip.stroke(drop.path, with: .conicGradient(arc, center: centre, angle: head), lineWidth: 1.8)
        }
    }
}
