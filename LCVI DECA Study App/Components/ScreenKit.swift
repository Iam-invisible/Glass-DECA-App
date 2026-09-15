//
//  ScreenKit.swift
//  LCVI DECA Study App
//
//  The screen furniture the reference design is actually made of.
//
//  The first pass at this theme changed the palette and the typeface and left
//  Glass's own layouts underneath, which produced a recognisably Glass app in
//  new paint. These are the structural pieces instead: a centred title with one
//  action, a search field with no box around it, filter chips that are raised
//  when active and flat when not, a square card with a floating add button and
//  its caption *below* rather than inside it, a three-column stat strip split
//  by hairlines, and a labelled icon chip.
//
//  One translation had to be made. The reference is a photo app — the largest
//  element on its browse screen is a 2×2 grid of photographs, and Glass has no
//  photography anywhere. `BrowseCard` keeps the geometry exactly (square plate,
//  24pt radius, overhanging 38pt button, caption beneath) and fills the plate
//  with the mode's glyph at 42% of its width instead. The card reads at the
//  same weight in a grid; it just isn't a picture.
//

import SwiftUI

// MARK: - Header

/// A centred title with one optional action on the right.
///
/// Deliberately centred, where `ScreenHeader` is left-aligned. Centring only
/// works because the title is short and there is exactly one control beside it;
/// anything carrying a subtitle and an event tag still uses `ScreenHeader`.
struct CenteredHeader<Trailing: View>: View {
    let title: String
    @ViewBuilder var trailing: () -> Trailing

    var body: some View {
        ZStack {
            Text(title)
                .font(.appLargeTitle)
                // Thin letterforms need air. At Black the counters were the
                // widest thing about the word and tracking would have pulled it
                // apart; at Extralight the strokes are hairlines and the word
                // closes up into a grey band without it.
                .tracking(0.6)
                .foregroundStyle(Palette.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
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

/// The bare glyph button beside a `CenteredHeader` — a plus, a chevron. No
/// chrome at all in the reference: the glyph is the control.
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

/// Magnifier, then the field. **No container** — no fill, no border, no
/// capsule. The reference's search is a line of grey text with an icon beside
/// it, floating directly on the ground, and putting it in a box is the single
/// change that makes a layout stop looking like this one.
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
/// flat sunken one. `onRemove` adds the reference's little × — present only on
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

/// A label with a small glyph, in a flat pill — the reference's "Interests"
/// row. Not a control by default.
struct IconChip: View {
    let label: String
    let systemImage: String
    var action: (() -> Void)? = nil

    private var content: some View {
        HStack(spacing: 7) {
            Image(systemName: systemImage)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(Palette.textSecondary)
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
            } label: { content }
            .buttonStyle(PressableButtonStyle(scale: 0.96, haptic: false))
        } else {
            content.accessibilityElement(children: .combine)
        }
    }
}

// MARK: - Browse card

/// A square plate with a floating action hanging off its bottom-right corner,
/// and the caption underneath rather than inside.
///
/// The caption position is what makes the grid breathe: text inside the card
/// would need padding, which would shrink the plate, which is the element doing
/// the work. Outside, the plate stays square and the two text lines belong to
/// it by proximity alone.
struct BrowseCard: View {
    let title: String
    let caption: String
    let systemImage: String
    /// Drawn in the corner button. A count launches, a chevron navigates —
    /// the same affordance rule the tiles had.
    var count: Int? = nil
    var action: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var floating = false

    /// Staggers each card's drift so the grid breathes out of step instead of
    /// pulsing as one block.
    ///
    /// Summed scalars rather than `hashValue`: Swift's hasher is salted per
    /// process (§8.35), so a hash-derived phase would re-shuffle on every
    /// launch and a card could visibly jump when the app is reopened.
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
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                Text(caption)
                    .font(.appFootnote)
                    .foregroundStyle(Palette.textSecondary)
                    .lineLimit(1)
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
                .aspectRatio(1, contentMode: .fit)
                .overlay {
                    // Sized off the plate rather than fixed: the reference's
                    // cards are full-bleed photographs, so a small glyph
                    // floating in the middle of a grey square reads as an empty
                    // slot where a picture failed to load. At 0.42 of the plate
                    // the mark fills it the way an image would.
                    GeometryReader { geo in
                        Image(systemName: systemImage)
                            .font(.system(size: geo.size.width * 0.42, weight: .regular))
                            .foregroundStyle(Palette.textPrimary.opacity(0.88))
                            .frame(width: geo.size.width, height: geo.size.height)
                            // A slow, staggered drift. It is a transform on an
                            // already-rasterised layer, so eight of them cost
                            // eight transforms and no redraws — the reason this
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
            // own — two nested tap targets 38pt apart is a way to mis-tap.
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

/// Three figures in one card, split by hairlines — the reference's
/// Likes / Messages / Gifted row. Label above, value below, both centred.
struct StatStrip: View {
    struct Item: Identifiable {
        let id = UUID()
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
                        .minimumScaleFactor(0.7)
                }
                .frame(maxWidth: .infinity)
                .accessibilityElement(children: .combine)
            }
        }
        .padding(.vertical, 17)
        .padding(.horizontal, 10)
        .background(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(Palette.card)
                .shadow(color: Palette.shadow.opacity(0.06), radius: 18, y: 8)
        )
    }
}

// MARK: - Progress line

/// The reference's XP line: a filled glyph, the figure in the accent, then the
/// target in plain text. It is the one coloured thing on its screen, which is
/// why the app spends it on the day rather than on decoration.
struct GoalLine: View {
    let systemImage: String
    let value: Int
    let target: Int
    let unit: String

    var body: some View {
        HStack(spacing: 7) {
            Image(systemName: systemImage)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(Palette.accent)
            Text("\(value)")
                .font(.numeric(19, weight: .bold))
                .foregroundStyle(Palette.accent)
            Text("/ \(target) \(unit)")
                .font(.numeric(19, weight: .bold))
                .foregroundStyle(Palette.textPrimary)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(value) of \(target) \(unit)")
    }
}


/// The card press: a squash with a slight tilt, springing back loose.
///
/// The tilt is the whole point. A pure scale reads as a button being pressed;
/// a degree and a half of rotation with it reads as an *object* being pushed,
/// which is the difference between a control and something with a bit of
/// character. Small enough that it never looks like a layout fault.
struct PlatePressStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        let active = configuration.isPressed && !reduceMotion
        return configuration.label
            .scaleEffect(active ? 0.955 : 1)
            .rotationEffect(.degrees(active ? -1.5 : 0))
            .animation(.spring(response: 0.3, dampingFraction: 0.5),
                       value: configuration.isPressed)
    }
}
