//
//  LiquidReveal.swift
//  LCVI DECA Study App
//
//  Holds a finished AI answer until the thinking matrix's wave is reborn at the
//  centre, then bursts it out of the dot field as one liquid mass.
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

// MARK: - The reveal

/// Wraps an AI wait and the answer that replaces it.
///
/// Three beats, and the first is why this exists rather than a `transition`:
///
/// 1. **Hold.** The answer is not shown the moment it lands. It waits for
///    `ThinkingMatrix.nextCore(after:)` — the frame the ripple is reborn at the
///    centre and starts echoing out. That instant is *computed*, not guessed at:
///    the matrix is driven by `TimelineView(.animation)` off absolute time, so
///    its phase is a pure function of the clock and nothing has to hold a start
///    date to subtract from.
/// 2. **Gather.** The 21 dots rush into the core over `LiquidBurst.gather`.
/// 3. **Burst.** The merged mass flies outward along each dot's own ray and
///    floods the content.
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
/// the permanent loops, and this runs for `LiquidBurst.total` once per answer.
/// The masked content renders **once**; only the mask redraws per frame, which
/// is the whole reason the `TimelineView` is inside the mask rather than around
/// the body. Wrapping `AIProse` in a per-frame timeline would re-lay out a page
/// of text sixty times a second on an A11.
///
/// **The hold has a cost and it is worth stating**: an answer that lands just
/// after a core moment waits a full `ThinkingMatrix.cycleLength` — 0.82s, 0.41s
/// on average — before anything appears. The matrix is still rippling through
/// it, so it reads as the wait finishing rather than as a stall, but it is real
/// time added after the model is done.
struct AIAnswerReveal<Answer: View, Waiting: View>: View {
    /// True once the answer is ready to show. Flipping it starts the hold.
    let isReady: Bool
    /// Centre of the dot field in the answer's own coordinate space. The default
    /// is the matrix at the leading edge of an `AIThinkingRow`: a 20pt field, so
    /// its middle sits 10 in from the top-leading corner.
    var origin: BurstOrigin = LiquidBurst.inRow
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
    /// Guards the two timers against a second answer arriving mid-reveal. Same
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
                // The conditional is *inside* the mask on purpose. Applying and
                // removing a modifier above the content is §8.66's trap, and it
                // would re-identify the whole answer and re-lay out the prose at
                // the exact moment the burst finishes. The cost of the safe
                // version is one compositing layer left on a block that is
                // redrawn rarely.
                answer()
                    .mask {
                        if case .bursting(let start) = phase {
                            LiquidBurstMask(start: start, origin: origin)
                        } else {
                            Color.white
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
            // The container springs to the answer's height while the liquid is
            // still spreading, which is the order the effect wants: the card
            // opens, and then the content floods it.
            withAnimation(Motion.reveal) { phase = .bursting(start: start) }
            withAnimation(.easeOut(duration: LiquidBurst.gather)) { waitingShown = false }

            after(LiquidBurst.total) {
                guard token == run else { return }
                // Drops the `TimelineView`, so the canvas stops redrawing the
                // moment it has nothing left to draw.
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
         @ViewBuilder answer: @escaping () -> Answer) {
        self.init(isReady: isReady,
                  origin: origin,
                  onHold: { _ in },
                  answer: answer,
                  waiting: { AIThinkingRow(label: label, detail: detail, tint: tint) })
    }
}

// MARK: - The liquid

/// The dot field gathering into one mass and bursting out of it, drawn as a mask
/// over the answer.
///
/// Reads the same absolute clock `ThinkingMatrix` does, so the first frame it
/// draws is the frame the matrix was showing — the dots do not jump when one
/// hands over to the other.
private struct LiquidBurstMask: View {
    let start: Double
    let origin: BurstOrigin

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

    var body: some View {
        TimelineView(.animation) { context in
            Canvas { graphics, size in
                draw(&graphics,
                     size: size,
                     elapsed: context.date.timeIntervalSinceReferenceDate - start)
            }
        }
    }

    private func draw(_ graphics: inout GraphicsContext, size: CGSize, elapsed: Double) {
        let origin = self.origin.resolved(in: size)
        let gather = min(1, max(0, elapsed / LiquidBurst.gather))
        let spread = min(1, max(0, (elapsed - LiquidBurst.gather) / LiquidBurst.spread))

        // Accelerates inward, then leaves fast and settles. The seam between the
        // two is a genuine reversal at the moment of most compression, which is
        // what an explosion is — §8.58 is about slope jumps nobody intended, and
        // this one is the point of the whole thing.
        let pull = gather * gather
        let push = 1 - pow(1 - spread, 3)

        // The far corner. Every blob reaches this radius by the end, so the
        // union is guaranteed to cover the content rather than very nearly cover
        // it and leave a corner behind.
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
        func rest(_ shell: Int) -> CGFloat {
            dot * ThinkingMatrix.state(at: start, ring: shell).scale
        }
        func radius(_ shell: Int) -> CGFloat {
            let base = rest(shell)
            return base + (merged - base) * pull + (reach - merged) * push
        }

        // One filter serves the whole field, so it is sized off the smallest
        // blob on screen — the core. Every larger one then gets proportionally
        // *less* blur than the ratio asks for, which only sharpens it, and the
        // peak stays far above the threshold either way.
        let blur = min(Self.blurCap, max(0.6, radius(0) * Self.blurRatio))

        // Blur first, then threshold: two blurred discs cross the threshold in
        // the gap between them, and that crossing *is* the neck. Filters added
        // later sit closer to the drawing, so the pair reads backwards.
        graphics.addFilter(.alphaThreshold(min: 0.5, color: .white))
        graphics.addFilter(.blur(radius: blur))

        graphics.drawLayer { layer in
            for cell in ThinkingMatrix.cells {
                let lattice = CGPoint(x: origin.x + CGFloat(cell.x) * pitch,
                                      y: origin.y + CGFloat(cell.y) * pitch)

                // In toward the core, then out along this dot's own ray. The
                // centre has no ray and simply swells, which is what makes it
                // read as the thing the rest came out of.
                let toCore = CGPoint(x: lattice.x + (origin.x - lattice.x) * pull,
                                     y: lattice.y + (origin.y - lattice.y) * pull)
                let ray = Self.ray(x: cell.x, y: cell.y)
                let centre = CGPoint(x: toCore.x + ray.dx * reach * Self.travel * push,
                                     y: toCore.y + ray.dy * reach * Self.travel * push)

                let r = radius(cell.shell)
                layer.fill(Path(ellipseIn: CGRect(x: centre.x - r,
                                                  y: centre.y - r,
                                                  width: r * 2,
                                                  height: r * 2)),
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
