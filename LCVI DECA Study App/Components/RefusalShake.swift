//
//  RefusalShake.swift
//  LCVI DECA Study App
//
//  The shake the Shop gives a price a student cannot pay yet.
//

import SwiftUI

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
