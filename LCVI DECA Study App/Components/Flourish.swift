//
//  Flourish.swift
//  LCVI DECA Study App
//
//  Small pieces of motion shared across the app: cards dealt off a pile, a
//  bump when something is picked, bars that fill, and the flame. All of them
//  stand still under Reduce Motion.
//

import Combine
import SwiftUI

// MARK: - Dealing cards

/// Where a card is while one takes the place of another.
enum Deal: Equatable {
    case rest
    /// Thrown to the side: -1 to the left, 1 to the right.
    case aside(CGFloat)
    /// Under the card in front, where the edges of the pile are drawn.
    case inPile
}

/// Swaps what a card shows while it is out of sight, so the page has one card
/// on it throughout and nothing is laid out twice.
@MainActor
final class CardDealer: ObservableObject {
    enum Phase { case rest, leaving, arriving }

    @Published private(set) var deal: Deal = .rest
    @Published private(set) var phase: Phase = .rest
    /// Changes with every card. The views take it as their identity, because
    /// one that is moved while still being thrown carries the rest of the
    /// throw over to where it is put, and the new card came in from the side.
    @Published private(set) var card = 0
    /// True from the first movement until the new card starts to arrive.
    var isSwapping: Bool { phase != .rest }

    private var pending: (() -> Void)?
    private var run = 0

    /// Forward throws the card to the left and brings the next up from the
    /// pile. Back puts it in the pile and brings the last one in again.
    func turn(forward: Bool, animated: Bool, change: @escaping () -> Void) {
        let (leaving, arriving): (Deal, Deal) = forward ? (.aside(-1), .inPile) : (.inPile, .aside(-1))
        swap(leaving: leaving, arriving: arriving, animated: animated, change: change)
    }

    /// Throws the card the way it was swiped.
    func toss(_ side: CGFloat, change: @escaping () -> Void) {
        swap(leaving: .aside(side), arriving: .inPile, animated: true, change: change)
    }

    private func swap(leaving: Deal, arriving: Deal, animated: Bool, change: @escaping () -> Void) {
        // A tap that lands during a turn completes that turn first, so quick
        // taps through an exam are all counted.
        flush()
        run += 1
        let this = run

        guard animated else {
            still { deal = .rest; phase = .rest }
            change()
            return
        }

        pending = change
        withAnimation(.easeIn(duration: 0.13)) {
            phase = .leaving
            deal = leaving
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.13) {
            guard this == self.run else { return }
            self.still {
                self.card += 1
                self.phase = .arriving
                self.deal = arriving
            }
            self.flush()
            // The new card has to be drawn in the pile before it moves, or
            // SwiftUI keeps only the end value (§8.74).
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.03) {
                guard this == self.run else { return }
                withAnimation(Motion.gentle) {
                    self.phase = .rest
                    self.deal = .rest
                }
            }
        }
    }

    private func flush() {
        let change = pending
        pending = nil
        change?()
    }

    private func still(_ change: () -> Void) {
        var transaction = Transaction()
        transaction.disablesAnimations = true
        withTransaction(transaction, change)
    }
}

/// The card itself: thrown aside with a tilt, or rising out of the pile.
private struct DealtCard: ViewModifier {
    @ObservedObject var dealer: CardDealer

    func body(content: Content) -> some View {
        let deal = dealer.deal
        content
            // The words and colours change out of sight, so they never fade
            // from one question to the next.
            .transaction { if dealer.isSwapping { $0.animation = nil } }
            .scaleEffect(deal == .inPile ? 0.94 : 1, anchor: .top)
            .rotationEffect(.degrees(side * 5), anchor: .bottom)
            .offset(x: side * 190, y: deal == .inPile ? -12 : 0)
            .opacity(deal == .rest ? 1 : 0)
            .id(dealer.card)
    }

    private var side: CGFloat {
        if case .aside(let side) = dealer.deal { return side }
        return 0
    }
}

/// A row that goes with a card: it fades as the card leaves, and the rows come
/// back one after another once the new card is landing.
private struct DealtRow: ViewModifier {
    @ObservedObject var dealer: CardDealer
    let index: Int

    func body(content: Content) -> some View {
        let phase = dealer.phase
        content
            .transaction { if phase != .rest { $0.animation = nil } }
            .opacity(phase == .rest ? 1 : 0)
            .offset(y: phase == .arriving ? 14 : 0)
            .animation(phase == .rest ? Motion.reveal.delay(0.05 + Double(index) * 0.04)
                       : phase == .leaving ? .easeIn(duration: 0.1) : nil,
                       value: phase)
            .id(dealer.card)
    }
}

extension View {
    func dealt(by dealer: CardDealer) -> some View { modifier(DealtCard(dealer: dealer)) }
    func dealtRow(_ index: Int, by dealer: CardDealer) -> some View {
        modifier(DealtRow(dealer: dealer, index: index))
    }
}

// MARK: - A bump

/// One small bounce when a value changes, for a glyph or a chip.
private struct Bump<Value: Equatable>: ViewModifier {
    let value: Value
    let peak: CGFloat
    let widePeak: CGFloat
    let when: (_ old: Value, _ new: Value) -> Bool
    @Environment(\.glassReduceMotion) private var reduceMotion
    /// 0 at rest, 1 at the top of the bounce.
    @State private var lift: CGFloat = 0

    func body(content: Content) -> some View {
        content
            .scaleEffect(x: 1 + (widePeak - 1) * lift, y: 1 + (peak - 1) * lift)
            .onChange(of: value) { [value] new in
                guard !reduceMotion, when(value, new) else { return }
                withAnimation(.easeOut(duration: 0.1)) { lift = 1 }
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                    withAnimation(Motion.bubble) { lift = 0 }
                }
            }
    }
}

/// Springs into place a moment after it appears.
private struct PopIn: ViewModifier {
    let delay: Double
    @Environment(\.glassReduceMotion) private var reduceMotion
    @State private var shown = false

    func body(content: Content) -> some View {
        content
            .scaleEffect(shown || reduceMotion ? 1 : 0.5)
            .opacity(shown || reduceMotion ? 1 : 0)
            .onceLaidOut { withAnimation(Motion.pop.delay(delay)) { shown = true } }
    }
}

extension View {
    /// Runs one turn after the view appears. An entrance started in `onAppear`
    /// itself shares an update with the page's first layout and animates that
    /// too, so bars and words slid in from wherever they were first placed.
    func onceLaidOut(_ action: @escaping () -> Void) -> some View {
        onAppear { DispatchQueue.main.async(execute: action) }
    }

    /// Bounces once whenever `value` changes and `when` allows it. Keep `peak`
    /// near 1 on anything wider than a chip, or give a long thing its own
    /// `widePeak` so it grows up rather than along.
    func bump<Value: Equatable>(on value: Value, peak: CGFloat = 1.25, widePeak: CGFloat? = nil,
                                when: @escaping (_ old: Value, _ new: Value) -> Bool = { _, _ in true }) -> some View {
        modifier(Bump(value: value, peak: peak, widePeak: widePeak ?? peak, when: when))
    }

    func popIn(delay: Double = 0) -> some View { modifier(PopIn(delay: delay)) }
}

// MARK: - Bars

/// A bar that fills from the left as it comes on screen.
struct FillBar: View {
    /// 0...1.
    let value: Double
    let lit: Color
    var delay: Double = 0
    @Environment(\.glassReduceMotion) private var reduceMotion
    @State private var shown = false

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(Palette.cardSunken)
                Capsule().fill(lit)
                    .frame(width: shown || reduceMotion ? max(geo.size.height, geo.size.width * min(1, max(0, value))) : geo.size.height)
                    .opacity(value > 0 ? 1 : 0)
            }
        }
        .onceLaidOut { withAnimation(.easeOut(duration: 0.7).delay(delay)) { shown = true } }
    }
}

// MARK: - The flame

/// The streak's flame. Its foot stays planted while the tip leans a little to
/// each side and the height rises and falls, on two loops that never line up,
/// so it reads as burning. Upright and still with no streak.
struct LivingFlame: View {
    let isLit: Bool
    var size: CGFloat = 13
    @Environment(\.glassReduceMotion) private var reduceMotion
    @State private var burning = false

    var body: some View {
        let moves = isLit && !reduceMotion
        let on = burning && moves
        let lean: CGFloat = on ? 0.07 : moves ? -0.07 : 0
        FlameMark(size: size)
            .transformEffect(CGAffineTransform(a: 1, b: 0, c: -lean, d: 1, tx: lean * size * 1.21, ty: 0))
            .animation(on ? .easeInOut(duration: 1.3).repeatForever(autoreverses: true) : .default, value: on)
            .scaleEffect(y: on ? 1.07 : 0.97, anchor: .bottom)
            .animation(on ? .easeInOut(duration: 0.9).repeatForever(autoreverses: true) : .default, value: on)
            // Started once the page has settled, so the loop cannot pick up
            // the chip's own move into place.
            .onAppear { DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { burning = true } }
            .onDisappear { burning = false }
            .decorative()
    }
}
