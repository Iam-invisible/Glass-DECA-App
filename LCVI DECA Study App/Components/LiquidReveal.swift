//
//  LiquidReveal.swift
//  LCVI DECA Study App
//
//  When an AI answer lands, the button that asked for it lights up and the
//  light travels out of it across the answer as a soft wave, revealing the
//  answer as it passes — iOS 27's Siri, which comes out of the Dynamic Island
//  in white liquid light. The answer's edge lights where the wave reaches it,
//  a highlight runs once round, and the light fades.
//

import SwiftUI

// MARK: - Timing

/// The beats the light runs to.
enum LiquidBurst {
    /// The button's own drawing fades over this as the light leaves it.
    static let gather: Double = 0.17
    /// The button lights before anything leaves it, so the light is seen to
    /// come *from* the button rather than appear beside it.
    static let charge: Double = 0.12
    /// How long the wave takes to cross from the button to the far edge of the
    /// answer. Eased, so it leaves the button quickly and slows as it reaches
    /// the far edge, which is how light spreading into a space reads.
    static let travel: Double = 0.62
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
/// After iOS 27's Siri, which comes out of the Dynamic Island in white liquid
/// light. Here the Dynamic Island is the button that asked:
///
/// 1. **Charge.** The button lights.
/// 2. **Transfer.** The light leaves it as a soft wave shaped like the button
///    grown outward, and the answer fades in behind the wave as it passes.
/// 3. **Land.** The answer's edge lights where the wave reaches it, then a
///    highlight runs once round the edge.
/// 4. **Clear.** The light fades and leaves the answer as the app draws it.
///
/// **A transfer of light, not a morph of shape, and the shape was the fault.**
/// The version before this stretched the button's capsule point by point into
/// the answer's outline, as liquid glass. It read as weird: a button being
/// pulled out of shape. Light spreading from a source has no shape of its own to
/// deform — the set of points within a distance of the button *is* the button
/// grown outward, a rounded rectangle whose radius grows with it — so the wave
/// is exact at every frame and has nothing in it that can twist or fold.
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
/// **No shader in any of it.** Both layers are `Canvas`, which is iOS 15. §5's
/// rule stands: a `.metal` file is a build failure on this install. Dark mode is
/// white light; light mode is the palette's own blues, because white light does
/// nothing on a white card.
///
/// Affordable because it is **transient**: 1.4s once per answer. The answer
/// itself renders **once**; only the mask and the light redraw per frame, which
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
                            FrontMask(start: start, from: from, edge: edge)
                        } else {
                            Color.white
                        }
                    }
                    .overlay {
                        if case .revealing(let start, let from) = phase {
                            TransferLight(start: start, from: from, edge: edge)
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
            // Focus stays on the button that asked, so nothing else would
            // tell a VoiceOver user the answer has appeared below it.
            if voiceOver {
                UIAccessibility.post(notification: .announcement, argument: "Answer ready, below.")
            }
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

// MARK: - The wave

/// Where the light has reached on one frame, shared by the mask and the light
/// so the two cannot disagree.
private struct LightFront {
    /// Everything within `reach` of the button: the button grown outward.
    let front: Path
    /// The exact outline of the answer.
    let outline: Path
    let button: Path
    /// How far the wave has spread from the button's edge, in points.
    let reach: CGFloat
    /// How far along its journey the wave is, 0 to 1.
    let travel: Double
    /// 0 until the light starts to fade, 1 once it has.
    let clear: Double

    /// Softness of the wave's leading edge in the mask. The answer fades in
    /// over this depth rather than being cut at a line.
    static let feather: CGFloat = 18

    /// `from` is the button's frame and `answer` the answer's, both in the same
    /// coordinates.
    init(elapsed t: Double, from: CGRect, answer: CGRect, edge: LightEdge) {
        let bounds = answer.insetBy(dx: -edge.outset, dy: -edge.outset)
        let radius = min(edge.radius, bounds.width / 2, bounds.height / 2)
        outline = Path(roundedRect: bounds, cornerRadius: radius, style: .continuous)
        let buttonRadius = min(from.height, from.width) / 2
        button = Path(roundedRect: from, cornerRadius: buttonRadius, style: .continuous)

        // The farthest point of the outline from the button, plus the feather,
        // so the wave has fully passed everything by the end of its travel.
        let corners = [CGPoint(x: bounds.minX, y: bounds.minY), CGPoint(x: bounds.maxX, y: bounds.minY),
                       CGPoint(x: bounds.minX, y: bounds.maxY), CGPoint(x: bounds.maxX, y: bounds.maxY)]
        let farthest = corners.map { p -> CGFloat in
            let dx = max(from.minX - p.x, 0, p.x - from.maxX)
            let dy = max(from.minY - p.y, 0, p.y - from.maxY)
            return hypot(dx, dy)
        }.max() ?? 0
        let full = farthest + Self.feather * 2

        travel = Self.unit(t, LiquidBurst.charge, LiquidBurst.charge + LiquidBurst.travel)
        reach = full * CGFloat(Self.spread(travel))
        front = Path(roundedRect: from.insetBy(dx: -reach, dy: -reach),
                     cornerRadius: buttonRadius + reach, style: .continuous)
        clear = Self.ease(Self.unit(t, LiquidBurst.clearStart, LiquidBurst.total))
    }

    /// Leaves the button quickly and slows as it reaches the far edge: a cubic
    /// ease-out, the shape of light spreading into a space rather than of an
    /// object being moved.
    private static func spread(_ u: Double) -> Double {
        1 - pow(1 - u, 3)
    }

    static func unit(_ t: Double, _ a: Double, _ b: Double) -> Double {
        min(1, max(0, (t - a) / (b - a)))
    }

    static func ease(_ u: Double) -> Double { u * u * (3 - 2 * u) }
}

/// The wave as a mask over the answer: everything the light has reached, with a
/// soft leading edge.
///
/// While the light fades, the whole frame fades in underneath, so the hand-over
/// to showing the answer plainly has no edge to pop.
private struct FrontMask: View {
    let start: Double
    let from: CGRect
    let edge: LightEdge

    var body: some View {
        TimelineView(.animation) { context in
            Canvas { graphics, size in
                let answer = CGRect(origin: .zero, size: size)
                let wave = LightFront(elapsed: context.date.timeIntervalSinceReferenceDate - start,
                                      from: from, answer: answer, edge: edge)
                if wave.reach > 0 {
                    var soft = graphics
                    soft.addFilter(.blur(radius: LightFront.feather / 2))
                    soft.fill(wave.front, with: .color(.white))
                }
                if wave.travel >= 1 || wave.clear > 0 {
                    var whole = graphics
                    whole.opacity = max(LightFront.ease(LightFront.unit(wave.travel, 0.85, 1)), wave.clear)
                    whole.fill(Path(answer), with: .color(.white))
                }
            }
        }
    }
}

// MARK: - The light

/// The colour of the light.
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
    /// The glow of the wave and the edge.
    static func glow(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(red: 0.84, green: 0.91, blue: 1.0) : hex(themed(0x2F67E3))
    }

    /// The line itself, as a ring of colour that turns round the edge.
    static func line(_ scheme: ColorScheme) -> Gradient {
        scheme == .dark
            ? Gradient(colors: [0xFFFFFF, 0xE6DCFF, 0xFFFFFF, 0xD8E8FF, 0xFFFFFF, 0xFFE4EE, 0xFFFFFF, 0xFFEEDC, 0xFFFFFF].map { hex($0) })
            : Gradient(colors: [themed(0x2F67E3), themed(0x6999FD), themed(0x17409B), themed(0x6999FD), themed(0x2F67E3)].map { hex($0) })
    }

    /// The bright highlight that runs once round the edge when it has filled.
    static func sweep(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? .white : hex(themed(0x2F67E3))
    }

    private static func hex(_ value: UInt32) -> Color {
        Color(red: Double((value >> 16) & 0xFF) / 255,
              green: Double((value >> 8) & 0xFF) / 255,
              blue: Double(value & 0xFF) / 255)
    }
}

/// The light drawn over the answer: the button lighting, the wave crossing the
/// answer, the edge lighting where it lands, and the highlight running round.
private struct TransferLight: View {
    let start: Double
    /// The button's frame, in the answer's coordinates.
    let from: CGRect
    let edge: LightEdge

    @Environment(\.colorScheme) private var scheme

    /// Room outside the outline for the light that spills onto the page. The
    /// spill's blur reaches about 40pt past the edge; any less room and it is
    /// cut square at the canvas.
    private static let bleed: CGFloat = 48

    var body: some View {
        // The canvas has to reach the button as well as the answer, since the
        // light starts there — above the answer, for the two sites whose button
        // sits over it.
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
        let wave = LightFront(elapsed: t, from: button, answer: answer, edge: edge)
        let fade = 1 - wave.clear
        guard fade > 0.005 else { return }
        let glow = AILight.glow(scheme)

        // 1. The button lights, and the light drains out of it as the wave
        // leaves.
        let charge = LightFront.ease(LightFront.unit(t, 0, LiquidBurst.charge))
            * (1 - LightFront.ease(LightFront.unit(t, LiquidBurst.charge, LiquidBurst.charge + 0.35)))
        if charge > 0.01 {
            var lit = graphics
            lit.opacity = charge * (dark ? 0.9 : 0.6)
            lit.addFilter(.blur(radius: 7))
            lit.drawLayer { layer in layer.stroke(wave.button, with: .color(glow), lineWidth: 8) }
            var fill = graphics
            fill.opacity = charge * (dark ? 0.35 : 0.2)
            fill.fill(wave.button, with: .color(glow))
        }

        // 2. The wave: a bright band on its leading edge with a wide soft one
        // round it, and a faint wash behind it that fades as it moves on. Kept
        // to the answer's outline, since the light is travelling *into* the
        // answer, with the spill outside it drawn separately below.
        let moving = sin(.pi * min(1, wave.travel * 1.05))
        if wave.reach > 0, moving > 0.01 {
            var band = graphics
            band.clip(to: wave.outline)
            band.opacity = fade * moving

            var wash = band
            wash.opacity *= (dark ? 0.16 : 0.1) * (1 - wave.travel)
            wash.fill(wave.front, with: .color(glow))

            var wide = band
            wide.opacity *= dark ? 0.55 : 0.35
            wide.addFilter(.blur(radius: 22))
            wide.drawLayer { layer in layer.stroke(wave.front, with: .color(glow), lineWidth: 44) }

            var bright = band
            bright.opacity *= dark ? 0.95 : 0.7
            bright.addFilter(.blur(radius: 6))
            bright.drawLayer { layer in layer.stroke(wave.front, with: .color(glow), lineWidth: 8) }
        }

        // 3. The edge lights where the wave has reached it, and stays lit until
        // the light fades.
        var edgeLight = graphics
        if wave.travel < 1 { edgeLight.clip(to: wave.front) }
        edgeLight.opacity = fade

        var spill = edgeLight
        spill.opacity *= dark ? 0.4 : 0.22
        spill.addFilter(.blur(radius: 18))
        spill.drawLayer { layer in layer.stroke(wave.outline, with: .color(glow), lineWidth: 16) }

        var halo = edgeLight
        halo.opacity *= dark ? 0.85 : 0.55
        halo.addFilter(.blur(radius: 6))
        halo.drawLayer { layer in layer.stroke(wave.outline, with: .color(glow), lineWidth: 8) }

        let centre = CGPoint(x: answer.midX, y: answer.midY)
        let turn = Angle.degrees(t / 4.5 * 360)
        var line = edgeLight
        line.opacity *= dark ? 1 : 0.85
        line.stroke(wave.outline,
                    with: .conicGradient(AILight.line(scheme), center: centre, angle: turn),
                    lineWidth: 1.6)

        // 4. Once it has landed, a bright highlight runs once round the edge: a
        // narrow lit arc of a conic gradient, turned, so the light travels round
        // the outline rather than switching on.
        let lap = LightFront.unit(t, LiquidBurst.sweepStart, LiquidBurst.sweepEnd)
        if lap > 0, lap < 1 {
            let head = Angle.degrees(-90 + 360 * LightFront.ease(lap))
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
                layer.stroke(wave.outline, with: .conicGradient(arc, center: centre, angle: head), lineWidth: 6)
            }
            var tip = graphics
            tip.opacity = strength
            tip.stroke(wave.outline, with: .conicGradient(arc, center: centre, angle: head), lineWidth: 1.8)
        }
    }
}
