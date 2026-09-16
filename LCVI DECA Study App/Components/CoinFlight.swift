//
//  CoinFlight.swift
//  LCVI DECA Study App
//
//  Coins leaving the thing that earned them and landing in the wallet.
//
//  **It flies to a pill on the summary, not to Study's pill, and that is a
//  decision rather than a shortcut.** A practice session is a
//  `fullScreenCover`, and a cover draws above anything the root can (§8.4) —
//  so a flight aimed at Study's `CreditsPill` would have to publish that
//  pill's frame up to the root, host a layer above the cover the way
//  `CelebrationLayer` does, and keep the cover alive until the coins landed.
//  All of that is buildable. None of it fixes the part that actually breaks:
//  Study's pill lives inside a `ScrollView`, so a student who has scrolled
//  down is shown coins flying to a point off the top of the screen, and the
//  pill is not on the other panes at all. A destination that is sometimes
//  nowhere is worse than one that is always somewhere, so the summary carries
//  its own wallet and the coins land in that. It holds the real balance, so
//  when the cover dismisses Study's pill already reads the same number.
//
//  Two things here are the usual traps rather than choices. The travel
//  modifier conforms to `Animatable` because a modifier's `body` is only
//  re-evaluated per frame when it does (§8.10) — without it a token jumps from
//  one end to the other in a single frame. And the anchors and the overlay
//  resolve in the same named coordinate space (§8.19), because a flight
//  measured in one space and drawn in another lands somewhere plausible and
//  wrong, which is the hardest kind of wrong to see.
//

import SwiftUI

enum CoinFlight {
    /// The space the anchors and the tokens both resolve in. The host has to
    /// declare it — see `SessionSummaryView`.
    static let space = "coin-flight"

    /// At most this many tokens, however many coins were earned. One disc per
    /// coin is literal and unreadable: a thirty-coin session would throw thirty
    /// of them at a 28pt circle. A handful, each carrying a share, reads as
    /// "your coins" without asking anyone to count.
    static let maxTokens = 8
}

// MARK: - Anchors

enum CoinFlightRole: Hashable {
    /// Where the coins come from — the thing that says what was earned.
    case source
    /// The wallet they land in.
    case target
}

private struct CoinFlightKey: PreferenceKey {
    static var defaultValue: [CoinFlightRole: CGRect] = [:]
    static func reduce(value: inout [CoinFlightRole: CGRect],
                       nextValue: () -> [CoinFlightRole: CGRect]) {
        value.merge(nextValue()) { _, new in new }
    }
}

extension View {
    /// Publishes this view's frame as one end of a coin flight.
    ///
    /// A background probe rather than a wrapping `GeometryReader`, which as a
    /// root expands to fill and would resize whatever it was measuring.
    func coinFlightAnchor(_ role: CoinFlightRole) -> some View {
        background(
            GeometryReader { geo in
                Color.clear.preference(key: CoinFlightKey.self,
                                       value: [role: geo.frame(in: .named(CoinFlight.space))])
            }
        )
    }

    func onCoinFlightAnchors(_ handler: @escaping ([CoinFlightRole: CGRect]) -> Void) -> some View {
        onPreferenceChange(CoinFlightKey.self, perform: handler)
    }
}

// MARK: - The coin

/// Drawn to match the filled disc the pill already carries, so the thing that
/// lands is recognisably the thing that was there all along.
struct CoinToken: View {
    var size: CGFloat = 20

    var body: some View {
        Circle()
            .fill(Palette.textPrimary)
            .overlay(
                Circle().strokeBorder(
                    LinearGradient(colors: [.white.opacity(0.55), .clear],
                                   startPoint: .topTrailing,
                                   endPoint: .bottomLeading),
                    lineWidth: max(1, size * 0.08))
            )
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }
}

// MARK: - Travel

private struct CoinTravel: ViewModifier, Animatable {
    var t: Double
    let from: CGPoint
    let to: CGPoint
    let lift: CGFloat

    var animatableData: Double {
        get { t }
        set { t = newValue }
    }

    func body(content: Content) -> some View {
        // A quadratic bezier through a control point lifted above the higher of
        // the two ends. A coin that travels in a straight line reads as a slide;
        // the lift is the whole difference between sliding and being thrown.
        let control = CGPoint(x: (from.x + to.x) / 2,
                              y: min(from.y, to.y) - lift)
        let u = 1 - t
        let x = u * u * from.x + 2 * u * t * control.x + t * t * to.x
        let y = u * u * from.y + 2 * u * t * control.y + t * t * to.y

        return content
            // Shrinks into the pill rather than arriving at full size, which
            // reads as being absorbed instead of stopping dead on top of it.
            .scaleEffect(1 - 0.4 * t)
            .opacity(t > 0.9 ? max(0, (1 - t) / 0.1) : 1)
            .position(x: x, y: y)
    }
}

private struct FlyingCoin: View {
    let from: CGPoint
    let to: CGPoint
    let lift: CGFloat
    let delay: Double
    let duration: Double
    let onLand: () -> Void

    @State private var t: Double = 0

    var body: some View {
        CoinToken()
            .modifier(CoinTravel(t: t, from: from, to: to, lift: lift))
            .onAppear {
                withAnimation(.timingCurve(0.4, 0, 0.2, 1, duration: duration).delay(delay)) {
                    t = 1
                }
                DispatchQueue.main.asyncAfter(deadline: .now() + delay + duration, execute: onLand)
            }
    }
}

// MARK: - The layer

/// Throws `amount` coins from one anchor to the other, reporting each landing
/// so the balance can count up in step with them.
struct CoinFlightLayer: View {
    let amount: Int
    let from: CGRect
    let to: CGRect
    /// The running total delivered so far, called once per token.
    var onLand: (Int) -> Void
    var onFinish: () -> Void

    private var tokenCount: Int { max(1, min(CoinFlight.maxTokens, amount)) }

    /// The share each token carries. The last one takes the remainder, so the
    /// figures always add up to `amount` no matter how it divides.
    private func share(at index: Int) -> Int {
        let base = amount / tokenCount
        return index == tokenCount - 1 ? amount - base * (tokenCount - 1) : base
    }

    private static let duration: Double = 0.52
    private static let stagger: Double = 0.07

    var body: some View {
        ZStack {
            ForEach(0..<tokenCount, id: \.self) { i in
                FlyingCoin(from: CGPoint(x: from.midX, y: from.midY),
                           to: CGPoint(x: to.midX, y: to.midY),
                           // Varied by index rather than at random: the arcs
                           // have to differ or the tokens read as one thick
                           // line, and `hashValue` is salted per process
                           // (§8.35) so it cannot be the source of the spread.
                           lift: 46 + CGFloat(i % 3) * 26,
                           delay: Double(i) * Self.stagger,
                           duration: Self.duration) {
                    Haptics.impact(.light, intensity: 0.55)
                    onLand(cumulative(through: i))
                    if i == tokenCount - 1 { onFinish() }
                }
            }
        }
        .allowsHitTesting(false)
    }

    private func cumulative(through index: Int) -> Int {
        (0...index).reduce(0) { $0 + share(at: $1) }
    }
}
