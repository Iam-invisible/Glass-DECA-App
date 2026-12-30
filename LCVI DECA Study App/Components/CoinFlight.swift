//
//  CoinFlight.swift
//  LCVI DECA Study App
//
//  Coins travel from the session to the real wallet after the full-screen
//  cover closes. Anchor preferences keep both endpoints in one coordinate
//  space; `coinsAwaitingCollection` animates only the displayed balance.
//

import SwiftUI

enum CoinFlight {
    /// At most this many tokens, however many coins were earned. One disc per
    /// coin is literal and unreadable: a thirty-coin session would throw thirty
    /// of them at a 28pt circle. A handful, each carrying a share, reads as
    /// "your coins" without asking anyone to count.
    static let maxTokens = 8
}

// MARK: - Anchor

struct CoinWalletAnchorKey: PreferenceKey {
    static var defaultValue: Anchor<CGRect>?
    static func reduce(value: inout Anchor<CGRect>?, nextValue: () -> Anchor<CGRect>?) {
        value = nextValue() ?? value
    }
}

extension View {
    /// Marks this view as where collected coins land.
    func coinWalletAnchor() -> some View {
        anchorPreference(key: CoinWalletAnchorKey.self, value: .bounds) { $0 }
    }
}

// MARK: - The coin

/// The coin that travels. It crosses white cards on its way to the balance on
/// the blue, so it is the blue coin with a white edge, which shows on both.
struct CoinToken: View {
    var size: CGFloat = 22

    var body: some View {
        CoinFace(size: size)
            .overlay(Circle().strokeBorder(.white, lineWidth: 1.5))
            .shadow(color: Palette.heroTop.opacity(0.25), radius: 3, y: 1)
    }
}

// MARK: - Travel

private struct CoinTravel: ViewModifier, Animatable {
    var t: Double
    let from: CGPoint
    let to: CGPoint
    let spread: CGFloat
    let lift: CGFloat

    var animatableData: Double {
        get { t }
        set { t = newValue }
    }

    func body(content: Content) -> some View {
        // A quadratic bezier through a control point pushed sideways and up.
        // A coin that travels in a straight line reads as a slide; the bend is
        // the whole difference between sliding and being thrown.
        let control = CGPoint(x: (from.x + to.x) / 2 + spread,
                              y: min(from.y, to.y) - lift)
        let u = 1 - t
        let x = u * u * from.x + 2 * u * t * control.x + t * t * to.x
        let y = u * u * from.y + 2 * u * t * control.y + t * t * to.y

        return content
            // Grows out of nothing, then shrinks into the pill rather than
            // arriving at full size, which reads as being absorbed instead of
            // stopping dead on top of it.
            .scaleEffect(scale)
            .opacity(t > 0.9 ? max(0, (1 - t) / 0.1) : 1)
            .position(x: x, y: y)
    }

    private var scale: CGFloat {
        if t < 0.12 { return CGFloat(t / 0.12) }
        return 1 - 0.45 * CGFloat((t - 0.12) / 0.88)
    }
}

private struct FlyingCoin: View {
    let from: CGPoint
    let to: CGPoint
    let spread: CGFloat
    let lift: CGFloat
    let delay: Double
    let duration: Double
    let onLand: () -> Void

    @State private var t: Double = 0

    var body: some View {
        CoinToken()
            .modifier(CoinTravel(t: t, from: from, to: to, spread: spread, lift: lift))
            .onAppear {
                withAnimation(.timingCurve(0.35, 0, 0.2, 1, duration: duration).delay(delay)) {
                    t = 1
                }
                DispatchQueue.main.asyncAfter(deadline: .now() + delay + duration, execute: onLand)
            }
    }
}

// MARK: - The layer

/// Throws `amount` coins from one point to another, reporting the running
/// total as each lands so the balance can climb in step with them.
struct CoinFlightLayer: View {
    let amount: Int
    let from: CGPoint
    let to: CGPoint
    var onLand: (Int) -> Void
    var onFinish: () -> Void

    private var tokenCount: Int { max(1, min(CoinFlight.maxTokens, amount)) }

    /// The share each token carries. The last takes the remainder, so the
    /// figures always add to `amount` however it divides.
    private func share(at index: Int) -> Int {
        let base = amount / tokenCount
        return index == tokenCount - 1 ? amount - base * (tokenCount - 1) : base
    }

    private static let duration: Double = 0.62
    private static let stagger: Double = 0.075

    var body: some View {
        ZStack {
            ForEach(0..<tokenCount, id: \.self) { i in
                FlyingCoin(from: from,
                           to: to,
                           // Fanned by index rather than at random. The arcs
                           // have to differ or the tokens read as one thick
                           // line, and `hashValue` is salted per process
                           // so it cannot be the source of the spread.
                           spread: CGFloat(i - tokenCount / 2) * 34,
                           lift: 70 + CGFloat(i % 3) * 30,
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

// MARK: - Host

/// Watches for coins waiting to be collected and throws them at the wallet.
///
/// Hosted by `RootView` so it draws above the tab bar and can start from the
/// middle of the window rather than from inside whatever screen is showing.
struct CoinCollectHost: View {
    let anchor: Anchor<CGRect>?
    let proxy: GeometryProxy

    @EnvironmentObject private var store: AppStore
    @Environment(\.glassReduceMotion) private var reduceMotion

    /// Latest resolved wallet frame, retained for delayed flight callbacks.
    @State private var walletFrame: CGRect?
    @State private var scheduled = false
    @State private var flight: Flight?

    private struct Flight: Equatable {
        let amount: Int
        let from: CGPoint
        let to: CGPoint
    }

    var body: some View {
        let resolved: CGRect? = anchor.map { proxy[$0] }

        return ZStack {
            if let flight {
                CoinFlightLayer(amount: flight.amount,
                                from: flight.from,
                                to: flight.to,
                                onLand: { delivered in
                                    store.coinsAwaitingCollection = max(0, flight.amount - delivered)
                                },
                                onFinish: {
                                    store.coinsAwaitingCollection = 0
                                    self.flight = nil
                                })
            }
        }
        .allowsHitTesting(false)
        .onAppear {
            walletFrame = resolved
            consider()
        }
        .onChange(of: resolved) { frame in
            walletFrame = frame
            consider()
        }
        .onChange(of: store.coinsAwaitingCollection) { _ in consider() }
        // The trigger that matters: every full-screen flow maintains this, so
        // it reaching zero is the root learning the cover has actually gone.
        .onChange(of: store.fullScreenLayers) { _ in consider() }
    }

    private func consider() {
        guard flight == nil, !scheduled else { return }
        guard store.coinsAwaitingCollection > 0 else { return }

        // A flight started under the cover is a flight nobody sees, which is
        // exactly what the first build of this got wrong.
        guard store.fullScreenLayers == 0 else { return }

        guard !reduceMotion else {
            store.coinsAwaitingCollection = 0
            return
        }

        scheduled = true
        // A beat after the cover goes, so the coins arrive onto a screen that
        // has settled, and so the wallet gets a layout pass to say where it is
        // before this decides there is nowhere to throw them.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.34) {
            scheduled = false
            launch()
        }
    }

    private func launch() {
        let amount = store.coinsAwaitingCollection
        guard flight == nil, amount > 0, store.fullScreenLayers == 0 else { return }

        let screen = CGRect(origin: .zero, size: proxy.size)

        // Skip the flight when its wallet destination is off-screen.
        guard let target = walletFrame, screen.intersects(target) else {
            store.coinsAwaitingCollection = 0
            return
        }

        flight = Flight(amount: amount,
                        from: CGPoint(x: screen.midX,
                                      y: screen.midY + screen.height * 0.10),
                        to: CGPoint(x: target.midX, y: target.midY))
    }
}
