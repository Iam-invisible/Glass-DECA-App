//
//  ScreenKit.swift
//  LCVI DECA Study App
//
//  Shared headers, search, chips, browse cards, stat strips, and icon controls.
//

import SwiftUI

// MARK: - Header

/// A centred title with one optional action on the right.
///
/// Use for short titles with at most one trailing action. Longer headers use `ScreenHeader`.
struct CenteredHeader<Trailing: View>: View {
    let title: String
    @ViewBuilder var trailing: () -> Trailing

    var body: some View {
        ZStack {
            Text(title)
                .font(.appLargeTitle)
                // Adds breathing room to the thin display face.
                .tracking(0.6)
                .foregroundStyle(Palette.textPrimary)
                .axLineLimit(1)
                .axScale(0.6)
                .frame(maxWidth: .infinity)

            HStack {
                Spacer(minLength: 0)
                trailing()
            }
        }
        .frame(maxWidth: .infinity)
        .accessibilityAddTraits(.isHeader)
    }
}

extension CenteredHeader where Trailing == EmptyView {
    init(_ title: String) {
        self.init(title: title) { EmptyView() }
    }
}

/// Bare glyph button used beside `CenteredHeader`.
struct GlyphButton: View {
    let systemImage: String
    var size: CGFloat = 22
    var tint: Color = Palette.textPrimary
    let action: () -> Void

    var body: some View {
        Button {
            Haptics.tap()
            action()
        } label: {
            Image(systemName: systemImage)
                .font(.system(size: size, weight: .medium))
                .foregroundStyle(tint)
                // 44pt of target without 44pt of ink.
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(PressableButtonStyle(scale: 0.9, haptic: false))
    }
}

// MARK: - Search

/// Borderless search field with a leading magnifier.
struct SearchField: View {
    let placeholder: String
    @Binding var text: String

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 19, weight: .regular))
                .foregroundStyle(Palette.textTertiary)

            TextField(placeholder, text: $text)
                .font(.appBody)
                .foregroundStyle(Palette.textPrimary)
                .autocorrectionDisabled()
                .submitLabel(.search)

            if !text.isEmpty {
                Button {
                    Haptics.tap()
                    text = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 16))
                        .foregroundStyle(Palette.textTertiary)
                        .hitTarget()
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Clear search")
            }
        }
        .frame(minHeight: 44)
    }
}

// MARK: - Chips

/// A filter chip. Active is a raised white pill with a shadow; inactive is a
/// flat sunken one. `onRemove` adds the reference's little ×; present only on
/// chips that are actually removable.
struct FilterChip: View {
    let label: String
    var isActive: Bool = false
    var onRemove: (() -> Void)? = nil
    var action: () -> Void = {}

    var body: some View {
        Button {
            Haptics.select()
            action()
        } label: {
            HStack(spacing: 7) {
                Text(label)
                    .font(.appCallout.weight(.medium))
                    .lineLimit(1)
                if isActive, onRemove != nil {
                    Image(systemName: "xmark")
                        .font(.system(size: 10, weight: .semibold))
                        .opacity(0.55)
                }
            }
            .foregroundStyle(isActive ? Palette.textPrimary : Palette.textSecondary)
            .padding(.horizontal, 15)
            .padding(.vertical, 10)
            .background(
                Capsule(style: .continuous)
                    .fill(isActive ? Palette.card : Palette.cardSunken)
                    .shadow(color: Palette.shadow.opacity(isActive ? 0.09 : 0),
                            radius: 12, y: 4)
            )
        }
        .buttonStyle(PressableButtonStyle(scale: 0.96, haptic: false))
        .accessibilityAddTraits(isActive ? [.isButton, .isSelected] : .isButton)
    }
}

/// Flat icon-and-label pill. It becomes a control when `action` is supplied.
struct IconChip: View {
    let label: String
    let systemImage: String
    var action: (() -> Void)? = nil

    private var content: some View {
        HStack(spacing: 7) {
            // The glyph restates the label; "Focus areas" beside a target
            // symbol, so combining it would have VoiceOver read the symbol's
            // own name after the text.
            Image(systemName: systemImage)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(Palette.textSecondary)
                .decorative()
            Text(label)
                .font(.appFootnote.weight(.medium))
                .foregroundStyle(Palette.textPrimary)
                .lineLimit(1)
        }
        .padding(.horizontal, 13)
        .padding(.vertical, 9)
        .background(Capsule(style: .continuous).fill(Palette.cardSunken))
    }

    var body: some View {
        if let action {
            Button {
                Haptics.tap()
                action()
            } label: { content.hitTarget() }
            .buttonStyle(PressableButtonStyle(scale: 0.96, haptic: false))
            .accessibilityLabel(label)
            .accessibilityAddTraits(.isButton)
        } else {
            content.accessibilityElement(children: .combine)
        }
    }
}

// MARK: - Browse card

/// Square plate with an overhanging action and caption below it.
struct BrowseCard: View {
    let title: String
    let caption: String
    let systemImage: String
    /// Optional count shown in the corner action.
    var count: Int? = nil
    var action: () -> Void

    @Environment(\.glassReduceMotion) private var reduceMotion
    @State private var floating = false

    /// Stable phase derived from the title; `hashValue` changes between launches.
    private var phase: Double {
        Double(title.unicodeScalars.reduce(0) { $0 &+ $1.value } % 7) * 0.42
    }

    var body: some View {
        VStack(spacing: 11) {
            Button {
                Haptics.tap()
                action()
            } label: {
                plate
            }
            .buttonStyle(PlatePressStyle())

            VStack(spacing: 2) {
                Text(title)
                    .font(.appCallout.weight(.semibold))
                    .foregroundStyle(Palette.textPrimary)
                    .axLineLimit(1)
                    .axScale(0.75)
                Text(caption)
                    .font(.appFootnote)
                    .foregroundStyle(Palette.textSecondary)
                    .axLineLimit(1)
            }
            .multilineTextAlignment(.center)
        }
        .onAppear { floating = true }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(title), \(caption)")
        .accessibilityAddTraits(.isButton)
        .accessibilityAction(.default, action)
    }

    private var plate: some View {
        ZStack(alignment: .bottomTrailing) {
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(Palette.cardSunken)
                // The reference's cards are photographs, and what reads from
                // them at grid size is not the subject but a soft off-centre
                // bloom of warm light. A flat plate is the one thing that
                // cannot look like that, so each carries a wash keyed off the
                // accent. Static gradient, rasterised once.
                //
                // Filled *into the plate's own shape*, not laid over it. As a
                // bare overlay the gradient filled the plate's square frame, and
                // it is strongest top-right, so it tinted the square corner the
                // rounding cuts away: a small dark corner sitting outside the
                // curve.
                .overlay {
                    RoundedRectangle(cornerRadius: 24, style: .continuous)
                        .fill(RadialGradient(colors: [Palette.accent.opacity(0.22), .clear],
                                             center: .init(x: 0.72, y: 0.22),
                                             startRadius: 2, endRadius: 150))
                }
                .aspectRatio(1, contentMode: .fit)
                .overlay {
                    // Sized off the plate rather than fixed: the reference's
                    // cards are full-bleed photographs, so a small glyph
                    // floating in the middle of a grey square reads as an empty
                    // slot where a picture failed to load. At 0.42 of the plate
                    // the mark fills it the way an image would.
                    GeometryReader { geo in
                        Image(systemName: systemImage)
                            .font(.system(size: geo.size.width * 0.38, weight: .light))
                            .foregroundStyle(Palette.textPrimary.opacity(0.9))
                            .frame(width: geo.size.width, height: geo.size.height)
                            // A slow, staggered drift. It is a transform on an
                            // already-rasterised layer, so eight of them cost
                            // eight transforms and no redraws; the reason this
                            // is affordable on an A11 where a per-frame effect
                            // would not be.
                            .offset(y: floating ? -3.5 : 3.5)
                            .rotationEffect(.degrees(floating ? 1.2 : -1.2))
                            .animation(reduceMotion ? nil
                                       : .easeInOut(duration: 3.6)
                                           .repeatForever(autoreverses: true)
                                           .delay(phase),
                                       value: floating)
                    }
                }

            // Overhangs the plate's corner by 6pt, exactly as the reference's
            // does. It is decoration on a button rather than a button of its
            // own; two nested tap targets 38pt apart is a way to mis-tap.
            ZStack {
                Circle()
                    .fill(Palette.card)
                    .frame(width: 38, height: 38)
                    .shadow(color: Palette.shadow.opacity(0.14), radius: 8, y: 3)
                Group {
                    if let count {
                        Text("\(count)")
                            .font(.numeric(14, weight: .bold))
                    } else {
                        Image(systemName: "chevron.right")
                            .font(.system(size: 13, weight: .semibold))
                    }
                }
                .foregroundStyle(Palette.textPrimary)
            }
            .offset(x: 6, y: 6)
        }
        .padding(.trailing, 6)
        .padding(.bottom, 6)
    }
}

// MARK: - Stat strip

/// Three figures in one card, split by hairlines; the reference's
/// Likes / Messages / Gifted row. Label above, value below, both centred.
struct StatStrip: View {
    struct Item: Identifiable {
        /// The label, unique within a strip, so the figures keep their
        /// identity when the parent's body runs again.
        var id: String { label }
        let label: String
        let value: String
    }

    let items: [Item]

    var body: some View {
        HStack(spacing: 0) {
            ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                if index > 0 {
                    Rectangle()
                        .fill(Palette.stroke)
                        .frame(width: 1, height: 34)
                }
                VStack(spacing: 5) {
                    Text(item.label)
                        .font(.appFootnote)
                        .foregroundStyle(Palette.textSecondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                    Text(item.value)
                        .font(.numeric(21, weight: .bold))
                        .foregroundStyle(Palette.textPrimary)
                        .lineLimit(1)
                        .axScale(0.7)
                }
                .frame(maxWidth: .infinity)
                .accessibilityElement(children: .combine)
            }
        }
        .padding(.vertical, 17)
        .padding(.horizontal, 10)
        // Was an inlined copy of `CardBackground`; same radius, same fill,
        // same shadow. Identical output, one definition.
        .appCard(padding: 0)
    }
}

/// Card press with a small squash and tilt.
struct PlatePressStyle: ButtonStyle {
    @Environment(\.glassReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        let active = configuration.isPressed && !reduceMotion
        return configuration.label
            .scaleEffect(active ? 0.955 : 1)
            .rotationEffect(.degrees(active ? -1.5 : 0))
            .animation(.spring(response: 0.3, dampingFraction: 0.5),
                       value: configuration.isPressed)
    }
}

// MARK: - Brand row

/// Screen-opening row with the fixed wordmark and one trailing control.
struct BrandRow<Trailing: View>: View {
    @ViewBuilder var trailing: () -> Trailing

    var body: some View {
        HStack(spacing: 0) {
            Text("Glass")
                .font(.custom(AppType.wordmark, size: 15))
                .foregroundStyle(Palette.textPrimary)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: 12)
            trailing()
        }
        .frame(maxWidth: .infinity)
    }
}

/// Coin balance with the figure outside the coin so large values remain legible.
struct CreditsPill: View {
    let credits: Int
    /// Without an action, renders as a label for use inside full-screen covers.
    var action: (() -> Void)?

    @ViewBuilder
    var body: some View {
        if let action {
            Button {
                Haptics.tap()
                action()
            } label: {
                label.hitOutset(visibleHeight: 34)
            }
            .buttonStyle(PressableButtonStyle(scale: 0.95, haptic: false))
            .accessibilityLabel("\(credits) coins")
            .accessibilityHint("Shows how coins are earned")
        } else {
            label
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(credits) coins")
        }
    }

    private var label: some View {
        HStack(spacing: 7) {
            Text("Coins")
                .font(.appFootnote)
                .foregroundStyle(Palette.textSecondary)
            CoinFace(size: 24)
            Text("\(credits)")
                .font(.numeric(13, weight: .semibold))
                .foregroundStyle(Palette.textPrimary)
        }
        .padding(.leading, 14)
        .padding(.trailing, 13)
        .padding(.vertical, 5)
        .background(Capsule(style: .continuous).fill(Palette.cardSunken))
    }
}

// MARK: - Focus card

/// Weakest performance indicator with its mastery and practice action.
struct FocusCard: View {
    let code: String
    let text: String
    /// 0…1.
    let mastery: Double
    let detail: String
    let actionTitle: String
    /// The cluster's glyph, carried on the plate. Defaults to the indicator
    /// mark so a caller that has no cluster in hand still gets a real symbol.
    var systemImage: String = "target"
    let action: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 15) {
            HStack(spacing: 13) {
                // Show the cluster glyph on the shared metal plate.
                ClusterPlate(systemImage: systemImage, tone: .steel, size: 48)

                VStack(alignment: .leading, spacing: 3) {
                    Text(code)
                        .font(.appCaptionBold)
                        .foregroundStyle(Palette.accent)
                    Text(text)
                        .font(.appBodyMedium)
                        .foregroundStyle(Palette.textPrimary)
                        .lineLimit(3)
                        .minimumScaleFactor(0.9)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
            }

            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(Palette.cardSunken)
                    Capsule()
                        .fill(Palette.accent)
                        .frame(width: max(8, geo.size.width * min(max(mastery, 0), 1)))
                }
            }
            .frame(height: 8)

            HStack(spacing: 10) {
                Text(detail)
                    .font(.appCaption)
                    .foregroundStyle(Palette.textSecondary)
                    .lineLimit(1)
                Spacer(minLength: 6)
                Button {
                    Haptics.tap()
                    action()
                } label: {
                    Text(actionTitle)
                        .font(.appFootnote.weight(.medium))
                        .foregroundStyle(Palette.canvas)
                        .padding(.horizontal, 17)
                        .padding(.vertical, 10)
                        .background(Capsule().fill(Palette.textPrimary))
                }
                .buttonStyle(PressableButtonStyle(scale: 0.95, haptic: false))
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity)
        .background(
            RoundedRectangle(cornerRadius: 30, style: .continuous).fill(Palette.card)
        )
        .metalRim(cornerRadius: 30, strength: 0.16)
        .accessibilityElement(children: .contain)
    }
}

/// A full-width card, for the one mode that would otherwise strand a square
/// beside a gap. Same material as `BrowseCard`, laid out as a row.
struct WideBrowseCard: View {
    let title: String
    let caption: String
    let systemImage: String
    var action: () -> Void

    var body: some View {
        Button {
            Haptics.tap()
            action()
        } label: {
            HStack(spacing: 15) {
                Image(systemName: systemImage)
                    .font(.system(size: 22, weight: .light))
                    .foregroundStyle(Palette.textPrimary.opacity(0.9))
                    .frame(width: 46, height: 46)
                    .background(RoundedRectangle(cornerRadius: 15, style: .continuous)
                        .fill(Palette.cardSunken))
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.appCallout.weight(.semibold))
                        .foregroundStyle(Palette.textPrimary)
                    Text(caption)
                        .font(.appFootnote)
                        .foregroundStyle(Palette.textSecondary)
                }
                Spacer(minLength: 8)
                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Palette.textTertiary)
            }
            .padding(14)
            .frame(maxWidth: .infinity)
            .background(RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(Palette.card))
            .metalRim(cornerRadius: 24, strength: 0.14)
        }
        .buttonStyle(PressableButtonStyle(scale: 0.985, haptic: false))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(title), \(caption)")
        .accessibilityAddTraits(.isButton)
    }
}

// MARK: - Feature card

/// Gradient palette for a feature card. The darker lower stop keeps overlaid
/// labels readable in both colour schemes.
enum CardArt {
    case deep, sky

    /// Top-right. The stop that tells the two cards apart.
    var highlight: Color {
        switch self {
        case .sky:  return Color(hex: 0x61A1D7)
        case .deep: return Color(hex: 0x2A71B9)
        }
    }

    var middle: Color {
        switch self {
        case .sky:  return Color(hex: 0x2A71B9)
        case .deep: return Color(hex: 0x0F487C)
        }
    }

    /// Bottom-left, and the ground the label is read against.
    var base: Color {
        switch self {
        case .sky:  return Color(hex: 0x0F487C)
        case .deep: return Color(hex: 0x08243E)
        }
    }
}

/// Legacy large feature card retained for screens that may need illustrated actions.
struct FeatureCard: View {
    let eyebrow: String
    let title: String
    let systemImage: String
    /// Gradient used behind the label.
    var art: CardArt = .deep
    var action: () -> Void

    @Environment(\.glassReduceMotion) private var reduceMotion
    @State private var breathing = false

    var body: some View {
        Button {
            Haptics.tap()
            action()
        } label: {
            VStack(alignment: .leading, spacing: 0) {
                Image(systemName: systemImage)
                    .font(.system(size: 19, weight: .light))
                    .foregroundStyle(.white.opacity(0.92))
                Spacer(minLength: 24)
                Text(eyebrow)
                    .font(.appCaption)
                    .foregroundStyle(.white.opacity(0.7))
                Text(title)
                    .font(.appTileTitle)
                    .foregroundStyle(.white)
                    .lineLimit(2)
                    .axScale(0.65)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .frame(height: 210)
            .background {
                ZStack {
                    LinearGradient(colors: [art.highlight, art.middle, art.base],
                                   startPoint: .topTrailing, endPoint: .bottomLeading)

                    // Use a faint oversized glyph as the card's background texture.
                    GeometryReader { geo in
                        Image(systemName: systemImage)
                            .font(.system(size: geo.size.width * 0.95, weight: .light))
                            .foregroundStyle(.white.opacity(0.11))
                            .offset(x: geo.size.width * 0.34, y: -geo.size.width * 0.18)
                            // Apply a slow scale transform to the rasterized glyph.
                            .scaleEffect(breathing ? 1.04 : 0.98)
                            .animation(reduceMotion ? nil
                                       : .easeInOut(duration: 9)
                                           .repeatForever(autoreverses: true),
                                       value: breathing)
                    }

                    // A little more ground under the label than the gradient
                    // alone gives, weighted to the bottom so the top of the
                    // card keeps its light.
                    LinearGradient(colors: [.clear, .black.opacity(0.28)],
                                   startPoint: .center, endPoint: .bottom)
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
            .metalRim(cornerRadius: 26, strength: 0.3)
        }
        .onAppear { breathing = true }
        .buttonStyle(PlatePressStyle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(title), \(eyebrow)")
        .accessibilityAddTraits(.isButton)
    }
}

// MARK: - Segmented text pills

/// The reference's session switcher: the selected option is a filled pill, the
/// rest are plain text with no container at all. Not a segmented control; the
/// unselected options have no chrome to sit in.
struct TextSegments<Value: Hashable>: View {
    let options: [Value]
    @Binding var selection: Value
    let label: (Value) -> String

    @Environment(\.glassReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: 4) {
            ForEach(options, id: \.self) { option in
                let active = option == selection
                Button {
                    Haptics.select()
                    withAnimation(reduceMotion ? nil : Motion.snappy) { selection = option }
                } label: {
                    Text(label(option))
                        .font(.appCallout.weight(active ? .medium : .regular))
                        .foregroundStyle(active ? Palette.textPrimary : Palette.textSecondary)
                        .lineLimit(1)
                        .padding(.horizontal, active ? 18 : 12)
                        .padding(.vertical, 11)
                        .background {
                            if active {
                                Capsule(style: .continuous).fill(Palette.cardSunken)
                            }
                        }
                }
                .buttonStyle(PressableButtonStyle(scale: 0.96, haptic: false))
                .accessibilityAddTraits(active ? [.isButton, .isSelected] : .isButton)
            }
            Spacer(minLength: 0)
        }
    }
}

// MARK: - Ruled heading

/// Centred label with a hairline running out to each margin.
///
/// Uncalled since Progress's "Today" list moved inside a card with a
/// `CardHeading` on it. Kept rather than deleted: it is the only centred
/// heading idiom the app has, and it is four lines.
struct RuledHeading: View {
    let title: String

    var body: some View {
        HStack(spacing: 14) {
            rule
            Text(title)
                .font(.appCallout)
                .foregroundStyle(Palette.textPrimary)
                .lineLimit(1)
            rule
        }
        .accessibilityAddTraits(.isHeader)
    }

    private var rule: some View {
        Rectangle()
            .fill(Palette.stroke)
            .frame(height: 1)
            .frame(maxWidth: .infinity)
    }
}

/// A task row: a ring that fills when done, and the label struck through.
struct CheckRow: View {
    let title: String
    let isDone: Bool
    var action: () -> Void

    var body: some View {
        Button {
            Haptics.tap()
            action()
        } label: {
            HStack(spacing: 14) {
                ZStack {
                    Circle()
                        .strokeBorder(isDone ? Palette.accent : Palette.strokeStrong, lineWidth: 1.5)
                        .frame(width: 26, height: 26)
                    if isDone {
                        Image(systemName: "checkmark")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(Palette.accent)
                    }
                }

                Text(title)
                    .font(.appBody)
                    .foregroundStyle(isDone ? Palette.textSecondary : Palette.textPrimary)
                    .strikethrough(isDone, color: Palette.textSecondary)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)

                Spacer(minLength: 8)
            }
            // No card of its own. Three of these in a column was three
            // rounded rectangles saying one thing; the caller now puts them in
            // one card and divides them with hairlines.
            .padding(.vertical, 13)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(PressableButtonStyle(scale: 0.99, haptic: false))
        .accessibilityAddTraits(isDone ? [.isButton, .isSelected] : .isButton)
    }
}
