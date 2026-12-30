//
//  CobaltKit.swift
//  LCVI DECA Study App
//
//  The card a question is asked on, a row of progress ticks, and the round
//  and white buttons. The page pieces are in DeepBlueKit.
//

import SwiftUI

/// The question, dark on a white card, with the next ones showing behind it.
struct StemCard<Content: View>: View {
    @ViewBuilder var content: () -> Content

    var body: some View {
        content()
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 20)
            .padding(.top, 18)
            .padding(.bottom, 22)
            .background {
                RoundedRectangle(cornerRadius: 28, style: .continuous)
                    .fill(Palette.card)
                    .shadow(color: Palette.heroTop.opacity(0.16), radius: 17, y: 10)
                    .background(alignment: .top) {
                        // Two edges of the questions still to come.
                        ZStack(alignment: .top) {
                            RoundedRectangle(cornerRadius: 22, style: .continuous)
                                .fill(Palette.deckTones[3]).frame(height: 60)
                                .padding(.horizontal, 32).offset(y: -20)
                            RoundedRectangle(cornerRadius: 24, style: .continuous)
                                .fill(Palette.deckTones[1]).frame(height: 60)
                                .padding(.horizontal, 16).offset(y: -10)
                        }
                    }
            }
            .padding(.top, 20)
            .accessibilityAddTraits(.isHeader)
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
    var height: CGFloat = 14

    var animatableData: Double {
        get { progress }
        set { progress = newValue }
    }

    var body: some View {
        Canvas { context, size in
            let total = max(2, count ?? Int(size.width / 6))
            let width: CGFloat = 3
            let step = (size.width - width) / CGFloat(total - 1)
            let on = Int((min(1, max(0, progress)) * Double(total)).rounded())
            for i in 0..<total {
                let bar = CGRect(x: CGFloat(i) * step, y: 0, width: width, height: size.height)
                context.fill(Path(roundedRect: bar, cornerRadius: width / 2),
                             with: .color(i < on ? lit : unlit))
            }
        }
        .frame(height: height)
    }
}

/// A round button with one symbol, for the corners of a screen.
struct RoundButton: View {
    let symbol: String
    let label: String
    var ink: Color = Palette.textPrimary
    var fill: Color = Palette.card
    let action: () -> Void

    var body: some View {
        Button {
            Haptics.tap()
            action()
        } label: {
            Image(systemName: symbol)
                .font(.system(size: 17, weight: .medium))
                .foregroundStyle(ink)
                // A bookmark, say, as it is filled in.
                .bump(on: symbol, peak: 1.35) { _, new in new.hasSuffix(".fill") }
                .frame(width: 46, height: 46)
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
    var arrow = false
    let action: () -> Void

    var body: some View {
        Button {
            Haptics.tap()
            action()
        } label: {
            HStack(spacing: 9) {
                Text(title)
                    .font(.appHeadline)
                    .multilineTextAlignment(.center)
                if arrow {
                    Image(systemName: "arrow.right").font(.system(size: 16, weight: .semibold)).decorative()
                }
            }
                .foregroundStyle(Palette.heroInk)
                .padding(.horizontal, 18)
                .padding(.vertical, 8)
                .frame(maxWidth: .infinity)
                .frame(minHeight: 58)
                .background(RoundedRectangle(cornerRadius: 29, style: .continuous).fill(.white))
        }
        .buttonStyle(PressableButtonStyle(haptic: false))
    }
}
