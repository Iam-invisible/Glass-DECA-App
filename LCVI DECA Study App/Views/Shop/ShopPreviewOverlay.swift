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
                .padding(.vertical, 14)
                .background(
                    RoundedRectangle(cornerRadius: Metrics.controlRadius, style: .continuous)
                        .fill(Palette.cardSunken)
                )

            action
        }
        .appCard(padding: 18)
    }

    @ViewBuilder
    private var action: some View {
        if owned, item.kind == .companion {
            // Keep the preview open while toggling the companion.
            VStack(spacing: 9) {
                Button { onUse() } label: {
                    label(selected ? "Turn off" : "Turn on",
                          symbol: selected ? "moon.zzz.fill" : "sparkles",
                          tint: selected ? Palette.textSecondary : Palette.accent,
                          filled: !selected)
                }
                .buttonStyle(PressableButtonStyle(haptic: false))

                Text(selected ? "Shown on every screen and reacts to your answers."
                              : "Off. You still own it and can turn it on again at any time.")
                    .font(.appCaption)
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
                    .font(.appCaption)
                    .foregroundStyle(Palette.textSecondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
        } else if selected {
            label("In use", symbol: "checkmark", tint: Palette.textSecondary, filled: false)
        } else if owned {
            Button { onUse(); close() } label: {
                label("Use this", symbol: "arrow.up.forward", tint: Palette.accent, filled: true)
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
                .padding(.vertical, 13)
                .background(Capsule().fill(affordable ? Palette.textPrimary : Palette.cardSunken))
            }
            .buttonStyle(PressableButtonStyle(haptic: false))
            .accessibilityLabel("Buy for \(item.price) coins")

            if !affordable {
                // Show the shortfall as well as the price. "You need 240 more" is
                // actionable in a way that a greyed-out button is not.
                Text("You need \(item.price - coins) more. Answer questions to earn them.")
                    .font(.appCaption)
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
        .foregroundStyle(filled ? Palette.card : tint)
        .frame(maxWidth: .infinity)
        .padding(.vertical, 13)
        .background(Capsule().fill(filled ? tint : Palette.cardSunken))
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
    /// Where the Liquid preview is seen from. Starts at the student's own
    /// setting and only changes the preview; the setting is in Settings.
    @State private var poolView: PoolView?
    @EnvironmentObject private var store: AppStore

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
            .clipShape(RoundedRectangle(cornerRadius: Metrics.cardRadius, style: .continuous))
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
        let style = IntroStyle(itemID: item.id) ?? .classic
        return VStack(spacing: 12) {
            if style == .serif {
                SerifReveal(playToken: introPlays)
            } else if style == .liquid {
                PoolReveal(playToken: introPlays, view: shownPoolView)
                AppSegmentedPicker("View",
                                   selection: Binding(get: { shownPoolView }, set: { poolView = $0 }),
                                   options: PoolView.allCases) { $0.title }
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
                .foregroundStyle(Palette.accent)
                .padding(.horizontal, 18)
                .padding(.vertical, 10)
                .background(Capsule().fill(Palette.accentSoft))
            }
            .buttonStyle(PressableButtonStyle(haptic: false))

            Text(introCaption(style))
                .font(.appCaption)
                .foregroundStyle(Palette.textSecondary)
        }
    }

    private var shownPoolView: PoolView { poolView ?? store.settings.poolView }

    private func introCaption(_ style: IntroStyle) -> String {
        switch style {
        case .classic: return "Traced, then filled as glass."
        case .script:  return "Written out, then flooded as glass."
        case .serif:   return "Rises out of a line, and the line becomes the full stop."
        case .liquid:  return "\(shownPoolView.detail) Choose the view in Settings, under Appearance."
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
                .font(.appCaption)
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
            .foregroundStyle(Palette.accent)
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(Capsule().fill(Palette.accentSoft))
            .hitTarget()
        }
        .buttonStyle(PressableButtonStyle(haptic: false))
        .accessibilityLabel("Play the \(title.lowercased()) sound")
    }

    // MARK: Themes

    /// A small screen in the theme's own palette: its page and card, its text,
    /// a ring, a button and a chip in its accent, a flag in its `emphasis`,
    /// and a selected answer in the colour it really marks with. A theme is
    /// the whole palette, so a swatch of the accent alone would undersell it.
    private var themePreview: some View {
        let theme = AccentTheme(itemID: item.id)
        return VStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 14) {
                    ProgressRing(progress: 0.7, lineWidth: 6, tint: theme.accent, track: theme.cardSunken)
                        .frame(width: 46, height: 46)
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Practice")
                            .font(.appTileTitle)
                            .foregroundStyle(theme.textPrimary)
                        Text("7 of 10 today")
                            .font(.appCaption)
                            .foregroundStyle(theme.textSecondary)
                    }
                    Spacer(minLength: 0)
                    Image(systemName: "bookmark.fill")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(theme.emphasis)
                }
                HStack(spacing: 8) {
                    Text("Practise")
                        .font(.appCaptionBold)
                        .foregroundStyle(theme.canvas)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 8)
                        .background(Capsule().fill(theme.accent))
                    Text("20 due")
                        .font(.appCaption.weight(.semibold))
                        .foregroundStyle(theme.accent)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(Capsule().fill(theme.accentSoft))
                }
                HStack(spacing: 10) {
                    Text("Selected answer")
                        .font(.appFootnote.weight(.semibold))
                        .foregroundStyle(theme.textPrimary)
                    Spacer(minLength: 0)
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 18))
                        .foregroundStyle(theme.markAccent)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .background(
                    RoundedRectangle(cornerRadius: Metrics.controlRadius, style: .continuous)
                        .fill(theme.markAccentSoft)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: Metrics.controlRadius, style: .continuous)
                        .strokeBorder(theme.markAccent, lineWidth: 2)
                )
            }
            .padding(16)
            .background(
                RoundedRectangle(cornerRadius: Metrics.controlRadius + 4, style: .continuous)
                    .fill(theme.card)
                    .shadow(color: theme.shadow.opacity(0.08), radius: 12, y: 4)
            )
            .padding(14)
            .frame(maxWidth: 280)
            .background(
                RoundedRectangle(cornerRadius: Metrics.cardRadius, style: .continuous)
                    .fill(theme.canvas)
            )
            .overlay(
                RoundedRectangle(cornerRadius: Metrics.cardRadius, style: .continuous)
                    .strokeBorder(theme.stroke, lineWidth: 1)
            )

            if theme.mutesMarks {
                Text("Scores and chosen answers stay muted, so they never look like correct or wrong.")
                    .font(.appCaption)
                    .foregroundStyle(Palette.textSecondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: 260)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Preview of \(item.name): the page, a card, text, a button and a selected answer in this theme"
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
/// Shop carries a preview rendered from the same Michroma G artwork.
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
