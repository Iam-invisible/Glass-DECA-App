//
//  ShopView.swift
//  LCVI DECA Study App
//
//  Coin shop. `ShopFeatures.hamsterEnabled` hides the hamster catalogue until
//  its artwork ships.
//

import SwiftUI

struct ShopView: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.glassReduceMotion) private var reduceMotion

    @State private var shopTab: ShopTab = .hamster
    @State private var slot: CosmeticSlot = .hair
    @State private var appKind: AppCosmeticKind = .icon
    @State private var deniedItem: String?
    @State private var shake: CGFloat = 0
    /// The item whose preview card is open.
    @State private var previewing: AppCosmeticItem?
    @State private var promoEntry = ""
    @State private var promoResult: String?
    @State private var promoFailed = false
    /// A code that takes coins and items away, waiting for the student to
    /// confirm it.
    @State private var pendingCode: PromoCode?
    @FocusState private var promoFocused: Bool

    private var settings: UserSettings { store.settings }

    enum ShopTab: String, CaseIterable, Identifiable {
        case hamster, app
        var id: String { rawValue }
        var title: String {
            switch self {
            case .hamster: return "Hamster"
            case .app:     return "App"
            }
        }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: Metrics.sectionSpacing) {
                    header.appearIn(0)
                    if ShopFeatures.hamsterEnabled { stage.appearIn(1) }
                    shop.appearIn(2)
                    promoSection.appearIn(3)
                }
                .scrollOffsetProbe()
                .padding(.horizontal, Metrics.gutter)
                .padding(.top, 6)
                .padding(.bottom, 24)
            }
            .reportsScrollOffset()
            .appCanvas()
            .rootScreenChrome()
            .overlay {
                if let item = previewing {
                    ShopPreviewOverlay(item: item,
                                       owned: settings.owns(item),
                                       selected: settings.isSelected(item),
                                       coins: settings.coins,
                                       onBuy: { purchase(item) },
                                       onUse: { use(item) },
                                       onClose: { previewing = nil })
                        .transition(.opacity)
                }
            }
            .animation(reduceMotion ? nil : Motion.quick, value: previewing?.id)
            .alert(pendingCode.map { confirmTitle(for: $0) } ?? "",
                   isPresented: Binding(get: { pendingCode != nil },
                                        set: { if !$0 { pendingCode = nil } }),
                   presenting: pendingCode) { code in
                Button(code == .lockEverything ? "Lock everything" : "Reset", role: .destructive) {
                    applyCode(code.rawValue)
                }
                Button("Cancel", role: .cancel) {}
            } message: { code in
                Text(confirmMessage(for: code))
            }
            .onAppear(perform: repairIconSelection)
        }
    }

    private func purchase(_ item: AppCosmeticItem) {
        guard settings.buy(item) else { return }
        SoundEffects.celebration()
        if item.kind == .icon, !item.isPack { applyIcon(item) }
        store.react(.purchase)
        // Keep packs open to show their contents; close single-item previews.
        if !item.isPack { previewing = nil }
    }

    private func use(_ item: AppCosmeticItem) {
        // A pack is a purchase, not a choice. Its icons are what gets used,
        // and iOS has no alternate icon named after the pack.
        guard !item.isPack else { return }
        // Companions can be off. Other categories always keep one selection.
        if item.kind == .companion {
            settings.toggleCompanion()
            return
        }
        settings.select(item)
        if item.kind == .icon { applyIcon(item) }
    }

    // MARK: - Header

    private var header: some View {
        VStack(spacing: 8) {
            CenteredHeader("Shop")
            Text("Coins come from studying. Nothing here costs money.")
                .font(.appCallout)
                .foregroundStyle(Palette.textSecondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: - Stage

    /// Large hamster preview above its catalogue.
    private var stage: some View {
        VStack(spacing: Metrics.stackSpacing) {
            HamsterAvatar(equipped: settings.equippedCosmetics)
                .frame(maxWidth: 300)
                .padding(.vertical, 8)
                .frame(maxWidth: .infinity)

            if settings.equippedCosmetics.isEmpty {
                Text("Nothing on yet. The shop is just below.")
                    .font(.appFootnote)
                    .foregroundStyle(Palette.textSecondary)
            } else {
                wornRow
            }
        }
        .appCard(padding: 16)
    }

    /// Equipped items; tapping a chip removes it.
    private var wornRow: some View {
        let worn = CosmeticSlot.allCases.compactMap { slot in
            settings.equipped(slot).map { (slot, $0) }
        }
        return FlowRow(spacing: 8) {
            ForEach(worn, id: \.1.id) { pair in
                Button {
                    Haptics.tap()
                    withAnimation(reduceMotion ? nil : Motion.snappy) {
                        settings.unequip(pair.0)
                    }
                } label: {
                    HStack(spacing: 5) {
                        Text(pair.1.name).font(.appCaptionBold)
                        Image(systemName: "xmark")
                            .font(.system(size: 9, weight: .bold))
                    }
                    .foregroundStyle(Palette.textSecondary)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(Capsule().fill(Palette.cardSunken))
                }
                .buttonStyle(PressableButtonStyle(haptic: false))
                .accessibilityLabel("Remove \(pair.1.name)")
            }
        }
    }

    // MARK: - Shop

    /// Hides the catalogue picker when only app cosmetics are available.
    @ViewBuilder
    private var shop: some View {
        if ShopFeatures.hamsterEnabled {
            VStack(alignment: .leading, spacing: Metrics.headerGap) {
                AppSegmentedPicker("Shop section",
                                   selection: $shopTab,
                                   options: ShopTab.allCases,
                                   label: \.title)
                switch shopTab {
                case .hamster: hamsterShop
                case .app:     appShop
                }
            }
        } else {
            appShop
        }
    }

    private var hamsterShop: some View {
        VStack(alignment: .leading, spacing: Metrics.stackSpacing) {
            slotPicker
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 10),
                                GridItem(.flexible(), spacing: 10)],
                      spacing: 10) {
                ForEach(CosmeticCatalogue.items(in: slot)) { item in
                    cosmeticTile(item)
                }
            }
        }
    }

    private var slotPicker: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(CosmeticSlot.allCases) { s in
                    Button {
                        Haptics.select()
                        withAnimation(reduceMotion ? nil : Motion.snappy) { slot = s }
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: s.symbol)
                                .font(.system(size: 11, weight: .semibold))
                                .decorative()
                            Text(s.title).font(.appCaptionBold)
                        }
                        .foregroundStyle(slot == s ? Palette.canvas : Palette.textSecondary)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(
                            Capsule().fill(slot == s ? Palette.textPrimary : Palette.cardSunken)
                        )
                    }
                    .buttonStyle(PressableButtonStyle(haptic: false))
                    .accessibilityAddTraits(slot == s ? [.isSelected, .isButton] : .isButton)
                }
            }
            .padding(.horizontal, 2)
        }
    }

    private func cosmeticTile(_ item: CosmeticItem) -> some View {
        let owned = settings.owns(item)
        let equipped = settings.equipped(item.slot)?.id == item.id
        let affordable = settings.coins >= item.price
        let denied = deniedItem == item.id

        return Button {
            Haptics.tap()
            if owned {
                withAnimation(reduceMotion ? nil : Motion.snappy) { settings.toggleEquip(item) }
            } else if settings.buy(item) {
                SoundEffects.celebration()
                store.react(.purchase)
            } else {
                flashDenied(item.id)
            }
        } label: {
            VStack(spacing: 8) {
                // Show the item on the hamster.
                HamsterAvatar(equipped: [item.slot: item], compact: true)
                    .frame(height: 84)

                Text(item.name)
                    .font(.appCaptionBold)
                    .foregroundStyle(Palette.textPrimary)
                    .lineLimit(1)
                    .axScale(0.75)

                priceLabel(owned: owned, equipped: equipped,
                           price: item.price, affordable: affordable)
            }
            .frame(maxWidth: .infinity)
            .padding(11)
            .background(
                RoundedRectangle(cornerRadius: Metrics.cardRadius, style: .continuous)
                    .fill(equipped ? Palette.accentSoft : Palette.card)
                    .shadow(color: Palette.shadow.opacity(equipped ? 0 : 0.05), radius: 14, y: 6)
            )
            .overlay {
                if equipped {
                    RoundedRectangle(cornerRadius: Metrics.cardRadius, style: .continuous)
                        .strokeBorder(Palette.accent, lineWidth: 2)
                }
            }
            // No fade for an unaffordable item: the price's lock says it, and
            // a faded tile takes its text below readable contrast.
            .modifier(RefusalShake(progress: denied ? shake : 0))
        }
        .buttonStyle(PressableButtonStyle(scale: 0.97, haptic: false))
        .accessibilityLabel(accessibilityLabel(item, owned: owned, equipped: equipped))
    }

    private func accessibilityLabel(_ item: CosmeticItem, owned: Bool, equipped: Bool) -> String {
        if equipped { return "\(item.name), worn. Tap to take off." }
        if owned    { return "\(item.name), owned. Tap to wear." }
        return "\(item.name), \(item.price) coins."
    }

    // MARK: App shop

    private var appShop: some View {
        VStack(alignment: .leading, spacing: Metrics.stackSpacing) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(AppCosmeticKind.allCases) { k in
                        Button {
                            Haptics.select()
                            withAnimation(reduceMotion ? nil : Motion.snappy) { appKind = k }
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: k.symbol)
                                    .font(.system(size: 11, weight: .semibold))
                                    .decorative()
                                Text(k.title).font(.appCaptionBold)
                            }
                            // Use a raised surface for the active filter.
                            .foregroundStyle(appKind == k ? Palette.textPrimary : Palette.textSecondary)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 9)
                            .background(
                                Capsule()
                                    .fill(appKind == k ? Palette.card : Palette.cardSunken)
                                    .shadow(color: Palette.shadow.opacity(appKind == k ? 0.10 : 0),
                                            radius: 8, y: 3)
                            )
                        }
                        .buttonStyle(PressableButtonStyle(haptic: false))
                        // The fill says which catalogue is showing; VoiceOver
                        // needs it said.
                        .accessibilityAddTraits(appKind == k ? [.isSelected, .isButton] : .isButton)
                    }
                }
                .padding(.horizontal, 2)
            }

            VStack(spacing: 10) {
                ForEach(visibleItems(of: appKind)) { item in
                    appTile(item)
                }
            }

            if appKind == .icon {
                Text("iOS confirms each icon change with a short alert.")
                    .font(.appCaption)
                    .foregroundStyle(Palette.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    /// Replaces an owned pack with the items it unlocked.
    private func visibleItems(of kind: AppCosmeticKind) -> [AppCosmeticItem] {
        AppCosmeticCatalogue.items(of: kind).filter { item in
            if item.isPack { return !settings.owns(item) }
            guard item.packMember else { return true }
            guard let pack = AppCosmeticCatalogue.pack(containing: item.id) else { return true }
            return settings.owns(pack)
        }
    }

    /// A theme is its accent, drawn in whichever scheme is showing. Items
    /// that draw their own picture sit on the sunken fill; the rest use their
    /// swatch colour.
    private func swatch(for item: AppCosmeticItem) -> Color {
        switch item.kind {
        case .theme:             return AccentTheme(itemID: item.id).accent
        case .companion, .intro, .sound: return Palette.cardSunken
        default:                 return Color(hex: item.previewHex)
        }
    }

    /// The 46-point preview at the start of a shop row.
    @ViewBuilder
    private func preview(for item: AppCosmeticItem) -> some View {
        if item.isPack {
            PackFan(ids: item.unlocks)
        } else {
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .fill(swatch(for: item))
                .frame(width: 46, height: 46)
                .overlay {
                    if item.kind == .background {
                        // Render the background itself instead of its swatch.
                        AmbientPreview(background: AppBackground.from(itemID: item.id))
                            .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                    } else if item.kind == .companion, let ui = UIImage(named: BunnyMood.happy.imageName) {
                        Image(uiImage: ui)
                            .resizable()
                            .scaledToFit()
                            .padding(4)
                    } else if item.kind == .icon {
                        // Render the bundled icon artwork.
                        AppIconTile(id: item.id, side: 46)
                    } else if item.kind == .sound {
                        Image(systemName: AppCosmeticCatalogue.symbol(forSound: item.id))
                            .font(.system(size: 19, weight: .semibold))
                            .foregroundStyle(Palette.accent)
                            .decorative()
                    } else if item.kind == .intro {
                        // Show the wordmark in the intro's final state.
                        IntroMark(style: IntroStyle(itemID: item.id) ?? .classic)
                    }
                }
                .overlay(
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .strokeBorder(.white.opacity(0.25), lineWidth: 0.5)
                )
        }
    }

    private func appTile(_ item: AppCosmeticItem) -> some View {
        let owned = settings.owns(item)
        let selected = settings.isSelected(item)
        let affordable = settings.coins >= item.price
        let denied = deniedItem == item.id

        return Button {
            Haptics.tap()
            previewing = item
        } label: {
            HStack(spacing: 13) {
                preview(for: item)

                VStack(alignment: .leading, spacing: 3) {
                    Text(item.name)
                        .font(.appBodyMedium)
                        .foregroundStyle(Palette.textPrimary)
                    Text(item.detail)
                        .font(.appCaption)
                        .foregroundStyle(Palette.textSecondary)
                }

                Spacer(minLength: 0)

                // Distinguish an owned but hidden companion from an active one.
                if item.kind == .companion, owned, !selected {
                    Label("Off", systemImage: "moon.zzz.fill")
                        .font(.appCaptionBold)
                        .foregroundStyle(Palette.textSecondary)
                } else {
                    priceLabel(owned: owned, equipped: selected,
                               price: item.price, affordable: affordable)
                }
            }
            .padding(13)
            .background(
                RoundedRectangle(cornerRadius: Metrics.cardRadius, style: .continuous)
                    .fill(selected ? Palette.accentSoft : Palette.card)
                    .shadow(color: Palette.shadow.opacity(selected ? 0 : 0.05), radius: 14, y: 6)
            )
            // Outline the item currently in use.
            .overlay {
                if selected {
                    RoundedRectangle(cornerRadius: Metrics.cardRadius, style: .continuous)
                        .strokeBorder(Palette.accent, lineWidth: 2)
                }
            }
            // No fade for an unaffordable item. It faded the description to
            // about 1.6:1 on nearly every row a new student sees; the price's
            // lock carries "not enough yet" instead.
            .modifier(RefusalShake(progress: denied ? shake : 0))
        }
        .buttonStyle(PressableButtonStyle(scale: 0.99, haptic: false))
    }

    // MARK: - Promo code

    private var promoSection: some View {
        VStack(alignment: .leading, spacing: Metrics.headerGap) {
            SectionHeader(title: "Promo code")

            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 10) {
                    TextField("Enter a code", text: $promoEntry)
                        .textInputAutocapitalization(.characters)
                        .autocorrectionDisabled()
                        .submitLabel(.go)
                        .focused($promoFocused)
                        .onSubmit(redeem)
                        .font(.appBody)
                        .foregroundStyle(Palette.textPrimary)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 11)
                        .background(
                            RoundedRectangle(cornerRadius: Metrics.controlRadius, style: .continuous)
                                .fill(Palette.cardSunken)
                        )
                        .overlay {
                            if promoFailed {
                                RoundedRectangle(cornerRadius: Metrics.controlRadius, style: .continuous)
                                    .strokeBorder(Palette.danger, lineWidth: 2)
                            }
                        }
                        .modifier(RefusalShake(progress: promoFailed ? shake : 0))

                    Button(action: redeem) {
                        Text("Redeem")
                            .font(.appHeadline)
                            .foregroundStyle(promoEntry.isEmpty ? Palette.textTertiary : Palette.canvas)
                            .padding(.horizontal, 18)
                            .padding(.vertical, 12)
                            .background(
                                Capsule().fill(promoEntry.isEmpty ? Palette.cardSunken : Palette.textPrimary)
                            )
                    }
                    .buttonStyle(PressableButtonStyle(haptic: false))
                    .disabled(promoEntry.isEmpty)
                }

                if let promoResult {
                    Label(promoResult, systemImage: promoFailed ? "xmark.circle" : "checkmark.circle")
                        .font(.appFootnote)
                        .foregroundStyle(promoFailed ? Palette.danger : Palette.success)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .appCard(padding: 14)
        }
    }

    private func redeem() {
        promoFocused = false
        // The two codes that take coins and items away ask first. They are
        // effectively public, so a classmate's "try this" must not empty a
        // student's wallet in one tap.
        if let code = PromoCode(entry: promoEntry),
           code == .resetEverything || code == .lockEverything {
            Haptics.warning()
            pendingCode = code
            return
        }
        applyCode(promoEntry)
    }

    private func confirmTitle(for code: PromoCode) -> String {
        code == .lockEverything ? "Lock everything?" : "Reset the Shop?"
    }

    /// Names what goes, with the student's own balance, before anything does.
    private func confirmMessage(for code: PromoCode) -> String {
        let coins = settings.coins
        let lost = coins == 0
            ? "every item you bought"
            : "your \(coins.formatted()) \(coins == 1 ? "coin" : "coins") and every item you bought"
        var message = "This removes \(lost), and they do not come back."
        if code == .lockEverything {
            message += " It also locks every achievement, even ones you earned by studying. Your next finished session earns back the ones your record supports."
        } else if !settings.promoAchievementCodes.isEmpty {
            message += " Achievements added by GLASSUNLOCK are locked again."
        }
        return message
    }

    private func applyCode(_ entry: String) {
        if let code = settings.redeem(entry) {
            #if DEBUG
            // The Core Data half of the preview code. Runs after `redeem` so
            // the seed sees the cluster and event it just set.
            if code == .previewState { store.applyPreviewSeed() }
            #endif
            // The achievement half lives in Core Data, which `UserSettings`
            // cannot reach, the same split as the preview code above.
            // Two checks rather than a switch: Release has no preview case, so
            // a switch's `default` would be unreachable there and warn.
            if code == .unlockEverything { store.applyUnlockCode() }
            if code == .resetEverything { store.applyResetCode() }
            if code == .lockEverything { store.applyLockCode() }
            promoFailed = false
            promoResult = code.confirmation
            promoEntry = ""
            Haptics.success()
            SoundEffects.celebration()
            store.react(.purchase)
        } else {
            promoFailed = true
            promoResult = "That code is not recognised."
            Haptics.warning()
            guard !reduceMotion else { return }
            shake = 0
            withAnimation(.linear(duration: 0.55)) { shake = 1 }
        }
    }

    // MARK: - Shared bits

    @ViewBuilder
    private func priceLabel(owned: Bool, equipped: Bool, price: Int, affordable: Bool) -> some View {
        if equipped {
            Label("On", systemImage: "checkmark")
                .font(.appCaptionBold)
                .foregroundStyle(Palette.accent)
        } else if owned {
            Text("Owned")
                .font(.appCaptionBold)
                .foregroundStyle(Palette.textSecondary)
        } else {
            HStack(spacing: 4) {
                // Out of reach is a shape as well as a colour, so it survives
                // Differentiate Without Color and needs no fade.
                if !affordable {
                    Image(systemName: "lock.fill")
                        .font(.system(size: 9, weight: .bold))
                }
                Image(systemName: "circle.hexagongrid.fill")
                    .font(.system(size: 10, weight: .bold))
                Text("\(price)").font(.appCaptionBold).monospacedDigit()
            }
            .foregroundStyle(affordable ? Palette.emphasis : Palette.textSecondary)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(affordable ? "\(price) coins" : "\(price) coins, not enough yet")
        }
    }

    /// Shakes the item when the balance is too low.
    private func flashDenied(_ id: String) {
        Haptics.warning()
        store.react(.cantAfford)
        guard !reduceMotion else { return }
        // The modifier supplies the decay curve, so this progress stays linear.
        deniedItem = id
        shake = 0
        withAnimation(.linear(duration: 0.55)) { shake = 1 }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.55) {
            if deniedItem == id { deniedItem = nil }
        }
    }

    /// Alternate icons need the names in `CFBundleAlternateIcons` and the files
    /// in the bundle. A failure here is silent on purpose: iOS refuses on some
    /// configurations, and a student who bought a skin should not be shown a
    /// system error for it.
    private func applyIcon(_ item: AppCosmeticItem) {
        guard UIApplication.shared.supportsAlternateIcons, !item.isPack else { return }
        let name: String? = item.isDefault ? nil : item.id
        UIApplication.shared.setAlternateIconName(name) { _ in }
    }

    /// An earlier build let an owned pack's card "use" the pack, which stored
    /// the pack's id as the icon and changed nothing, so no icon read as in
    /// use. Point the selection back at the icon iOS is actually showing.
    private func repairIconSelection() {
        guard AppCosmeticCatalogue.item(id: settings.appIconID)?.isPack == true else { return }
        settings.appIconID = UIApplication.shared.alternateIconName ?? "icon.default"
    }
}

// MARK: - Flow layout

/// Wraps chips onto as many lines as they need. `LazyVGrid` cannot do this —
/// it wants fixed columns, and these are text-width.
struct FlowRow<Content: View>: View {
    var spacing: CGFloat = 8
    @ViewBuilder var content: Content

    var body: some View {
        if #available(iOS 16.0, *) {
            FlowLayout(spacing: spacing) { content }
        } else {
            HStack(spacing: spacing) { content }
        }
    }
}

@available(iOS 16.0, *)
struct FlowLayout: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? .infinity
        var x: CGFloat = 0, y: CGFloat = 0, lineHeight: CGFloat = 0
        for view in subviews {
            let size = view.sizeThatFits(.unspecified)
            if x + size.width > width, x > 0 {
                x = 0; y += lineHeight + spacing; lineHeight = 0
            }
            x += size.width + spacing
            lineHeight = max(lineHeight, size.height)
        }
        return CGSize(width: width == .infinity ? x : width, height: y + lineHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX, y = bounds.minY, lineHeight: CGFloat = 0
        for view in subviews {
            let size = view.sizeThatFits(.unspecified)
            if x + size.width > bounds.maxX, x > bounds.minX {
                x = bounds.minX; y += lineHeight + spacing; lineHeight = 0
            }
            view.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
            x += size.width + spacing
            lineHeight = max(lineHeight, size.height)
        }
    }
}

// MARK: - Pack fan

/// Pack members shown as their real icons in a compact fan.
private struct PackFan: View {
    let ids: [String]
    var side: CGFloat = 46

    /// Keeps each letter legible while fitting up to four icons in the row.
    private var card: CGFloat { side * 0.52 }

    private var degreesPerCard: Double { ids.count > 3 ? 13 : 16 }

    var body: some View {
        let count = max(1, ids.count)
        let middle = Double(count - 1) / 2

        ZStack {
            ForEach(Array(ids.enumerated()), id: \.element) { index, id in
                let step = Double(index) - middle
                AppIconTile(id: id, side: card)
                    // Enough to lift each card off the one behind it. Any more
                    // and four overlapping shadows read as grime.
                    .shadow(color: .black.opacity(0.28), radius: 1.5, x: 0, y: 1)
                    .rotationEffect(.degrees(step * degreesPerCard), anchor: .bottom)
                    .offset(x: step * card * 0.28)
                    // Later cards sit on top, so the fan reads left to right
                    // the way the catalogue lists the pack.
                    .zIndex(Double(index))
            }
        }
        .frame(width: side, height: side)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(count) icons")
    }
}
