//
//  CoreComponents.swift
//  LCVI DECA Study App
//
//  Reusable building blocks: buttons, cards, headers and empty states.
//

import SwiftUI

// MARK: - Section header

/// A shared section title with an optional subtitle and action.
struct SectionHeader: View {
    let title: String
    var subtitle: String? = nil
    var actionTitle: String? = nil
    var action: (() -> Void)? = nil

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.appSectionTitle)
                    .foregroundStyle(Palette.textPrimary)
                if let subtitle {
                    Text(subtitle)
                        .font(.appFootnote)
                        .foregroundStyle(Palette.textSecondary)
                }
            }
            Spacer(minLength: 8)
            if let actionTitle, let action {
                Button(actionTitle) {
                    Haptics.tap()
                    action()
                }
                .font(.appFootnote.weight(.semibold))
                .foregroundStyle(Palette.accent)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Buttons

/// Primary capsule action. Its default uses text and canvas colours; callers
/// can pass a semantic tint for actions such as deletion.
struct PrimaryButton: View {
    let title: String
    var systemImage: String? = nil
    var tint: Color = Palette.textPrimary
    var isProminent: Bool = true
    var isEnabled: Bool = true
    /// Replaces the leading symbol with `ThinkingMatrix` while work is running.
    var isBusy: Bool = false
    /// The standard control height. Raised only where the button is a screen's
    /// hero rather than one action among several.
    var minHeight: CGFloat = 58
    var action: () -> Void

    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        Button {
            Haptics.tap()
            action()
        } label: {
            HStack(spacing: 8) {
                if isBusy {
                    ThinkingMatrix(size: 17,
                                   tint: isProminent ? Palette.canvas : tint)
                } else if let systemImage {
                    Image(systemName: systemImage).font(.system(size: 16, weight: .semibold))
                }
                Text(title)
                    .font(.appHeadline)
                    // One line wherever the layout was measured. Above that a
                    // single line cut titles such as "Practise 20 missed
                    // questions" short, so the title wraps and the button grows.
                    .axLineLimit(1, accessibility: 3)
                    .multilineTextAlignment(.center)
                    .minimumScaleFactor(0.8)
                    .shimmering(isBusy)
            }
            // Keeps a wrapped title clear of the rounded ends.
            .padding(.horizontal, typeSize.isAccessibilitySize ? 18 : 0)
            .frame(maxWidth: .infinity)
            .frame(minHeight: minHeight)
            .foregroundStyle(isProminent ? Palette.canvas : tint)
            .background(fillShape.fill(isProminent ? tint : tint.opacity(0.12)))
            .opacity(isEnabled ? 1 : 0.45)
            // Lifts slightly as it becomes ready to press.
            .bump(on: isEnabled, peak: 1.03) { _, ready in ready }
        }
        .buttonStyle(PressableButtonStyle(haptic: false))
        .disabled(!isEnabled)
        .accessibilityLabel(title)
    }

    /// A capsule wherever the title holds one line. A wrapped title makes the
    /// button taller than `minHeight`, and a capsule that tall swells its ends
    /// into the text, so there it keeps the radius the rim and sheen draw.
    private var fillShape: AnyShape {
        typeSize.isAccessibilitySize
            ? AnyShape(RoundedRectangle(cornerRadius: minHeight / 2, style: .continuous))
            : AnyShape(Capsule(style: .continuous))
    }
}

/// The quieter action beside a `PrimaryButton`: a flat grey pill, no border.
struct SecondaryButton: View {
    let title: String
    var systemImage: String? = nil
    var action: () -> Void

    var body: some View {
        Button {
            Haptics.tap()
            action()
        } label: {
            HStack(spacing: 8) {
                if let systemImage {
                    Image(systemName: systemImage).font(.system(size: 15, weight: .semibold))
                }
                Text(title).font(.appCallout.weight(.medium))
            }
            .frame(maxWidth: .infinity)
            .frame(minHeight: 54)
            .foregroundStyle(Palette.textPrimary)
            .background(Capsule(style: .continuous).fill(Palette.cardSunken))
        }
        .buttonStyle(PressableButtonStyle(haptic: false))
    }
}

// MARK: - AI action button

/// Secondary action used wherever the app starts an AI response.
struct AIActionButton: View {
    let title: String
    var systemImage: String = "sparkles"
    /// Spoken as the button's hint. The visible title stays short enough to
    /// hold one line; this is where the longer sentence goes.
    var hint: String? = nil
    /// Replaces the symbol with `ThinkingMatrix` while the model works, as
    /// `PrimaryButton` does. The button stays on screen through the wait
    /// because the answer's reveal flows out of it (`AIAnswerReveal`).
    var isBusy: Bool = false
    var action: () -> Void

    var body: some View {
        Button {
            Haptics.tap()
            action()
        } label: {
            HStack(spacing: 8) {
                if isBusy {
                    ThinkingMatrix(size: 17, tint: Palette.accent)
                } else {
                    Image(systemName: systemImage)
                        .font(.system(size: 15, weight: .semibold))
                }
                Text(title)
                    .font(.appCallout.weight(.medium))
                    .axLineLimit(1, accessibility: 3)
                    .multilineTextAlignment(.center)
                    .minimumScaleFactor(0.85)
                    .shimmering(isBusy)
            }
            .frame(maxWidth: .infinity)
            .frame(minHeight: 54)
            .padding(.horizontal, 14)
            .foregroundStyle(Palette.accent)
            .background(Capsule(style: .continuous).fill(Palette.accentSoft))
        }
        .buttonStyle(PressableButtonStyle(haptic: false))
        .disabled(isBusy)
        .accessibilityHint(hint ?? "")
    }
}

// MARK: - Empty state

struct EmptyStateView: View {
    let systemImage: String
    let title: String
    let message: String
    var actionTitle: String? = nil
    var action: (() -> Void)? = nil

    var body: some View {
        VStack(spacing: 14) {
            Image(systemName: systemImage)
                .font(.system(size: 24, weight: .medium))
                .foregroundStyle(Palette.textPrimary)
                .frame(width: 64, height: 64)
                .background(Circle().fill(Palette.cardSunken.opacity(0.7)))
                .decorative()
            Text(title)
                .font(.appHeadline)
                .foregroundStyle(Palette.textPrimary)
                .multilineTextAlignment(.center)
            Text(message)
                .font(.appCallout)
                .foregroundStyle(Palette.textSecondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            if let actionTitle, let action {
                PrimaryButton(title: actionTitle, action: action)
                    .padding(.top, 4)
                    .frame(maxWidth: 260)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 28)
        .padding(.horizontal, 20)
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Indicator bar

struct PerformanceIndicatorBar: View {
    let code: String
    let text: String
    let value: Double         // 0...1
    var detail: String? = nil
    var tint: Color? = nil
    /// Short label shown under the percentage, such as "mastery" or "correct".
    var valueLabel: String? = nil

    private var barColor: Color { tint ?? MasteryBand.from(score: value).color }
    private var percent: Int { Int((value * 100).rounded()) }

    /// Percentage column beside the indicator statement and its supporting details.
    var body: some View {
        AdaptiveStack(horizontalSpacing: 12, verticalSpacing: 6) {
            AXGate { isAX in
                VStack(alignment: .leading, spacing: 1) {
                    Text("\(percent)%")
                        .font(.numeric(18, weight: .semibold))
                        .foregroundStyle(barColor)
                        .lineLimit(1)

                    if let valueLabel {
                        Text(valueLabel)
                            .font(.appCaption)
                            .foregroundStyle(Palette.textSecondary)
                            .lineLimit(1)
                    }
                }
                // The column is fixed so the figures line up down a card, and
                // unfixed above AX1 where the text is wider than the column.
                .frame(width: isAX ? nil : 48, alignment: .leading)
            }

            VStack(alignment: .leading, spacing: 7) {
                Text(text)
                    .font(.appFootnote)
                    .foregroundStyle(Palette.textPrimary)
                    // 1.55 em, the same leading `AIProse` sets. Two lines of
                    // 13pt with none of it is where "packed together" starts.
                    .lineSpacing(2)
                    .axLineLimit(2, accessibility: nil)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)

                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule().fill(Palette.cardSunken)
                        Capsule()
                            .fill(barColor)
                            .frame(width: max(4, geo.size.width * min(max(value, 0), 1)))
                    }
                }
                .frame(height: 7)

                HStack(spacing: 7) {
                    Text(code)
                        .font(.appCaptionBold)
                        .foregroundStyle(Palette.textSecondary)
                    if let detail {
                        Text(detail)
                            .font(.appCaption)
                            .foregroundStyle(Palette.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 0)
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(code), \(text)")
        .accessibilityValue(valueLabel.map { "\(percent) percent \($0)" } ?? "\(percent) percent")
    }
}

// MARK: - Info banner

struct InfoBanner: View {
    let systemImage: String
    let title: String
    var message: String? = nil
    var tint: Color = Palette.textPrimary
    /// True inside another card, which already gives it a ground and a margin.
    var isNested = false

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: systemImage)
                .font(.system(size: 16, weight: .medium))
                .foregroundStyle(tint)
                .frame(width: 40, height: 40)
                .background(Circle().fill(Palette.cardSunken.opacity(0.7)))
                .decorative()
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.appCallout.weight(.medium))
                    .foregroundStyle(Palette.textPrimary)
                if let message {
                    Text(message)
                        .font(.appFootnote)
                        .foregroundStyle(Palette.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(maxWidth: .infinity, minHeight: 40, alignment: .leading)
        }
        .padding(.horizontal, isNested ? 0 : 18)
        .padding(.vertical, isNested ? 0 : 14)
        .background {
            if !isNested {
                RoundedRectangle(cornerRadius: Metrics.cardRadius, style: .continuous).fill(Palette.card)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Overlay cards

extension View {
    /// For a card centred over a dim. It draws exactly as before whenever it
    /// fits, and scrolls when it does not. At the largest text sizes a card can
    /// be taller than the phone, which put its buttons below the screen with
    /// nothing to bring them back. `top` and `bottom` keep the scrolled card
    /// off the screen's edges.
    func scrollsWhenTall(top: CGFloat = 24, bottom: CGFloat = 24) -> some View {
        ViewThatFits(in: .vertical) {
            self
            ScrollView {
                self.padding(.top, top).padding(.bottom, bottom)
            }
        }
    }
}
