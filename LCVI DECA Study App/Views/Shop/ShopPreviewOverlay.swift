//
//  ShopPreviewOverlay.swift
//  LCVI DECA Study App
//
//  Full-screen preview shown before buying or selecting a shop item.
//

import SwiftUI

struct ShopPreviewOverlay: View {
    let item: AppCosmeticItem
    let owned: Bool
    let selected: Bool
    let coins: Int
    let onBuy: () -> Void
    let onUse: () -> Void
    let onClose: () -> Void

    @Environment(\.glassReduceMotion) private var reduceMotion
    @Environment(\.glassReduceTransparency) private var reduceTransparency
    @State private var shown = false
    @State private var denied = false
    @State private var shake: CGFloat = 0

    private var affordable: Bool { coins >= item.price }

    var body: some View {
        ZStack {
            Rectangle()
                // Matches CoinGuideOverlay; same kind of interruption, so the
                // same answer to the same setting.
                .fill(reduceTransparency
                      ? AnyShapeStyle(Palette.canvas)
                      : AnyShapeStyle(.ultraThinMaterial))
                .overlay(Palette.shadow.opacity(0.28))
                .ignoresSafeArea()
                .onTapGesture { close() }
                .accessibilityLabel("Close")
                .accessibilityAddTraits(.isButton)

            fittedCard
                .scaleEffect(shown || reduceMotion ? 1 : 0.94)
                .opacity(shown ? 1 : 0)
                .modifier(RefusalShake(progress: denied ? shake : 0))
        }
        // Modal to VoiceOver, like the other overlays, with the standard
        // two-finger scrub to close it.
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
        .accessibilityAction(.escape) { close() }
        .onAppear { withAnimation(reduceMotion ? nil : Motion.bouncy) { shown = true } }
    }

    /// At the accessibility sizes the card can outgrow the screen, which
    /// pushes the buttons off it and leaves no dim to tap. There it scrolls,
    /// and carries a close button of its own, since the dim behind a scroll
    /// view takes no taps. Below those sizes nothing changes.
    private var fittedCard: some View {
        AXGate { isAX in
            if isAX {
                GeometryReader { geo in
                    ScrollView {
                        VStack(spacing: Metrics.stackSpacing) {
                            card
                            Button { close() } label: {
                                Text("Close")
                                    .font(.appHeadline)
                                    .foregroundStyle(Palette.textPrimary)
                                    .padding(.horizontal, 24)
                                    .padding(.vertical, 12)
                                    .background(Capsule().fill(Palette.card))
                                    .hitTarget()
                            }
                            .buttonStyle(PressableButtonStyle(haptic: false))
                        }
                        .padding(.horizontal, Metrics.gutter)
                        .padding(.vertical, 24)
                        .frame(maxWidth: .infinity, minHeight: geo.size.height)
                    }
                }
            } else {
                card.padding(.horizontal, Metrics.gutter)
            }
        }
    }

    /// A ground or a theme fills the preview itself, so it needs no plate.
    private var framed: Bool { item.kind == .background || item.kind == .theme }

    private var card: some View {
        VStack(alignment: .leading,
               spacing: item.kind == .icon ? Metrics.headerGap : Metrics.stackSpacing) {
            VStack(alignment: .leading, spacing: 3) {
                Text(item.name)
                    .font(.appTitle)
                    .foregroundStyle(Palette.textPrimary)
                if item.kind != .icon {
                    Text(item.detail)
                        .font(.appFootnote)
                        .foregroundStyle(Palette.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            ShopPreview(item: item)
                .frame(maxWidth: .infinity)
                .padding(.vertical, framed ? 0 : 18)
                .background {
                    // An intro plays on the same blue it opens the app with.
                    if item.kind == .intro {
                        HeroBackground()
                    } else if !framed {
                        Palette.cardSunken
                    }
                }
                .clipShape(RoundedRectangle(cornerRadius: Metrics.controlRadius, style: .continuous))

            action
        }
        .appCard(padding: 20)
    }

    @ViewBuilder
    private var action: some View {
        if owned, item.kind == .companion {
            // Keep the preview open while toggling the companion.
            VStack(spacing: 9) {
                Button { onUse() } label: {
                    label(selected ? "Turn off" : "Turn on",
                          symbol: selected ? "moon.zzz.fill" : "sparkles",
                          tint: Palette.textPrimary,
                          filled: !selected)
                }
                .buttonStyle(PressableButtonStyle(haptic: false))

                Text(selected ? "Shown on every screen and reacts to your answers."
                              : "Off. You still own it and can turn it on again at any time.")
                    .font(.appFootnote)
                    .foregroundStyle(Palette.textSecondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
        } else if owned, item.isPack {
            // The card stays open after a pack is bought, to show what it
            // unlocked. A pack is never "used" itself; its icons are, and
            // offering "Use this" here stored the pack as the icon.
            VStack(spacing: 9) {
                label("Unlocked", symbol: "checkmark", tint: Palette.textSecondary, filled: false)
                Text("Its icons are now in the App icons list. Tap one there to use it.")
                    .font(.appFootnote)
                    .foregroundStyle(Palette.textSecondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
        } else if selected {
            label("In use", symbol: "checkmark", tint: Palette.textSecondary, filled: false)
        } else if owned {
            Button { onUse(); close() } label: {
                label("Use this", symbol: "checkmark", tint: Palette.textPrimary, filled: true)
            }
            .buttonStyle(PressableButtonStyle(haptic: false))
        } else {
            Button {
                guard affordable else { return refuse() }
                onBuy()
            } label: {
                HStack(spacing: 7) {
                    Image(systemName: "circle.hexagongrid.fill")
                        .font(.system(size: 13, weight: .bold))
                        .decorative()
                    Text("Buy for \(item.price)")
                        .font(.appHeadline)
                        .monospacedDigit()
                }
                .foregroundStyle(affordable ? Palette.canvas : Palette.textSecondary)
                .frame(maxWidth: .infinity)
                .relaxedFrame(height: 58)
                .background(Capsule(style: .continuous).fill(affordable ? Palette.textPrimary : Palette.cardSunken))
            }
            .buttonStyle(PressableButtonStyle(haptic: false))
            .accessibilityLabel("Buy for \(item.price) coins")

            if !affordable {
                // Show the shortfall as well as the price. "You need 240 more" is
                // actionable in a way that a greyed-out button is not.
                Text("You need \(item.price - coins) more. Answer questions to earn them.")
                    .font(.appFootnote)
                    .foregroundStyle(Palette.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func label(_ text: String, symbol: String, tint: Color, filled: Bool) -> some View {
        HStack(spacing: 7) {
            Image(systemName: symbol).font(.system(size: 13, weight: .bold))
            Text(text).font(.appHeadline)
        }
        .foregroundStyle(filled ? Palette.canvas : tint)
        .frame(maxWidth: .infinity)
        .relaxedFrame(height: 58)
        .background(Capsule(style: .continuous).fill(filled ? tint : Palette.cardSunken))
    }

    private func refuse() {
        Haptics.warning()
        guard !reduceMotion else { return }
        denied = true
        shake = 0
        withAnimation(.linear(duration: 0.55)) { shake = 1 }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.55) { denied = false }
    }

    private func close() {
        Haptics.tap()
        withAnimation(reduceMotion ? nil : Motion.quick) { shown = false }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.16, execute: onClose)
    }
}

// MARK: - The preview itself

/// One real sample per category. Nothing here is a stand-in.
struct ShopPreview: View {
    let item: AppCosmeticItem

    /// Bumped to replay the intro reveal. A counter rather than a flag, because
    /// the animation has to restart even when it is already sitting at the end.
    @State private var introPlays = 0

    var body: some View {
        switch item.kind {
        case .icon:       iconPreview
        case .background: backgroundPreview
        case .theme:      themePreview
        case .intro:      introPreview
        case .sound:      soundPreview
        case .companion:  companionPreview
        }
    }

    // MARK: Backgrounds

    /// The real ground, with a real card on it.
    ///
    /// Includes a card and both text roles so the student can judge contrast.
    private var backgroundPreview: some View {
        let background = AppBackground.from(itemID: item.id)
        return AmbientPreview(background: background)
            .frame(height: 210)
            .overlay {
                VStack(alignment: .leading, spacing: 7) {
                    Text("Marketing")
                        .font(.appTileTitle)
                        .foregroundStyle(Palette.textPrimary)
                    Text("Explain the role of situation analysis in the marketing planning process")
                        .font(.appFootnote)
                        .foregroundStyle(Palette.textSecondary)
                        .lineSpacing(2)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .appCard()
                .padding(.horizontal, 22)
            }
    }

    // MARK: Icons

    @ViewBuilder
    private var iconPreview: some View {
        if item.isPack {
            HStack(spacing: 12) {
                ForEach(item.unlocks, id: \.self) { id in
                    AppIconTile(id: id, side: 62)
                }
            }
        } else {
            VStack(spacing: 9) {
                AppIconTile(id: item.id, side: 96)
                Text("Glass")
                    .font(.appSans(11, weight: .medium))
                    .foregroundStyle(Palette.textSecondary)
            }
        }
    }

    // MARK: Intros

    /// Plays the intro at preview size with a replay control.
    private var introPreview: some View {
        let style = IntroStyle(itemID: item.id) ?? .standard
        return VStack(spacing: 12) {
            if style == .logo {
                LogoReveal(playToken: introPlays)
            } else if style == .serif {
                SerifReveal(playToken: introPlays)
            } else if style == .liquid {
                PoolReveal(playToken: introPlays)
            } else {
                IntroReveal(isScript: style == .script, playToken: introPlays)
            }

            Button {
                Haptics.tap()
                introPlays += 1
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "arrow.counterclockwise")
                        .font(.system(size: 15, weight: .semibold))
                    Text("Play again")
                        .font(.appBodyMedium)
                }
                .foregroundStyle(Palette.heroInk)
                .padding(.horizontal, 20)
                .relaxedFrame(height: 46)
                .background(Capsule(style: .continuous).fill(.white))
            }
            .buttonStyle(PressableButtonStyle(haptic: false))

            Text(introCaption(style))
                .font(.appFootnote)
                .foregroundStyle(Palette.heroText)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 20)
        }
    }

    private func introCaption(_ style: IntroStyle) -> String {
        switch style {
        case .logo:    return "The logo rises as solid blocks, then the cuts give it its shape."
        case .classic: return "Traced, then filled as glass."
        case .script:  return "Written out, then flooded as glass."
        case .serif:   return "Rises out of a line, and the line becomes the full stop."
        case .liquid:  return "The word rises out of a pool of liquid and drips back into it."
        }
    }

    // MARK: Sounds

    /// All three of a pack's sounds, one button each, because a pack is
    /// three sounds and the wrong-answer one is the one a student hears most
    /// on a hard day. The intro keeps the default in every pack, so it is not
    /// offered here.
    private var soundPreview: some View {
        VStack(spacing: 12) {
            // A row where it fits and a column where it does not. On an
            // iPhone 8 the row leaves about 6pt spare at default text size, so
            // any larger size needs the column; `ViewThatFits` measures rather
            // than guessing where that line falls.
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 8) { soundButtons }
                VStack(spacing: 8) { soundButtons }
            }
            Text("Tap to hear each sound.")
                .font(.appFootnote)
                .foregroundStyle(Palette.textSecondary)
        }
    }

    @ViewBuilder
    private var soundButtons: some View {
        soundButton("Correct", symbol: "checkmark", effect: .correct)
        soundButton("Wrong", symbol: "xmark", effect: .wrong)
        soundButton("Badge", symbol: "star.fill", effect: .celebration)
    }

    private func soundButton(_ title: String, symbol: String,
                             effect: SoundEffects.Effect) -> some View {
        Button {
            Haptics.tap()
            SoundEffects.preview(pack: item.id, effect: effect)
        } label: {
            HStack(spacing: 6) {
                Image(systemName: symbol)
                    .font(.system(size: 13, weight: .bold))
                    .decorative()
                Text(title)
                    .font(.appFootnote.weight(.semibold))
                    .lineLimit(1)
            }
            .foregroundStyle(Palette.textPrimary)
            .padding(.horizontal, 14)
            .relaxedFrame(height: 46)
            .background(Capsule(style: .continuous).fill(Palette.card))
        }
        .buttonStyle(PressableButtonStyle(haptic: false))
        .accessibilityLabel("Play the \(title.lowercased()) sound")
    }

    // MARK: Themes

    /// Today, small, in the theme's own palette: its blue top with a figure,
    /// ticks and a white button, then a card holding a flag and an answer in
    /// the colour it really marks with. A theme is the whole palette, so a
    /// swatch of the accent alone would undersell it.
    private var themePreview: some View {
        let theme = AccentTheme(itemID: item.id)
        return VStack(spacing: 10) {
            VStack(spacing: 6) {
                VStack(alignment: .leading, spacing: 10) {
                    TwoTone(value: "7", unit: "/10", size: 44, ink: .white, quiet: theme.heroQuiet)
                    TickRow(progress: 0.7, lit: .white, unlit: theme.heroQuiet.opacity(0.42), height: 14)
                    Text("Practise")
                        .font(.appFootnote.weight(.semibold))
                        .foregroundStyle(Palette.heroInk)
                        .frame(maxWidth: .infinity)
                        .frame(height: 38)
                        .background(Capsule(style: .continuous).fill(.white))
                        .padding(.top, 4)
                }
                .padding(18)
                .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(theme.heroGradient))

                VStack(spacing: 10) {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Saved question")
                                .font(.appCallout.weight(.medium))
                                .foregroundStyle(theme.textPrimary)
                            Text("Marketing")
                                .font(.appFootnote)
                                .foregroundStyle(theme.textSecondary)
                        }
                        Spacer(minLength: 0)
                        Image(systemName: "bookmark.fill")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(theme.emphasis)
                    }
                    Text("Your answer")
                        .font(.appFootnote.weight(.semibold))
                        .foregroundStyle(theme.mutesMarks ? theme.canvas : .white)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 14)
                        .frame(height: 40)
                        .background(RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(theme.mutesMarks ? theme.markAccent : theme.heroBright))
                }
                .padding(14)
                .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(theme.card))
            }
            .padding(6)
            .background(theme.canvas)
            .overlay(
                RoundedRectangle(cornerRadius: Metrics.controlRadius, style: .continuous)
                    .strokeBorder(theme.stroke, lineWidth: 1)
            )
            .clipShape(RoundedRectangle(cornerRadius: Metrics.controlRadius, style: .continuous))

            if theme.mutesMarks {
                Text("Scores and chosen answers stay muted, so they never look like correct or wrong.")
                    .font(.appFootnote)
                    .foregroundStyle(Palette.textSecondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: 260)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Preview of \(item.name): the top of a page, a card and a chosen answer in this theme"
                            + (theme.mutesMarks ? ". Scores and chosen answers stay muted." : "."))
    }

    // MARK: Companion

    private var companionPreview: some View {
        HStack(spacing: 14) {
            ForEach([BunnyMood.happy, .starstruck, .thinking, .no], id: \.self) { mood in
                if let ui = UIImage(named: mood.imageName) {
                    Image(uiImage: ui).resizable().scaledToFit().frame(height: 46)
                }
            }
        }
    }
}

// MARK: - Icon tile

/// A real app icon, masked the way iOS masks it.
///
/// The default has no alternate file (the asset catalog owns it), so the
/// Shop carries a preview drawn by `Scripts/build_app_icon.swift`.
struct AppIconTile: View {
    let id: String
    var side: CGFloat = 62

    var body: some View {
        Group {
            if let ui = Self.image(for: id) {
                Image(uiImage: ui).resizable().scaledToFill()
            } else {
                Rectangle().fill(Palette.cardSunken)
            }
        }
        .frame(width: side, height: side)
        // 22.37% of the width is Apple's continuous-corner icon mask.
        .clipShape(RoundedRectangle(cornerRadius: side * 0.2237, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: side * 0.2237, style: .continuous)
                .strokeBorder(.white.opacity(0.16), lineWidth: 0.5)
        )
    }

    static func image(for id: String) -> UIImage? {
        guard id != "icon.default" else {
            return UIImage(named: "AppIconDefaultPreview") ?? primaryIcon()
        }
        return UIImage(named: id)
    }

    private static func primaryIcon() -> UIImage? {
        guard let icons = Bundle.main.infoDictionary?["CFBundleIcons"] as? [String: Any],
              let primary = icons["CFBundlePrimaryIcon"] as? [String: Any],
              let files = primary["CFBundleIconFiles"] as? [String],
              let name = files.last else { return nil }
        return UIImage(named: name)
    }
}
