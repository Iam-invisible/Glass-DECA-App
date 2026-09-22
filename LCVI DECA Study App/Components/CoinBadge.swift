//
//  CoinBadge.swift
//  LCVI DECA Study App
//
//  The coin balance, pinned to the top-right of every screen that can earn
//  coins, plus the refusal shake the shop uses when you cannot afford
//  something.
//

import SwiftUI

// MARK: - Badge

/// Floating coin balance for screens where the balance must remain visible.
struct CoinBadge: View {
    let coins: Int
    @Environment(\.glassReduceMotion) private var reduceMotion
    @State private var bumped = false

    var body: some View {
        HStack(spacing: 6) {
            // Was `circle.hexagongrid.fill` in `emphasis`. This badge has no
            // call sites (the balance lives in Study's `BrandRow`) but
            // leaving it drawing a different coin from the rest of the app is a
            // trap for whoever switches it back on.
            CoinFace(size: 16)
            // CountingNumber animates the digits rather than swapping them, so
            // earning reads as a tick upward instead of a jump. It carries its
            // own font and colour. It is a view, not a Text.
            CountingNumber(value: Double(coins),
                           font: .numeric(14, weight: .semibold),
                           color: Palette.textPrimary)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(
            Capsule(style: .continuous)
                .fill(Palette.card)
                .shadow(color: Palette.shadow.opacity(0.10), radius: 14, y: 5)
        )
        .scaleEffect(bumped && !reduceMotion ? 1.12 : 1)
        .onChange(of: coins) { _ in
            guard !reduceMotion else { return }
            withAnimation(Motion.bouncy) { bumped = true }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.18) {
                withAnimation(Motion.gentle) { bumped = false }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(coins) coins")
    }
}

// MARK: - Refusal shake

/// Damped refusal shake implemented as an animatable geometry effect.
struct RefusalShake: GeometryEffect {
    /// 0 → 1 across the whole shake.
    var progress: CGFloat
    var amplitude: CGFloat = 11
    var oscillations: CGFloat = 3
    var decay: CGFloat = 4.2

    var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }

    func effectValue(size: CGSize) -> ProjectionTransform {
        guard progress > 0, progress < 1 else { return ProjectionTransform(.identity) }
        let dx = amplitude
            * exp(-decay * progress)
            * sin(progress * oscillations * 2 * .pi)
        return ProjectionTransform(CGAffineTransform(translationX: dx, y: 0))
    }
}
