//
//  LiquidReveal.swift
//  LCVI DECA Study App
//
//  Holds a finished AI answer until the thinking matrix's wave is reborn at the
//  centre, then bursts it out of the dot field as one liquid mass lit in the
//  colours of on-device intelligence, and runs that light round the answer's
//  edge the way Siri's glow runs round an iPad's screen.
//

import SwiftUI

// MARK: - Timing

/// The burst's two beats, both taken from the ripple rather than picked.
enum LiquidBurst {
    /// The dots gather over exactly the time the core takes to reach full
    /// brightness, so they arrive at the centre as the centre lights.
    static var gather: Double { ThinkingMatrix.coreRise }

    /// How long the gathered mass takes to cross the content. `Motion.bouncy`'s
    /// response, so the burst lands on the same beat the rest of the app uses
    /// for something arriving.
    static let spread: Double = 0.42

    static var total: Double { gather + spread }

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
    /// and whose answer appears in a block below it. There is no shared place
    /// to burst from, so the liquid comes out of the block's own top edge at
    /// roughly where the button's dot field sits.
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

/// The outline the light runs round once the liquid reaches it, relative to
/// the answer's own frame.
///
/// Siri's glow runs round the screen because Siri is the whole device. Here the
/// thing the model made is the answer, so the light runs round the answer — and
/// that is also the only outline this view can draw on: an overlay inside a
/// scroll view cannot reach the screen's edge, and would sit under every
/// navigation bar and tab bar if it did.
struct LightEdge {
    /// How far outside the answer the outline runs.
    var outset: CGFloat
    var radius: CGFloat

    /// The answer is one card, so the light runs on the card's own edge.
    static let card = LightEdge(outset: 0, radius: Metrics.cardRadius)
    /// The answer is a stack of cards, or a label over them. The light runs just
    /// outside, at a radius concentric with their corners, so it clears the
    /// label and follows the cards' silhouette.
    static let cards = LightEdge(outset: 8, radius: Metrics.cardRadius + 8)
    /// The answer is text inside a card. The light rings the text, inside the
    /// card's own padding.
    static let text = LightEdge(outset: 8, radius: Metrics.controlRadius)
}

// MARK: - The reveal

/// Wraps an AI wait and the answer that replaces it.
///
/// Four beats, and the first is why this exists rather than a `transition`:
///
/// 1. **Hold.** The answer is not shown the moment it lands. It waits for
///    `ThinkingMatrix.nextCore(after:)` — the frame the ripple is reborn at the
///    centre and starts echoing out. That instant is *computed*, not guessed at:
///    the matrix is driven by `TimelineView(.animation)` off absolute time, so
///    its phase is a pure function of the clock and nothing has to hold a start
///    date to subtract from.
/// 2. **Gather.** The 21 dots rush into the core over `LiquidBurst.gather`, lit
///    in the spectrum as they go.
/// 3. **Burst.** The merged mass flies outward along each dot's own ray and
///    floods the content, with a band of coloured light riding its front.
/// 4. **Edge light.** Where the liquid meets the answer's outline, the outline
///    lights, and the light runs round it in both directions from the corner the
///    dots were in, blooms as the flood lands, flows for a moment, and goes.
///
/// **The liquid is metaballs, and it is Core Graphics.** The mask is a `Canvas`
/// that blurs a layer of circles and then `alphaThreshold`s it, which is what
/// turns overlapping discs into one surface with necks drawn between them
/// instead of a pile of circles. `GraphicsContext` is iOS 15, comfortably under
/// the 16.4 floor, and §5's rule stands: a `.metal` file is a *build failure* on
/// this install rather than a degraded feature, so nothing here compiles a
/// shader. `colorEffect` would have been the other route and is iOS 17.
///
/// Affordable because it is **transient** — §6's transforms-only rule governs
/// the permanent loops, and this runs for `AILight.total` once per answer. The
/// masked content renders **once**; only the mask and the light redraw per
/// frame, which is the whole reason both `TimelineView`s are inside them rather
/// than around the body. Wrapping `AIProse` in a per-frame timeline would re-lay
/// out a page of text sixty times a second on an A11.
///
/// **The hold has a cost and it is worth stating**: an answer that lands just
/// after a core moment waits a full `ThinkingMatrix.cycleLength` — 0.82s, 0.41s
/// on average — before anything appears. The matrix is still rippling through
/// it, so it reads as the wait finishing rather than as a stall, but it is real
/// time added after the model is done. The edge light is not: the answer is
/// fully readable the moment the flood lands, and the light only lingers on top.
struct AIAnswerReveal<Answer: View, Waiting: View>: View {
    /// True once the answer is ready to show. Flipping it starts the hold.
    let isReady: Bool
    /// Centre of the dot field in the answer's own coordinate space. The default
    /// is the matrix at the leading edge of an `AIThinkingRow`: a 20pt field, so
    /// its middle sits 10 in from the top-leading corner.
    var origin: BurstOrigin = LiquidBurst.inRow
    /// The outline the light runs round. See `LightEdge`.
    var edge: LightEdge = .text
    /// Called `true` when the answer lands and `false` when the burst begins.
    ///
    /// The two button-driven waits show their matrix **inside** a busy
    /// `PrimaryButton`, which this view does not own. They OR this into
    /// `isBusy`, so the dots are still rippling at the instant the burst comes
    /// out of them — without it the button returns to rest the moment the model
    /// finishes and the liquid arrives out of nothing.
    var onHold: (Bool) -> Void = { _ in }

    @ViewBuilder var answer: () -> Answer
    @ViewBuilder var waiting: () -> Waiting

    @Environment(\.glassReduceMotion) private var reduceMotion
    /// A screen reader gains nothing from a visual burst and should not be held
    /// behind one. Read separately from Reduce Motion because the two are
    /// different people: VoiceOver runs without it often enough to matter.
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver

    private enum Phase: Equatable {
        case waiting
        /// Absolute time the burst began.
        case bursting(start: Double)
        case shown
    }

    @State private var phase: Phase = .waiting
    @State private var waitingShown = true
    /// Absolute time the burst began, kept for as long as the light is on. It
    /// outlives `.bursting`, because the edge light runs on after the flood.
    @State private var lightStart: Double?
    /// Guards the timers against a second answer arriving mid-reveal. Same
    /// family as §8.3 — a view outliving the event that configured it.
    @State private var run = 0

    var body: some View {
        ZStack(alignment: .topLeading) {
            // Kept mounted through the burst rather than removed at the start of
            // it: the label fades while the dots gather, so the row does not pop
            // out from under its own animation.
            if phase != .shown {
                waiting()
                    .opacity(waitingShown ? 1 : 0)
                    .accessibilityHidden(!waitingShown)
            }

            if phase != .waiting {
                // The conditionals are *inside* the mask and the overlay on
                // purpose. Applying and removing a modifier above the content is
                // §8.66's trap, and it would re-identify the whole answer and
                // re-lay out the prose at the exact moment the burst finishes.
                // The cost of the safe version is one compositing layer left on
                // a block that is redrawn rarely.
                answer()
                    .mask {
                        if case .bursting(let start) = phase {
                            LiquidBurstMask(start: start, origin: origin)
                        } else {
                            Color.white
                        }
                    }
                    .overlay {
                        if let lightStart {
                            SummonLight(start: lightStart, origin: origin, edge: edge)
                        }
                    }
            }
        }
        .onAppear {
            // An answer already in hand on mount — coming back to a screen that
            // cached one — was never waited for, so it does not get a burst.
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
            lightStart = start
            // The container springs to the answer's height while the liquid is
            // still spreading, which is the order the effect wants: the card
            // opens, and then the content floods it.
            withAnimation(Motion.reveal) { phase = .bursting(start: start) }
            withAnimation(.easeOut(duration: LiquidBurst.gather)) { waitingShown = false }

            after(LiquidBurst.total) {
                guard token == run else { return }
                // Drops the mask's `TimelineView`, so it stops redrawing the
                // moment it has nothing left to draw.
                phase = .shown
            }
            after(AILight.total) {
                guard token == run else { return }
                lightStart = nil
            }
        }
    }

    private func reset() {
        run &+= 1
        phase = .waiting
        waitingShown = true
        lightStart = nil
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

// MARK: - The liquid

/// The dot field gathering into one mass and bursting out of it, frame by frame.
///
/// One piece of arithmetic serves the mask that reveals the answer and the light
/// that rides the liquid's front, so the two cannot disagree about where the
/// liquid is.
///
/// Reads the same absolute clock `ThinkingMatrix` does, so the first frame it
/// draws is the frame the matrix was showing — the dots do not jump when one
/// hands over to the other.
private struct LiquidField {
    struct Blob {
        let center: CGPoint
        let radius: CGFloat
    }

    let blobs: [Blob]
    /// How far the flood has got, 0 to 1.
    let spread: Double
    /// The furthest any part of the liquid reaches from the origin.
    let front: CGFloat
    private let blur: CGFloat

    /// The field the matrix was drawn at, which sets the lattice this starts on.
    private static let field: CGFloat = 20

    /// Blur, as a fraction of the blob it is softening.
    ///
    /// **Proportional rather than a ramp, and that is a real trap rather than a
    /// preference.** The obvious version grows the blur as the dots gather, on
    /// the reasoning that a wider blur is what necks them together. It does —
    /// and then it erases them. `alphaThreshold(min: 0.5)` draws nothing where
    /// the composited alpha is under a half, and a blur wide against its own
    /// disc flattens the peak below that: modelled, a 7pt blur on the 3.91pt
    /// gathered blob peaks at **0.145**, so the mask would have gone completely
    /// empty at the exact moment of most compression. At 0.35 of the radius the
    /// peak is 0.98 at every scale, because the ratio is what sets it.
    ///
    /// The merge is carried by the geometry instead, which is what a metaball
    /// is: the dots are 4.18pt apart with radii summing to 1.79 at rest and
    /// 3.30 by a quarter of the way in, so they neck on their own.
    private static let blurRatio: CGFloat = 0.35
    /// Past this the blobs are enormous and overlapping, so there is nothing
    /// left to neck and a 100pt blur would only cost frames.
    private static let blurCap: CGFloat = 8

    /// Radius the gathered mass reaches, as a multiple of a resting dot.
    private static let mergedDots: CGFloat = 2.4

    /// How far the blobs travel outward, against the distance they have to
    /// cover. Well under 1 — most of the covering is done by their radii, and
    /// that is what keeps the silhouette lobed instead of scattering it into
    /// separate islands.
    private static let travel: CGFloat = 0.55

    /// Where the push stops, as a fraction of the far corner's distance.
    ///
    /// **It used to run to 1, and the flood a student saw lasted 0.12s rather
    /// than 0.42.** At 1 the liquid ends 1.55 times past the far corner, so it
    /// had covered the answer by 29% of the spread — simulated across six
    /// layouts, 122–125ms in every one — and spent the rest travelling off the
    /// edge of the content at speed. The union covers everything once the push
    /// reaches **0.644–0.653** (the lobes reach 1.55 of it, less the 1.5% the
    /// union dips between two of them), whatever the answer's size, because
    /// every distance here scales with `reach`. 0.72 is that plus 10%. The
    /// flood now covers the answer at 53–55% of the spread — 223–231ms, nearly
    /// twice as long on screen — and spends the rest slowing into the far
    /// corner, so it is settling against the outline as the edge light peaks.
    private static let cover: CGFloat = 0.72

    init(start: Double, origin: CGPoint, size: CGSize, elapsed: Double) {
        let gather = min(1, max(0, elapsed / LiquidBurst.gather))
        let spread = min(1, max(0, (elapsed - LiquidBurst.gather) / LiquidBurst.spread))

        // Accelerates inward, then leaves fast and settles. The seam between the
        // two is a genuine reversal at the moment of most compression, which is
        // what an explosion is — §8.58 is about slope jumps nobody intended, and
        // this one is the point of the whole thing.
        let pull = CGFloat(gather * gather)
        let push = Self.cover * CGFloat(1 - pow(1 - spread, 3))

        // The far corner, which everything below is scaled against. See `cover`
        // for how far past it the liquid ends up, and why that is enough to
        // cover the content rather than very nearly cover it.
        let reach = hypot(max(origin.x, size.width - origin.x),
                          max(origin.y, size.height - origin.y))

        let pitch = ThinkingMatrix.pitch(for: Self.field)
        let dot = ThinkingMatrix.dotSize(for: Self.field) / 2
        let merged = dot * Self.mergedDots

        // The size the matrix was drawing each dot at on this very frame, so the
        // hand-over from one to the other has nothing to see. Ring 0 sits at
        // rest here by construction — `start` is its own phase zero — while the
        // outer shells are still carrying the wave on its way out, which is the
        // shape the whole hold exists to catch.
        func radius(_ shell: Int) -> CGFloat {
            let base = dot * CGFloat(ThinkingMatrix.state(at: start, ring: shell).scale)
            return base + (merged - base) * pull + (reach - merged) * push
        }

        var blobs: [Blob] = []
        var front: CGFloat = 0
        for cell in ThinkingMatrix.cells {
            let lattice = CGPoint(x: origin.x + CGFloat(cell.x) * pitch,
                                  y: origin.y + CGFloat(cell.y) * pitch)

            // In toward the core, then out along this dot's own ray. The centre
            // has no ray and simply swells, which is what makes it read as the
            // thing the rest came out of.
            let toCore = CGPoint(x: lattice.x + (origin.x - lattice.x) * pull,
                                 y: lattice.y + (origin.y - lattice.y) * pull)
            let ray = Self.ray(x: cell.x, y: cell.y)
            let centre = CGPoint(x: toCore.x + ray.dx * reach * Self.travel * push,
                                 y: toCore.y + ray.dy * reach * Self.travel * push)
            let r = radius(cell.shell)
            blobs.append(Blob(center: centre, radius: r))
            front = max(front, hypot(centre.x - origin.x, centre.y - origin.y) + r)
        }

        self.blobs = blobs
        self.spread = spread
        self.front = front
        // One filter serves the whole field, so it is sized off the smallest
        // blob on screen — the core. Every larger one then gets proportionally
        // *less* blur than the ratio asks for, which only sharpens it, and the
        // peak stays far above the threshold either way.
        self.blur = min(Self.blurCap, max(0.6, radius(0) * Self.blurRatio))
    }

    /// Draws the blobs as one surface, in white.
    func drawUnion(in context: inout GraphicsContext) {
        // Blur first, then threshold: two blurred discs cross the threshold in
        // the gap between them, and that crossing *is* the neck. Filters added
        // later sit closer to the drawing, so the pair reads backwards.
        context.addFilter(.alphaThreshold(min: 0.5, color: .white))
        context.addFilter(.blur(radius: blur))
        context.drawLayer { layer in
            for blob in blobs {
                layer.fill(Path(ellipseIn: CGRect(x: blob.center.x - blob.radius,
                                                  y: blob.center.y - blob.radius,
                                                  width: blob.radius * 2,
                                                  height: blob.radius * 2)),
                           with: .color(.white))
            }
        }
    }

    /// Unit direction out of the core. The centre cell returns zero.
    private static func ray(x: Int, y: Int) -> CGVector {
        let length = Double(x * x + y * y).squareRoot()
        guard length > 0 else { return .zero }
        return CGVector(dx: Double(x) / length, dy: Double(y) / length)
    }
}

/// The liquid, as a mask over the answer.
private struct LiquidBurstMask: View {
    let start: Double
    let origin: BurstOrigin

    var body: some View {
        TimelineView(.animation) { context in
            Canvas { graphics, size in
                LiquidField(start: start,
                            origin: origin.resolved(in: size),
                            size: size,
                            elapsed: context.date.timeIntervalSinceReferenceDate - start)
                    .drawUnion(in: &graphics)
            }
        }
    }
}

// MARK: - The light

/// The colours and the clock of the light an answer arrives in.
///
/// **This is §5a's fifth carve-out, and it is the only multi-hued thing in the
/// app.** The argument is the one that licenses the metal ramps: the others are
/// surfaces and this is light, and light passing through something is not a
/// colour anyone chose for a surface. It stays a carve-out rather than a leak
/// because it is on screen for about two seconds per answer, is never at rest
/// and never marks anything.
///
/// It also has no green and no red. Measured, every stop is at least ΔE2000
/// **20.6** from the correct and wrong colours in both schemes. Two pairs come
/// closer and are accepted rather than hidden: under colour-blind simulation the
/// dark cyan sits **4.4** from correct green, and the orange is **9** from the
/// streak flame in both schemes. Neither can be read as a mark, because the
/// light is a moving ring of five colours round an answer and never sits beside
/// a score.
///
/// Two sets, because light behaves differently on each ground. On black it is
/// emitted — pale, bright stops added with `plusLighter`. On a white card it
/// cannot be brighter than the card, so it is pigment instead — saturated stops
/// laid on with `multiply`, which also keeps dark text dark as the light
/// passes over it rather than painting across it.
enum AILight {
    /// Held at full strength once the liquid has landed.
    static let hold: Double = 0.75
    /// Then gone over this.
    static let fade: Double = 0.8
    /// From the core moment to the last frame of light.
    static var total: Double { LiquidBurst.total + hold + fade }

    /// One turn of the colours round the outline. The line and the bloom turn
    /// opposite ways at unrelated periods, so their colours slide across each
    /// other and never settle into one rotation — that sliding is most of what
    /// reads as liquid.
    static let lineTurn: Double = 3.4
    static let bloomTurn: Double = 5.3

    /// Orange, pink, violet, blue, cyan, and back through violet. The seam is
    /// violet rather than cyan straight to orange, because the midpoint of that
    /// pair in sRGB is a grey-green.
    private static let locations: [CGFloat] = [0, 0.16, 0.34, 0.52, 0.70, 0.86, 1]
    private static let lightHexes: [UInt32] = [0xF57A1F, 0xE8488F, 0x8B5CF6, 0x3E6BEF, 0x1AA3D9, 0x8B5CF6, 0xF57A1F]
    private static let darkHexes: [UInt32] = [0xFFB27A, 0xFF7EB6, 0xB58CFF, 0x7AA2FF, 0x6FD8FF, 0xB58CFF, 0xFFB27A]
    /// The bloom's strength round the ring. Uneven on purpose: bright lobes
    /// travelling round the edge are what make its width look like it moves.
    private static let lobes: [Double] = [1, 0.35, 0.9, 0.3, 1, 0.4, 1]

    private static let spectrumLight = make(lightHexes, lobes: nil)
    private static let spectrumDark = make(darkHexes, lobes: nil)
    private static let lobedLight = make(lightHexes, lobes: lobes)
    private static let lobedDark = make(darkHexes, lobes: lobes)

    static func spectrum(_ scheme: ColorScheme) -> Gradient {
        scheme == .dark ? spectrumDark : spectrumLight
    }

    static func lobed(_ scheme: ColorScheme) -> Gradient {
        scheme == .dark ? lobedDark : lobedLight
    }

    private static func make(_ hexes: [UInt32], lobes: [Double]?) -> Gradient {
        Gradient(stops: hexes.indices.map { i in
            let hex = hexes[i]
            let color = Color(red: Double((hex >> 16) & 0xFF) / 255,
                              green: Double((hex >> 8) & 0xFF) / 255,
                              blue: Double(hex & 0xFF) / 255)
            return Gradient.Stop(color: color.opacity(lobes?[i] ?? 1), location: locations[i])
        })
    }
}

/// The light itself: a band riding the liquid's front, then a glow running round
/// the answer's outline.
///
/// One `Canvas` on the same absolute clock as the mask, so the light is always
/// exactly where the liquid is. Everything is a function of `elapsed` — nothing
/// is animated by SwiftUI, and nothing here can drift from the mask or from the
/// matrix it came out of.
private struct SummonLight: View {
    let start: Double
    let origin: BurstOrigin
    let edge: LightEdge

    @Environment(\.colorScheme) private var scheme

    /// Room beyond the outline for the bloom to fall off in. The canvas is this
    /// much larger than the outline on every side; any less and the bloom's
    /// tail is cut square at the canvas edge at the moment it is widest.
    private static let bleed: CGFloat = 48

    var body: some View {
        let margin = edge.outset + Self.bleed
        TimelineView(.animation) { context in
            Canvas { graphics, size in
                let answer = CGRect(x: margin, y: margin,
                                    width: max(0, size.width - margin * 2),
                                    height: max(0, size.height - margin * 2))
                draw(&graphics,
                     canvas: CGRect(origin: .zero, size: size),
                     answer: answer,
                     elapsed: context.date.timeIntervalSinceReferenceDate - start)
            }
        }
        .padding(-margin)
        .blendMode(scheme == .dark ? .plusLighter : .multiply)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func draw(_ graphics: inout GraphicsContext,
                      canvas: CGRect,
                      answer: CGRect,
                      elapsed: Double) {
        guard answer.width > 1, answer.height > 1, elapsed >= 0 else { return }

        let local = origin.resolved(in: answer.size)
        let core = CGPoint(x: answer.minX + local.x, y: answer.minY + local.y)
        let bounds = answer.insetBy(dx: -edge.outset, dy: -edge.outset)
        let outline = Path(roundedRect: bounds, cornerRadius: edge.radius, style: .continuous)

        // While the liquid is still travelling, the outline is lit only as far
        // as the liquid has reached, and the liquid carries its own light.
        var front: CGFloat?
        if elapsed < LiquidBurst.total {
            let field = LiquidField(start: start, origin: local, size: answer.size, elapsed: elapsed)
            // Opened out over the last quarter of the spread, so the whole
            // outline is lit by the time the clip is dropped. A small answer's
            // far corner can sit inside the soft edge right up to the end, and
            // would otherwise brighten in one frame when it went.
            front = field.front + 120 * CGFloat(smooth(0.75, 1, field.spread))
            drawEdge(&graphics, canvas: canvas, outline: outline, bounds: bounds,
                     core: core, front: front, elapsed: elapsed)
            drawWave(&graphics, canvas: canvas, answer: answer, outline: outline,
                     core: core, field: field, elapsed: elapsed)
        } else {
            drawEdge(&graphics, canvas: canvas, outline: outline, bounds: bounds,
                     core: core, front: nil, elapsed: elapsed)
        }
    }

    /// The band of light on the liquid's front.
    ///
    /// While the dots gather the whole of each one is lit, so they arrive at the
    /// core as beads of colour. As the burst opens, the lit part hollows out
    /// from the centre and only the front carries it — a wave of light, not a
    /// coloured flood — and it fades as it reaches the outline, where the edge
    /// takes over.
    private func drawWave(_ graphics: inout GraphicsContext,
                          canvas: CGRect,
                          answer: CGRect,
                          outline: Path,
                          core: CGPoint,
                          field: LiquidField,
                          elapsed: Double) {
        let strength = 1 - smooth(0.7, 1, field.spread)
        guard strength > 0.01 else { return }

        // Absolute width, capped: proportional to the front it would be a
        // 200pt slab of colour across the text by the end.
        let band = min(44, field.front * 0.6) * CGFloat(smooth(0, 0.35, field.spread))
        let turn = Angle.degrees(elapsed / AILight.lineTurn * 360)

        var wave = graphics
        wave.opacity = strength * (scheme == .dark ? 0.9 : 0.7)
        // Blurred as one piece after it is cut to shape, which is what makes it
        // glow rather than sit on the text as a hard-edged stripe.
        wave.addFilter(.blur(radius: 3))
        wave.drawLayer { layer in
            layer.clip(to: outline)
            layer.clipToLayer { liquid in
                liquid.translateBy(x: answer.minX, y: answer.minY)
                field.drawUnion(in: &liquid)
            }
            if band > 1 {
                layer.clipToLayer { ring in
                    ring.fill(Path(canvas),
                              with: .radialGradient(Gradient(colors: [.clear, .white]),
                                                    center: core,
                                                    startRadius: max(0, field.front - band),
                                                    endRadius: max(0, field.front - band * 0.2)))
                }
            }
            layer.fill(Path(canvas),
                       with: .conicGradient(AILight.spectrum(scheme), center: core, angle: turn))
        }
    }

    /// The glow on the outline: a bloom, a glow and a line, three strokes of one
    /// ring of colour.
    ///
    /// **Built the way Siri's edge is**: a crisp bright line on the edge itself,
    /// a narrow glow around it, and a wide soft bloom whose strength varies round
    /// the ring. The line and glow turn one way and the bloom the other, so its
    /// bright lobes slide along the edge through the line's colours, and the
    /// light swells as the flood lands, which is the summon.
    private func drawEdge(_ graphics: inout GraphicsContext,
                          canvas: CGRect,
                          outline: Path,
                          bounds: CGRect,
                          core: CGPoint,
                          front: CGFloat?,
                          elapsed: Double) {
        let lit = LiquidBurst.gather
        let landed = LiquidBurst.total
        // Builds while the liquid travels, peaks as it lands, then eases back.
        let surge = elapsed <= landed
            ? smooth(lit, landed, elapsed)
            : exp(-(elapsed - landed) / 0.3)
        let rise = smooth(lit, lit + 0.16, elapsed)
        let fade = 1 - smooth(landed + AILight.hold, landed + AILight.hold + AILight.fade, elapsed)
        let strength = rise * fade * (0.8 + 0.2 * surge)
        guard strength > 0.005 else { return }

        let centre = CGPoint(x: bounds.midX, y: bounds.midY)
        let lineTurn = Angle.degrees(elapsed / AILight.lineTurn * 360)
        let bloomTurn = Angle.degrees(-elapsed / AILight.bloomTurn * 360)
        let swell = CGFloat(1 + 0.5 * surge)

        var light = graphics
        light.opacity = strength
        light.drawLayer { layer in
            // Lit from the corner the dots were in and outward in both
            // directions, exactly as far as the liquid has reached, with a soft
            // leading edge so the light travels along the outline rather than
            // switching on in segments.
            if let front {
                layer.clipToLayer { reach in
                    reach.fill(Path(canvas),
                               with: .radialGradient(Gradient(colors: [.white, .clear]),
                                                     center: core,
                                                     startRadius: front,
                                                     endRadius: front + 70))
                }
            }

            var bloom = layer
            bloom.opacity = scheme == .dark ? 0.6 : 0.42
            bloom.addFilter(.blur(radius: 12 * swell))
            bloom.drawLayer { ring in
                ring.stroke(outline,
                            with: .conicGradient(AILight.lobed(scheme), center: centre, angle: bloomTurn),
                            lineWidth: 10 * swell)
            }

            var glow = layer
            glow.addFilter(.blur(radius: 4))
            glow.drawLayer { ring in
                ring.stroke(outline,
                            with: .conicGradient(AILight.spectrum(scheme), center: centre, angle: lineTurn),
                            lineWidth: 4.5 * swell)
            }

            layer.stroke(outline,
                         with: .conicGradient(AILight.spectrum(scheme), center: centre, angle: lineTurn),
                         lineWidth: 1.6)
        }
    }

    /// Eased 0 → 1 as `x` runs from `a` to `b`.
    private func smooth(_ a: Double, _ b: Double, _ x: Double) -> Double {
        guard b > a else { return x >= b ? 1 : 0 }
        let u = min(1, max(0, (x - a) / (b - a)))
        return u * u * (3 - 2 * u)
    }
}
