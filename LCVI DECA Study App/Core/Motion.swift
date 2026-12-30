//
//  Motion.swift
//  LCVI DECA Study App
//
//  Shared animation curves plus Reduce Motion helpers.
//

import SwiftUI

enum Motion {
    // Shared springs with visible but controlled overshoot.
    static let snappy = Animation.spring(response: 0.34, dampingFraction: 0.64)
    static let gentle = Animation.spring(response: 0.5, dampingFraction: 0.72)
    static let bouncy = Animation.spring(response: 0.42, dampingFraction: 0.52)
    static let quick  = Animation.easeOut(duration: 0.18)
    static let reveal = Animation.spring(response: 0.45, dampingFraction: 0.68)

    /// Strong overshoot for one small element. Do not use on panels or screens.
    static let pop = Animation.spring(response: 0.3, dampingFraction: 0.5)

    /// Extra bounce for a glyph or small disc. Use `pop` for anything larger.
    static let bubble = Animation.spring(response: 0.32, dampingFraction: 0.46)

    /// More damping for full-screen tab changes.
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
    /// Optional delay that replaces the index-based stagger.
    var delay: Double? = nil
    @Environment(\.glassReduceMotion) private var reduceMotion
    @State private var shown = false

    func body(content: Content) -> some View {
        content
            .opacity(shown ? 1 : 0)
            .offset(y: shown || reduceMotion ? 0 : distance)
            // A small scale change keeps the entrance from looking like a flat slide.
            .scaleEffect(shown || reduceMotion ? 1 : 0.94)
            .onAppear {
                guard !shown else { return }
                if reduceMotion {
                    shown = true
                } else {
                    // One turn later, so the page's first layout is not
                    // animated with it. Adjacent reveals are spaced so their
                    // overshoots do not overlap.
                    DispatchQueue.main.async {
                        withAnimation(Motion.reveal.delay(delay ?? Double(index) * 0.065)) {
                            shown = true
                        }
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

    /// Choreographed entrance after an explicit delay.
    func appearBeat(_ seconds: Double, distance: CGFloat = 18) -> some View {
        modifier(AppearTransition(index: 0, distance: distance, delay: seconds))
    }

    /// Repeating highlight for work with no measurable progress.
    func shimmering(_ active: Bool,
                    period: Double = 1.5,
                    pause: Double = 0.55) -> some View {
        modifier(Shimmer(active: active, period: period, pause: pause))
    }
}

/// Repeating shine masked to the content it highlights.
struct Shimmer: ViewModifier {
    let active: Bool
    let period: Double
    /// Pause between passes so the effect does not resemble a loading skeleton.
    let pause: Double

    @Environment(\.glassReduceMotion) private var reduceMotion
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
                        // The reset has to reach the screen before the pass
                        // starts. Set in the same update as the move, SwiftUI
                        // keeps only the end value, so every pass after the
                        // first animated 1.1 to 1.1 and the band sat parked
                        // off the edge (§8.74).
                        var reset = Transaction()
                        reset.disablesAnimations = true
                        withTransaction(reset) { phase = -1 }
                        try? await Task.sleep(nanoseconds: 32_000_000)
                        guard !Task.isCancelled else { return }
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
    /// Moves adjacent tabs in the same direction as the tab selection.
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

/// One-shot confirmation ring that expands and fades without blocking touches.
struct BloomRing: View {
    var color: Color
    /// The ring's resting diameter, usually the thing it blooms out of.
    var size: CGFloat = 34
    var lineWidth: CGFloat = 2
    /// How far past `size` it travels.
    var reach: CGFloat = 2.4
    var duration: Double = 0.55

    @Environment(\.glassReduceMotion) private var reduceMotion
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
