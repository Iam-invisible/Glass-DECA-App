//
//  CoreComponents.swift
//  LCVI DECA Study App
//
//  Reusable building blocks: rings, buttons, cards, headers and empty states.
//

import SwiftUI

// MARK: - Progress ring

struct ProgressRing: View {
    var progress: Double            // 0...1
    var lineWidth: CGFloat = 12
    var tint: Color = Palette.accent
    var track: Color = Palette.cardSunken
    var animated: Bool = true

    @Environment(\.glassReduceMotion) private var reduceMotion
    @State private var shown: Double = 0

    private var clamped: Double { min(max(progress, 0), 1) }

    var body: some View {
        ZStack {
            Circle()
                .stroke(track, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
            Circle()
                .trim(from: 0, to: shown)
                .stroke(
                    AngularGradient(
                        gradient: Gradient(colors: [tint.opacity(0.75), tint]),
                        center: .center,
                        startAngle: .degrees(0),
                        endAngle: .degrees(360)
                    ),
                    style: StrokeStyle(lineWidth: lineWidth, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))

            // Place the glowing tip on the stroke centreline.
            if shown > 0.01 {
                GeometryReader { geo in
                    let r = min(geo.size.width, geo.size.height) / 2
                    Circle()
                        .fill(.white)
                        .frame(width: lineWidth * 0.42, height: lineWidth * 0.42)
                        .shadow(color: tint.opacity(0.9), radius: 3)
                        .position(x: geo.size.width / 2, y: geo.size.height / 2 - r)
                        .rotationEffect(.degrees(360 * shown))
                }
            }
        }
        .onAppear { animate(to: clamped) }
        .onChange(of: clamped) { animate(to: $0) }
        .accessibilityHidden(true)
    }

    private func animate(to value: Double) {
        guard animated, !reduceMotion else { shown = value; return }
        withAnimation(.spring(response: 0.85, dampingFraction: 0.85)) { shown = value }
    }
}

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
    var minHeight: CGFloat = 52
    /// A slowly turning metal band on the capsule's edge, the same turn
    /// `ClusterPlate`'s bezel takes. See `RotatingMetalBorder` for why it sits
    /// on the edge and not inside it.
    var metalBorder: Bool = false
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
                    .font(.appBodyMedium)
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
            // Only the prominent one is machined. A quiet button that glints
            // is a quiet button asking for attention.
            //
            // The rim already varied by prominence; the sheen did not, so the
            // quiet variant has been glinting the whole time against this
            // comment's own instruction.
            .modifier(ConditionalSheen(active: isProminent, cornerRadius: minHeight / 2, period: 9))
            .metalRim(cornerRadius: minHeight / 2, strength: isProminent ? 0.26 : 0.1)
            .overlay {
                if metalBorder {
                    if typeSize.isAccessibilitySize {
                        RotatingMetalBorder(shape: RoundedRectangle(cornerRadius: minHeight / 2,
                                                                    style: .continuous))
                    } else {
                        RotatingMetalBorder(shape: Capsule(style: .continuous))
                    }
                }
            }
            .opacity(isEnabled ? 1 : 0.45)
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
            .frame(minHeight: 48)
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
            .frame(minHeight: 48)
            .padding(.horizontal, 14)
            .foregroundStyle(Palette.accent)
            .background(Capsule(style: .continuous).fill(Palette.accentSoft))
            .metalRim(cornerRadius: 24, strength: 0.14)
        }
        .buttonStyle(PressableButtonStyle(haptic: false))
        .disabled(isBusy)
        .accessibilityHint(hint ?? "")
    }
}

/// A large tappable row used for menus and lists of practice modes.
struct NavigationRowCard: View {
    let title: String
    let subtitle: String
    var systemImage: String
    var tint: Color = Palette.textPrimary
    var badge: String? = nil
    var badgeTint: Color = Palette.textSecondary
    var action: () -> Void

    var body: some View {
        Button {
            Haptics.tap()
            action()
        } label: {
            HStack(spacing: 14) {
                ZStack {
                    // A flat sunken square rather than a tinted wash of the
                    // icon's own colour. With `tint` now defaulting to the text
                    // colour, `tint.opacity(0.14)` would be a grey haze that
                    // changes shade with the icon; a fixed surface is both
                    // steadier and what the reference does.
                    RoundedRectangle(cornerRadius: 13, style: .continuous)
                        .fill(Palette.cardSunken)
                        .frame(width: 42, height: 42)
                    Image(systemName: systemImage)
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(tint)
                }
                VStack(alignment: .leading, spacing: 3) {
                    Text(title)
                        .font(.appBodyMedium)
                        .foregroundStyle(Palette.textPrimary)
                        .multilineTextAlignment(.leading)
                    Text(subtitle)
                        .font(.appFootnote)
                        .foregroundStyle(Palette.textSecondary)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 4)
                if let badge {
                    Text(badge)
                        .font(.appCaptionBold)
                        .foregroundStyle(badgeTint)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 4)
                        .background(Capsule().fill(Palette.cardSunken))
                }
                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Palette.textTertiary)
                    .decorative()
            }
            .frame(minHeight: Metrics.rowMinHeight)
            .appCard()
        }
        .buttonStyle(PressableButtonStyle(haptic: false))
        // `.combine` already folds the subtitle into the spoken label, so the
        // hint said it a second time. The chevron went the same way. It is a
        // direction, not information, and combining read it aloud.
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Stat card

struct StatCard: View {
    let title: String
    let value: String
    var caption: String? = nil
    var systemImage: String? = nil
    var tint: Color = Palette.textSecondary

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                if let systemImage {
                    Image(systemName: systemImage)
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(tint)
                }
                Text(title)
                    .font(.appCaptionBold)
                    .foregroundStyle(Palette.textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
            }
            Text(value)
                .font(.numeric(24))
                .foregroundStyle(Palette.textPrimary)
                .lineLimit(1)
                .axScale(0.7)
            if let caption {
                Text(caption)
                    .font(.appCaption)
                    .foregroundStyle(Palette.textTertiary)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .appCard(padding: 14)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(title): \(value)")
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
                .font(.system(size: 34, weight: .light))
                .foregroundStyle(Palette.textTertiary)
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
                        .font(.numeric(17, weight: .bold))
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

// MARK: - Horizontal accuracy bar

struct LabeledBar: View {
    let label: String
    let value: Double
    var caption: String? = nil
    var tint: Color = Palette.textPrimary

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(label)
                    .font(.appFootnote.weight(.medium))
                    .foregroundStyle(Palette.textPrimary)
                    .lineLimit(1)
                Spacer(minLength: 6)
                Text(caption ?? "\(Int(value * 100))%")
                    .font(.appCaptionBold)
                    .foregroundStyle(Palette.textSecondary)
                    .monospacedDigit()
            }
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(Palette.cardSunken)
                    Capsule()
                        .fill(tint)
                        .frame(width: max(4, geo.size.width * min(max(value, 0), 1)))
                }
            }
            .frame(height: 8)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
        .accessibilityValue(caption ?? "\(Int(value * 100)) percent")
    }
}

// MARK: - Info banner

struct InfoBanner: View {
    let systemImage: String
    let title: String
    var message: String? = nil
    var tint: Color = Palette.textSecondary

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: systemImage)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(tint)
                .frame(width: 20)
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.appFootnote.weight(.semibold))
                    .foregroundStyle(Palette.textPrimary)
                if let message {
                    Text(message)
                        .font(.appCaption)
                        .foregroundStyle(Palette.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(Palette.cardSunken)
        )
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
