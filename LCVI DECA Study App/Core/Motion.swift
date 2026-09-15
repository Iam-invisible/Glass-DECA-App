//
//  Motion.swift
//  LCVI DECA Study App
//
//  Shared animation curves plus Reduce Motion helpers.
//

import SwiftUI

enum Motion {
    // Damping came down across the board — 0.78 → 0.64, 0.85 → 0.72, 0.6 →
    // 0.52 — so everything settles with a visible overshoot instead of easing
    // flat into place. A spring at 0.8+ is technically a spring and reads as a
    // fade; under about 0.7 the eye actually sees the thing arrive.
    //
    // The floor is 0.5. Below that a second bounce becomes visible and the UI
    // starts to wobble rather than land, which is a different and worse thing.
    static let snappy = Animation.spring(response: 0.34, dampingFraction: 0.64)
    static let gentle = Animation.spring(response: 0.5, dampingFraction: 0.72)
    static let bouncy = Animation.spring(response: 0.42, dampingFraction: 0.52)
    static let quick  = Animation.easeOut(duration: 0.18)
    static let reveal = Animation.spring(response: 0.45, dampingFraction: 0.68)

    /// The bubbliest one, for a single element landing: a tab glyph taking the
    /// selection, a badge arriving, a count bumping. Short and loose, so it
    /// overshoots hard and settles immediately.
    ///
    /// Not for anything that moves a whole screen — at this damping a
    /// full-width panel reads as unstable rather than lively.
    static let pop = Animation.spring(response: 0.3, dampingFraction: 0.5)

    /// **Below the 0.5 floor, on purpose, and only for small single elements.**
    ///
    /// The floor above is real: at this damping a second bounce is visible, and
    /// on anything with area that reads as the UI wobbling rather than landing.
    /// On a 34pt disc or a glyph it reads as the thing being pleased with
    /// itself, which is the whole point — a letter disc taking a selection, a
    /// mark confirming a tap.
    ///
    /// The rule is **area, not importance**: if it is wider than about a
    /// thumb, use `pop`. Nothing that moves a card, a row or a screen may use
    /// this.
    static let bubble = Animation.spring(response: 0.32, dampingFraction: 0.46)

    /// Tab changes. Still the most damped of the set, and deliberately so: this
    /// fires dozens of times a session and moves an entire screen, which is
    /// exactly the case where overshoot reads as cheap. It came down 0.88 →
    /// 0.8 to stay in the same family as the rest, and no further.
    static let page = Animation.spring(response: 0.38, dampingFraction: 0.8)

    /// Returns `nil` (i.e. no animation) when Reduce Motion is on.
    static func respecting(_ reduceMotion: Bool, _ animation: Animation) -> Animation? {
        reduceMotion ? nil : animation
    }
}

/// Fades + slides content in with a stagger index, honouring Reduce Motion.
struct AppearTransition: ViewModifier {
    let index: Int
    var distance: CGFloat = 14
    /// An authored delay in seconds. When set it replaces the index stagger —
    /// this is what turns a list entrance into a story beat.
    var delay: Double? = nil
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shown = false

    func body(content: Content) -> some View {
        content
            .opacity(shown ? 1 : 0)
            .offset(y: shown || reduceMotion ? 0 : distance)
            // A breath of scale under the rise reads as settling *forward*
            // into the light rather than sliding on a flat plane. 0.985 → 0.94
            // so the scale is actually visible: at a point and a half it was
            // arithmetic nobody could see, and the rise was doing all the work.
            .scaleEffect(shown || reduceMotion ? 1 : 0.94)
            .onAppear {
                guard !shown else { return }
                if reduceMotion {
                    shown = true
                } else {
                    // `reveal` rather than `gentle`, and the stagger opened out
                    // 55ms → 65ms. A looser spring needs a little more space
                    // between neighbours or the overshoots overlap and the
                    // list arrives as one shudder instead of a run of pops.
                    withAnimation(Motion.reveal.delay(delay ?? Double(index) * 0.065)) {
                        shown = true
                    }
                }
            }
    }
}

extension View {
    /// Gentle staggered entrance used by dashboard/section cards.
    func appearIn(_ index: Int, distance: CGFloat = 14) -> some View {
        modifier(AppearTransition(index: index, distance: distance))
    }

    /// A story beat: appears after an authored number of seconds, with a
    /// slightly longer rise than a list stagger. For choreographed scenes —
    /// onboarding chapters — where the timing is the point.
    func appearBeat(_ seconds: Double, distance: CGFloat = 18) -> some View {
        modifier(AppearTransition(index: 0, distance: distance, delay: seconds))
    }

    /// A band of light crossing the view over and over, for work that is
    /// running with no progress to report.
    ///
    /// A spinner says "busy". This says "busy *on this*", because the light
    /// travels across the thing being worked on — which is the whole reason it
    /// exists on a local model's answer, where the wait is long enough that a
    /// student starts wondering whether they actually tapped anything.
    func shimmering(_ active: Bool,
                    period: Double = 1.5,
                    pause: Double = 0.55) -> some View {
        modifier(Shimmer(active: active, period: period, pause: pause))
    }
}

/// A repeating shine, masked to whatever it is applied to.
///
/// The band is masked by the content rather than drawn over it, so it lights
/// the glyphs themselves and never washes the space between them. That mask is
/// also what keeps the sweep from parking beside the view as a stray rectangle
/// once it travels past the edge (§8.14) — no outer `clipped()` is needed, and
/// adding one would silently crop any caller whose content overflows on
/// purpose.
struct Shimmer: ViewModifier {
    let active: Bool
    let period: Double
    /// Dead time between passes. Without it the band is continuous, which
    /// reads as a loading skeleton — a thing that is missing — rather than as
    /// attention moving across a thing that is present.
    let pause: Double

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var phase: CGFloat = -1

    func body(content: Content) -> some View {
        content.overlay {
            if active && !reduceMotion {
                GeometryReader { geo in
                    LinearGradient(colors: [.clear,
                                            .white.opacity(0.75),
                                            .clear],
                                   startPoint: .leading, endPoint: .trailing)
                        .frame(width: geo.size.width * 0.45)
                        .offset(x: phase * geo.size.width)
                        .blur(radius: 3)
                }
                // The mask goes on the full-size container, never on the band:
                // masking a view already narrowed by `.frame` makes the mask
                // lay itself out inside that narrow box.
                .mask(content)
                .allowsHitTesting(false)
                .task(id: active) {
                    while !Task.isCancelled {
                        phase = -1
                        withAnimation(.easeInOut(duration: period)) { phase = 1.1 }
                        try? await Task.sleep(nanoseconds:
                            UInt64((period + pause) * 1_000_000_000))
                    }
                }
            }
        }
    }
}

/// A number that animates from its previous value to the new one.
struct CountingNumber: View, Animatable {
    var value: Double
    var format: (Double) -> String
    var font: Font
    var color: Color

    init(value: Double,
         font: Font = .numeric(34),
         color: Color = Palette.textPrimary,
         format: @escaping (Double) -> String = { String(Int($0.rounded())) }) {
        self.value = value
        self.font = font
        self.color = color
        self.format = format
    }

    var animatableData: Double {
        get { value }
        set { value = newValue }
    }

    var body: some View {
        Text(format(value))
            .font(font)
            .foregroundStyle(color)
            .monospacedDigit()
    }
}

// MARK: - Page transition

/// One frame of the tab-change motion: the page tips and recedes in depth
/// while it travels sideways.
struct PageShift: ViewModifier {
    var offset: CGFloat
    var scale: CGFloat
    var angle: Double
    var opacity: Double

    func body(content: Content) -> some View {
        content
            .scaleEffect(scale)
            .rotation3DEffect(.degrees(angle),
                              axis: (x: 0, y: 1, z: 0),
                              anchor: .center,
                              perspective: 0.55)
            .offset(x: offset)
            .opacity(opacity)
    }
}

extension AnyTransition {
    /// A directional depth-card swap.
    ///
    /// The incoming page swings in from the side you're travelling toward while
    /// the outgoing one recedes the opposite way, so moving right along the tab
    /// bar always moves the content left. That spatial consistency is what makes
    /// it read as navigation rather than decoration.
    ///
    /// - Parameter direction: `1` when moving to a tab on the right, `-1` left.
    static func page(direction: CGFloat) -> AnyTransition {
        let travel: CGFloat = 68
        let tip: Double = 12

        return .asymmetric(
            insertion: .modifier(
                active: PageShift(offset: travel * direction,
                                  scale: 0.93,
                                  angle: -tip * Double(direction),
                                  opacity: 0),
                identity: PageShift(offset: 0, scale: 1, angle: 0, opacity: 1)
            ),
            removal: .modifier(
                active: PageShift(offset: -travel * direction,
                                  scale: 0.93,
                                  angle: tip * Double(direction),
                                  opacity: 0),
                identity: PageShift(offset: 0, scale: 1, angle: 0, opacity: 1)
            )
        )
    }
}


// MARK: - Bloom

/// A ring that expands out of a view and fades.
///
/// A confirmation you feel rather than read. It is drawn in an overlay and
/// never takes a touch, so it can sit over a live control; it animates once on
/// appear and is expected to be mounted by a state change rather than driven by
/// a binding.
///
/// It **strokes** rather than fills: a filled bloom over a coloured row dims
/// the row for the length of the animation, and the thing being confirmed is
/// exactly what a student is looking at.
struct BloomRing: View {
    var color: Color
    /// The ring's resting diameter — usually the thing it blooms out of.
    var size: CGFloat = 34
    var lineWidth: CGFloat = 2
    /// How far past `size` it travels.
    var reach: CGFloat = 2.4
    var duration: Double = 0.55

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var out = false

    var body: some View {
        Circle()
            .strokeBorder(color, lineWidth: lineWidth)
            .frame(width: size, height: size)
            // The stroke thins as it grows, which is what stops a 2pt ring
            // reading as a hoop that got bigger rather than as energy leaving.
            .scaleEffect(out ? reach : 0.9)
            .opacity(out ? 0 : 0.9)
            .onAppear {
                guard !reduceMotion else { return }
                withAnimation(.easeOut(duration: duration)) { out = true }
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}
