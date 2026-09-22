//
//  ClusterPlate.swift
//  LCVI DECA Study App
//
//  Rotating metal bezel with a fixed centre field that keeps its glyph readable.
//

import SwiftUI

/// Cluster badge used by `FocusCard` and `CompetitionStrip`.
struct ClusterPlate: View {
    var systemImage: String
    var tone: MetalTone = .steel
    var size: CGFloat = 48
    /// Drawn on the fixed field, not on the metal. See `field` below.
    var glyphColor: Color = Palette.textPrimary

    @Environment(\.glassReduceMotion) private var reduceMotion
    @State private var turning = false

    /// Centre-field diameter as a fraction of the plate.
    private var fieldSpan: CGFloat { 0.70 }

    var body: some View {
        ZStack {
            Circle()
                .fill(AngularGradient(gradient: tone.ramp, center: .center))
                .rotationEffect(.degrees(turning ? 360 : 0))
                .animation(reduceMotion ? nil
                           : .linear(duration: 14).repeatForever(autoreverses: false),
                           value: turning)

            // Raised edge lit from the app's shared top-right light source.
            Circle()
                .strokeBorder(
                    LinearGradient(colors: [.white.opacity(0.8), .clear, .black.opacity(0.4)],
                                   startPoint: .topTrailing, endPoint: .bottomLeading),
                    lineWidth: max(1, size * 0.045))

            field

            Image(systemName: systemImage)
                .font(.system(size: size * 0.36, weight: .semibold))
                .foregroundStyle(glyphColor)
        }
        .frame(width: size, height: size)
        .clipShape(Circle())
        .shadow(color: Palette.shadow.opacity(0.35), radius: size * 0.12, y: size * 0.05)
        .onAppear { turning = true }
        .accessibilityHidden(true)
    }

    /// A fixed face keeps the glyph readable while the metal bezel rotates.
    /// Its inset edge follows the shared top-right light source.
    private var field: some View {
        Circle()
            .fill(Palette.canvas)
            .overlay {
                Circle()
                    .strokeBorder(
                        LinearGradient(colors: [.black.opacity(0.45), .clear, .white.opacity(0.3)],
                                       startPoint: .topTrailing, endPoint: .bottomLeading),
                        lineWidth: max(0.75, size * 0.03))
            }
            .frame(width: size * fieldSpan, height: size * fieldSpan)
    }
}
