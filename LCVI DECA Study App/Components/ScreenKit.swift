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
                // The reference's cards are photographs, and what reads from
                // them at grid size is not the subject but a soft off-centre
                // bloom of warm light. A flat plate is the one thing that
                // cannot look like that, so each carries a wash keyed off the
                // accent. Static gradient, rasterised once.
                .overlay {
                    RadialGradient(colors: [Palette.accent.opacity(0.22), .clear],
                                   center: .init(x: 0.72, y: 0.22),
                                   startRadius: 2, endRadius: 150)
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

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// The figure's bump when the day moves. Only the accent half reacts — the
    /// target beside it has not changed and a line that jumps whole reads as a
    /// layout glitch rather than as a count landing.
    @State private var bump: CGFloat = 1

    var body: some View {
        HStack(spacing: 7) {
            Image(systemName: systemImage)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(Palette.accent)
                .scaleEffect(bump)
            Text("\(value)")
                .font(.numeric(19, weight: .bold))
                .foregroundStyle(Palette.accent)
                .scaleEffect(bump)
            Text("/ \(target) \(unit)")
                .font(.numeric(19, weight: .bold))
                .foregroundStyle(Palette.textPrimary)
        }
        .onChange(of: value) { _ in
            guard !reduceMotion else { return }
            withAnimation(Motion.bubble) { bump = 1.18 }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) {
                withAnimation(Motion.bubble) { bump = 1 }
            }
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

// MARK: - Brand row

/// The reference opens every screen with its wordmark on the left and one pill
/// on the right. This is that row.
///
/// The wordmark is set in `AppType.wordmark` — Michroma — not in the display
/// serif. It is the app's mark, and the mark does not move when the interface
/// typeface does; the intro traces the same letterform.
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

/// The balance, as the reference's "Credits" pill: a label and the figure in a
/// filled circle, rather than a glyph and a number.
struct CreditsPill: View {
    let credits: Int
    var action: () -> Void

    var body: some View {
        Button {
            Haptics.tap()
            action()
        } label: {
            HStack(spacing: 8) {
                Text("Credits")
                    .font(.appFootnote)
                    .foregroundStyle(Palette.textSecondary)
                Text("\(credits)")
                    .font(.numeric(13, weight: .semibold))
                    .foregroundStyle(Palette.canvas)
                    .frame(minWidth: 28, minHeight: 28)
                    .background(Circle().fill(Palette.textPrimary))
            }
            .padding(.leading, 14)
            .padding(.trailing, 4)
            .padding(.vertical, 4)
            .background(Capsule(style: .continuous).fill(Palette.cardSunken))
        }
        .buttonStyle(PressableButtonStyle(scale: 0.95, haptic: false))
        .accessibilityLabel("\(credits) coins")
        .accessibilityHint("Shows how coins are earned")
    }
}

// MARK: - Focus card

/// What to work on next, and a way to start.
///
/// This replaced an assistant card lifted from the reference — "How can I help
/// you?" over two route pills. It looked the part and did not fit the app.
/// One pill went to the Library, which is a list; the other said "AI coach"
/// and routed to a section that only renders `if store.ai.isUsable`, so on a
/// phone without Apple Intelligence and without the downloaded model it landed
/// on a screen with no AI on it. A card whose job is to offer help should not
/// be the thing that over-promises.
///
/// What a DECA student actually needs on opening the app is the indicator they
/// are weakest at, because indicators are what the exam is built from. So that
/// is what this carries: the code, what it means, how far along it is, and one
/// button that drills it.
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
                // Was a `MetalOrb`. Same metal, cut to the shape this activity
                // owns — a sphere is what every app puts an icon in, and it
                // was the one thing on the home screen saying nothing.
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

/// A tall card with its label inside, at the bottom — the pair the reference
/// runs under "Today's berries".
///
/// Text sits *on* the card rather than beneath it, which is the opposite of
/// `BrowseCard` and deliberate: these two are the screen's features, so they
/// carry a wash strong enough to read as artwork and the label sits over it.
/// The wash behind a feature card.
///
/// This was two generated PNGs — soft organic blooms, meant to stand in for the
/// reference's blurred photograph. They were the wrong answer twice over. They
/// read as random smudges rather than as anything, and being **raster** they
/// could not respond to the colour scheme: in light mode two near-black slabs
/// sat on a pale blue page, which is what a photograph would do and not what a
/// panel should.
///
/// Three flat stops on a diagonal instead. Light comes from the top-right,
/// which is where `MetalTone` puts its specular, and the darkest stop is at the
/// bottom where the label sits — so the gradient does the scrim's job as well
/// as its own. Vector, so it is sharp at any size and costs no asset.
///
/// Measured: white on the bottom stop is 9.38:1 on `.sky` and 15.76:1 on
/// `.deep`, the 70% eyebrow still clears 5.48:1, the two cards differ 1.82:1 at
/// their top stop, and each travels 3.39x and 3.12x top to bottom — under about
/// 2x a three-stop gradient reads as a flat fill.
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

struct FeatureCard: View {
    let eyebrow: String
    let title: String
    let systemImage: String
    /// Which of the two pieces of card art sits under the label. They are the
    /// two halves of the palette's pair, so a screen showing both shows the
    /// whole identity at once.
    var art: CardArt = .deep
    var action: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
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
                    .minimumScaleFactor(0.65)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .frame(height: 210)
            .background {
                ZStack {
                    LinearGradient(colors: [art.highlight, art.middle, art.base],
                                   startPoint: .topTrailing, endPoint: .bottomLeading)

                    // The card's own glyph, oversized and bled off the corner.
                    // It is the one mark that is *about* this card, so it is
                    // the honest thing to texture with — and being ordered it
                    // reads as depth rather than as noise, which is exactly
                    // what the blooms failed at. Faint enough to stay texture:
                    // at much above 0.12 it competes with the 19pt glyph above
                    // and the card looks like it has two icons.
                    GeometryReader { geo in
                        Image(systemName: systemImage)
                            .font(.system(size: geo.size.width * 0.95, weight: .light))
                            .foregroundStyle(.white.opacity(0.11))
                            .offset(x: geo.size.width * 0.34, y: -geo.size.width * 0.18)
                            // A slow breath, so the pair is never quite still.
                            // It is a transform on an already-rasterised glyph,
                            // so it costs a transform and no redraw — the same
                            // rule the browse-card drift and the streak flame
                            // are built on. 9s and 4% is under the threshold
                            // where it reads as something happening; it reads
                            // as the card being alive.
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
/// rest are plain text with no container at all. Not a segmented control — the
/// unselected options have no chrome to sit in.
struct TextSegments<Value: Hashable>: View {
    let options: [Value]
    @Binding var selection: Value
    let label: (Value) -> String

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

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

// MARK: - Stat card with a gradient track

/// The reference's steps card: a quiet line, a title, a large figure with its
/// unit, a gradient track, and two small links.
///
/// The track's gradient runs accent → a cool violet, which is the one place the
/// design uses two hues at once. It is legible as a *level* rather than as a
/// category, which is why a gradient is allowed here and not on a bar chart.
struct TrackStatCard: View {
    let eyebrow: String
    let title: String
    let value: String
    let unit: String
    /// 0…1.
    let progress: Double
    let footnote: String
    let actionTitle: String
    var action: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .lastTextBaseline) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(eyebrow)
                        .font(.appCaption)
                        .foregroundStyle(Palette.textSecondary)
                    Text(title)
                        .font(.appBodyMedium)
                        .foregroundStyle(Palette.textPrimary)
                }
                Spacer(minLength: 10)
                HStack(alignment: .lastTextBaseline, spacing: 5) {
                    Text(value)
                        .font(.appDisplay(30))
                        .foregroundStyle(Palette.textPrimary)
                    Text(unit)
                        .font(.appFootnote)
                        .foregroundStyle(Palette.textSecondary)
                }
            }

            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(Palette.cardRaised)
                    Capsule()
                        // Was accent -> violet. Violet is not in the five, and
                        // the gradient was only ever there so the fill reads as
                        // travelling rather than as a block. Accent -> emphasis
                        // does that with two colours the palette already has.
                        .fill(LinearGradient(colors: [Palette.accent, Palette.emphasis],
                                             startPoint: .leading, endPoint: .trailing))
                        .frame(width: max(10, geo.size.width * min(max(progress, 0), 1)))
                }
            }
            .frame(height: 10)

            HStack {
                Text(footnote)
                    .font(.appCaption)
                    .foregroundStyle(Palette.textSecondary)
                Spacer(minLength: 8)
                Button {
                    Haptics.tap()
                    action()
                } label: {
                    Text(actionTitle)
                        .font(.appCaption)
                        .underline()
                        .foregroundStyle(Palette.textPrimary)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(17)
        .background(
            RoundedRectangle(cornerRadius: 26, style: .continuous).fill(Palette.card)
        )
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Day chips

/// A scrolling row of day pills, the current one ringed in the accent.
struct DayChipRow: View {
    let days: Int
    let current: Int
    var onSelect: (Int) -> Void = { _ in }

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 9) {
                ForEach(1...max(1, days), id: \.self) { day in
                    let active = day == current
                    Button {
                        Haptics.select()
                        onSelect(day)
                    } label: {
                        VStack(spacing: 0) {
                            Text("Day")
                                .font(.appCaption)
                                .foregroundStyle(Palette.textSecondary)
                            Text("\(day)")
                                .font(.appDisplay(20))
                                .foregroundStyle(active ? Palette.accent : Palette.textPrimary)
                        }
                        .frame(width: 58, height: 66)
                        .background(
                            Capsule(style: .continuous).fill(Palette.cardSunken)
                        )
                        .overlay {
                            if active {
                                Capsule(style: .continuous)
                                    .strokeBorder(Palette.accent, lineWidth: 1.5)
                            }
                        }
                    }
                    .buttonStyle(PressableButtonStyle(scale: 0.94, haptic: false))
                    .accessibilityLabel("Day \(day)")
                    .accessibilityAddTraits(active ? [.isButton, .isSelected] : .isButton)
                }
            }
            .padding(.horizontal, 2)
        }
    }
}

/// Centred label with a hairline running out to each margin.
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
            .padding(.horizontal, 17)
            .padding(.vertical, 17)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 24, style: .continuous).fill(Palette.card)
            )
        }
        .buttonStyle(PressableButtonStyle(scale: 0.99, haptic: false))
        .accessibilityAddTraits(isDone ? [.isButton, .isSelected] : .isButton)
    }
}
