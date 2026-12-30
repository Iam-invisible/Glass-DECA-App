//
//  CobaltKit.swift
//  LCVI DECA Study App
//
//  Shared pieces of the simple screens: the card a question is asked on, the
//  row of progress ticks, and a round button. Study's own card is TodayCard.
//

import SwiftUI

/// A question on cobalt, the one lit card on its screen. White reads 4.91 or
/// better on every stop of the gradient.
struct StemCard<Content: View>: View {
    @ViewBuilder var content: () -> Content

    var body: some View {
        content()
            .fixedSize(horizontal: false, vertical: true)
            .cobaltCard()
            .accessibilityAddTraits(.isHeader)
    }
}

extension View {
    /// The one lit card on a screen.
    func cobaltCard() -> some View {
        frame(maxWidth: .infinity, alignment: .leading)
            .padding(24)
            .background(RoundedRectangle(cornerRadius: Metrics.cardRadius, style: .continuous)
                .fill(Palette.heroGradient))
    }
}

/// Progress as a row of ticks, lit from the left. `count` gives one tick per
/// card where there are cards to count; otherwise the width decides.
struct TickRow: View, Animatable {
    /// 0...1.
    var progress: Double
    var count: Int? = nil
    var lit: Color = Palette.accent
    var unlit: Color = Palette.strokeStrong

    var animatableData: Double {
        get { progress }
        set { progress = newValue }
    }

    var body: some View {
        Canvas { context, size in
            let total = max(2, count ?? Int(size.width / 7))
            let width: CGFloat = 3
            let step = (size.width - width) / CGFloat(total - 1)
            let on = Int((min(1, max(0, progress)) * Double(total)).rounded())
            for i in 0..<total {
                let bar = CGRect(x: CGFloat(i) * step, y: 0, width: width, height: size.height)
                context.fill(Path(roundedRect: bar, cornerRadius: width / 2),
                             with: .color(i < on ? lit : unlit))
            }
        }
        .frame(height: 14)
    }
}

/// A round button with one symbol, for the corners of a screen.
struct RoundButton: View {
    let symbol: String
    let label: String
    var ink: Color = Palette.textPrimary
    var fill: Color = Palette.cardRaised
    let action: () -> Void

    var body: some View {
        Button {
            Haptics.tap()
            action()
        } label: {
            Image(systemName: symbol)
                .font(.system(size: 16, weight: .medium))
                .foregroundStyle(ink)
                .frame(width: 44, height: 44)
                .background(Circle().fill(fill))
                .hitTarget()
        }
        .buttonStyle(PressableButtonStyle(scale: 0.92, haptic: false))
        .accessibilityLabel(label)
    }
}

/// The main button on cobalt. White in both schemes, so it does not use
/// `PrimaryButton`, whose colours turn over with the page.
struct WhiteButton: View {
    let title: String
    let action: () -> Void

    var body: some View {
        Button {
            Haptics.tap()
            action()
        } label: {
            Text(title)
                .font(.appBodyMedium)
                .foregroundStyle(Palette.heroInk)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 18)
                .padding(.vertical, 8)
                .frame(maxWidth: .infinity)
                .frame(minHeight: 58)
                .background(RoundedRectangle(cornerRadius: 29, style: .continuous).fill(.white))
        }
        .buttonStyle(PressableButtonStyle(haptic: false))
    }
}

/// The G at the top left of a tab.
struct BrandLetter: View {
    var body: some View {
        Text("G")
            .font(.custom(AppType.wordmark, fixedSize: 26))
            .foregroundStyle(Palette.textPrimary)
            .accessibilityLabel("Glass")
    }
}
