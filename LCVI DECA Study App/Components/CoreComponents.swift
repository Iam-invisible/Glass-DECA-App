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

            // The tip of the arc is a point of light. It rides the same
            // animated state as the trim, so the spring carries both, and it
            // glows just enough to read as the lit end of a glass tube.
            //
            // Radius is min/2, not (min - lineWidth)/2: the arc is drawn with
            // .stroke, which centres the line on the circle's path, so the
            // stroke centreline sits at min/2. The border-inset radius put
            // the dot 5.5pt inside the arc — a stray dot beside the tube
            // instead of the highlight nested in its rounded cap.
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

/// A section title.
///
/// It briefly carried a small diamond ahead of the title — put here rather than
/// at the call sites so every heading in the app picked it up from one edit.
/// Removed on request. If a leading mark is ever wanted again, this is still
/// the one place to add it.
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

/// The main action on a screen: a solid pill in the text colour, so it is black
/// on paper and white on black.
///
/// It used to be an accent-filled rounded rectangle. Two things changed. The
/// shape is a capsule, because every button and chip in the reference is fully
/// round and a 16pt-radius rectangle beside them reads as a different system.
/// And the default fill is `textPrimary` rather than the accent: on a palette
/// where the accent is the only colour, spending it on the button that appears
/// on nearly every screen would mean spending it everywhere, which is the same
/// as not having one.
///
/// `tint` still exists for the buttons that genuinely carry meaning — a
/// destructive action passes `Palette.danger` — and the label colour is
/// `Palette.canvas` rather than white so it stays legible against every one of
/// them in both schemes.
struct PrimaryButton: View {
    let title: String
    var systemImage: String? = nil
    var tint: Color = Palette.textPrimary
    var isProminent: Bool = true
    var isEnabled: Bool = true
    /// Swaps the leading symbol for a live `ThinkingMatrix` while the button's
    /// action is still running.
    ///
    /// HIG asks for exactly this on iOS — an activity indicator inside the
    /// button, with a label that changes to say what is happening — rather than
    /// a separate indicator somewhere else on the screen. It also fills a gap
    /// the old code left: Quick Think dropped its `checkmark` while thinking
    /// and put nothing in its place, so the button silently changed width.
    var isBusy: Bool = false
    var action: () -> Void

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
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .shimmering(isBusy)
            }
            .frame(maxWidth: .infinity)
            .frame(minHeight: 52)
            .foregroundStyle(isProminent ? Palette.canvas : tint)
            .background(
                Capsule(style: .continuous)
                    .fill(isProminent ? tint : tint.opacity(0.12))
            )
            // Only the prominent one is machined. A quiet button that glints
            // is a quiet button asking for attention.
            //
            // The rim already varied by prominence; the sheen did not, so the
            // quiet variant has been glinting the whole time against this
            // comment's own instruction.
            .modifier(ConditionalSheen(active: isProminent, cornerRadius: 26, period: 9))
            .metalRim(cornerRadius: 26, strength: isProminent ? 0.26 : 0.1)
            .opacity(isEnabled ? 1 : 0.45)
        }
        .buttonStyle(PressableButtonStyle(haptic: false))
        .disabled(!isEnabled)
        .accessibilityLabel(title)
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

/// The one control that starts an AI generation, everywhere in the app.
///
/// **It used to be blue text.** Six of them — explain this answer, get roleplay
/// tips, generate judge feedback, get study advice, apply the score estimate,
/// try again — were a `Label` in `appFootnote.weight(.semibold)` and
/// `Palette.accent` with `.buttonStyle(.plain)`. That is a hyperlink, and the
/// student reported it as exactly that: something that did not look like it
/// could be tapped.
///
/// **Soft rather than prominent, deliberately.** A filled-accent capsule is
/// `PrimaryButton`'s treatment, and every screen these sit on already has one —
/// "Submit answer", "Start preparation", "Save this practice". Two full-strength
/// capsules on one screen is two primary actions, and the AI one is never the
/// primary action. So the *shape* carries the affordance and the fill stays
/// quiet: measured, accent on `accentSoft` is **6.88:1 in light and 5.08:1 in
/// dark**, and the capsule sits 1.23 / 1.30 off the card it lies on — the same
/// step `accentSoft` makes everywhere, with a `metalRim` giving it the edge that
/// low a step cannot.
///
/// This also settles something the advice card had worked around. Its
/// "On-device coaching" caption was removed because it was a sparkle glyph in
/// accent type directly above a button that was *also* a sparkle glyph in accent
/// type, so the card offered two things that looked equally tappable and only
/// one was. With a real button under it, a sparkle label is a label again — and
/// the two roleplay cards that still carry one stop being ambiguous too.
struct AIActionButton: View {
    let title: String
    var systemImage: String = "sparkles"
    /// Spoken as the button's hint. The visible title stays short enough to
    /// hold one line; this is where the longer sentence goes.
    var hint: String? = nil
    var action: () -> Void

    var body: some View {
        Button {
            Haptics.tap()
            action()
        } label: {
            HStack(spacing: 8) {
                Image(systemName: systemImage)
                    .font(.system(size: 15, weight: .semibold))
                Text(title)
                    .font(.appCallout.weight(.medium))
                    .axLineLimit(1, accessibility: 3)
                    .multilineTextAlignment(.center)
                    .minimumScaleFactor(0.85)
            }
            .frame(maxWidth: .infinity)
            .frame(minHeight: 48)
            .padding(.horizontal, 14)
            .foregroundStyle(Palette.accent)
            .background(Capsule(style: .continuous).fill(Palette.accentSoft))
            .metalRim(cornerRadius: 24, strength: 0.14)
        }
        .buttonStyle(PressableButtonStyle(haptic: false))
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
                    // changes shade with the icon — a fixed surface is both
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
        // hint said it a second time. The chevron went the same way — it is a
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
    /// One word under the figure saying what it is — "mastery", "correct".
    ///
    /// It lives in the figure's own column rather than beside the percentage,
    /// and that position is the whole reason it exists. Appending the word to
    /// the value was measured first and rejected: it costs 50pt of the
    /// statement's width and starts truncating **38 of the 113** indicator
    /// statements, where none truncate today. In a column 48pt wide — which
    /// "100%" needs anyway — it costs nothing at all.
    var valueLabel: String? = nil

    private var barColor: Color { tint ?? MasteryBand.from(score: value).color }
    private var percent: Int { Int((value * 100).rounded()) }

    /// **A figure, then a sentence.**
    ///
    /// Three arrangements of this row have shipped. It began as a baseline row
    /// with the statement squeezed between a six-character code and a
    /// percentage; that became a statement across the full width with the
    /// figures folded into a line beneath. The second was more readable and
    /// gave up the one thing the first had: **a column of percentages you
    /// could run your eye down.** Buried mid-line among two other facts, the
    /// number you are actually scanning for stopped being scannable.
    ///
    /// So the figure moves left into a column of its own, with its own word
    /// under it, and the sentence gets the rest. Measured: 48pt holds "100%"
    /// and "mastery", and the 243pt that leaves still fits **every one of the
    /// 113 statements in two lines**.
    ///
    /// The row is then three things in two columns — how far along, what it
    /// is, and the small print — rather than five arranged around each other.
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
