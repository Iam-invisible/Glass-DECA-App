//
//  ShopView.swift
//  LCVI DECA Study App
//
//  The Shop: the coin balance on the blue, and a tile for each thing coins buy
//  showing what is in use. Each tile opens that category. Pushed from You.
//

import SwiftUI

struct ShopView: View {
    @EnvironmentObject private var store: AppStore

    /// The category last opened. Kept apart from `pushCategory` so the screen
    /// still has its contents while it slides away.
    @State private var kind: AppCosmeticKind = .icon
    @State private var pushCategory = false
    @State private var pushPromo = false
    @State private var pushHamster = false

    private var settings: UserSettings { store.settings }

    var body: some View {
        ScrollView {
            VStack(spacing: Metrics.tileGap) {
                hero.appearIn(0)

                VStack(spacing: Metrics.tileGap) {
                    ForEach(kindPairs, id: \.first) { pair in
                        TilePair {
                            ForEach(pair) { tile($0) }
                        }
                    }
                }
                .padding(.horizontal, Metrics.tileGap)
                .appearIn(1)

                PlainList(rows: extraRows)
                    .padding(.horizontal, Metrics.tileGap)
                    .appearIn(2)
            }
            .scrollOffsetProbe()
            .padding(.bottom, 30)
        }
        .reportsScrollOffset()
        .appCanvas()
        .pinnedBar()
        .navigationDestination(isPresented: $pushCategory) { ShopCategoryView(kind: kind) }
        .navigationDestination(isPresented: $pushPromo) { PromoCodeView() }
        .navigationDestination(isPresented: $pushHamster) { HamsterShopView() }
        .onAppear(perform: repairIconSelection)
    }

    // MARK: The balance

    private var hero: some View {
        VStack(alignment: .leading, spacing: 4) {
            HeroLabel("Shop")
            TwoTone.hero(settings.coins.formatted(), settings.coins == 1 ? "coin" : "coins", size: 72)
            Button {
                Haptics.tap()
                store.showCoinGuide = true
            } label: {
                BlueChip(text: "How to earn coins", symbol: "plus")
                    .hitOutset(visibleHeight: 31)
            }
            .buttonStyle(PressableButtonStyle(scale: 0.96, haptic: false))
            .padding(.top, 6)
        }
        .padding(.horizontal, 24)
        .padding(.top, pinnedBarHeight)
        .blueHero(bottom: 26)
    }

    // MARK: Categories

    private var kindPairs: [[AppCosmeticKind]] {
        let all = AppCosmeticKind.allCases
        return stride(from: 0, to: all.count, by: 2).map { Array(all[$0..<min($0 + 2, all.count)]) }
    }

    /// The thing in use, drawn, with its name.
    private func tile(_ kind: AppCosmeticKind) -> some View {
        Tile(title: kind.title, symbol: "chevron.right", minHeight: 150) { open(kind) } content: {
            VStack(alignment: .leading, spacing: 10) {
                if let item = shown(kind) { ShopItemPicture(item: item) }
                Text(inUse(kind))
                    .font(.appFootnote)
                    .foregroundStyle(Palette.textSecondary)
                    .axLineLimit(1)
                    .axScale(0.8)
            }
        }
    }

    private func shown(_ kind: AppCosmeticKind) -> AppCosmeticItem? {
        let items = AppCosmeticCatalogue.items(of: kind)
        return items.first { settings.isSelected($0) } ?? items.first
    }

    private var extraRows: [PlainRow] {
        var rows = [PlainRow(title: "Promo code", value: "", symbol: "ticket") { pushPromo = true }]
        if ShopFeatures.hamsterEnabled {
            rows.append(PlainRow(title: "Hamster", value: "", symbol: "hare") { pushHamster = true })
        }
        return rows
    }

    private func open(_ kind: AppCosmeticKind) {
        self.kind = kind
        pushCategory = true
    }

    /// The name of the item in use. The companion is the one category that can
    /// have nothing in use, so its row says which way it is.
    private func inUse(_ kind: AppCosmeticKind) -> String {
        let items = AppCosmeticCatalogue.items(of: kind)
        if let item = items.first(where: { settings.isSelected($0) }) { return item.name }
        guard kind == .companion else { return "" }
        return items.contains { settings.owns($0) } ? "Off" : "None yet"
    }

    /// An earlier build let an owned pack's card "use" the pack, which stored
    /// the pack's id as the icon and changed nothing, so no icon read as in
    /// use. Point the selection back at the icon iOS is actually showing.
    private func repairIconSelection() {
        guard AppCosmeticCatalogue.item(id: settings.appIconID)?.isPack == true else { return }
        settings.appIconID = UIApplication.shared.alternateIconName ?? "icon.default"
    }
}

// MARK: - A category

/// Everything in one category. Tapping an item opens its preview, which is
/// where it is bought or put to use.
struct ShopCategoryView: View {
    let kind: AppCosmeticKind
    /// The item whose preview card is open.
    @State private var previewing: AppCosmeticItem?

    @EnvironmentObject private var store: AppStore
    @Environment(\.glassReduceMotion) private var reduceMotion

    private var settings: UserSettings { store.settings }

    var body: some View {
        ScrollView {
            AXGate { isAX in
                // An icon is its picture, so icons are a grid. At the
                // accessibility sizes a third of the width will not hold a
                // name, so they are rows like everything else.
                if kind == .icon && !isAX {
                    iconGrid
                } else {
                    list
                }
            }
            .padding(.horizontal, Metrics.tileGap)
            .padding(.vertical, Metrics.tileGap)
        }
        .appCanvas()
        .bluePage(kind.title) {
            BlueChip(text: settings.coins.formatted(), symbol: "circle.hexagongrid.fill")
                .accessibilityLabel("\(settings.coins) coins")
        }
        // Over the page and its band, so the card has the whole screen.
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
    }

    // MARK: Buying and using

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

    /// Alternate icons need the names in `CFBundleAlternateIcons` and the files
    /// in the bundle. A failure here is silent on purpose: iOS refuses on some
    /// configurations, and a student who bought a skin should not be shown a
    /// system error for it.
    private func applyIcon(_ item: AppCosmeticItem) {
        guard UIApplication.shared.supportsAlternateIcons, !item.isPack else { return }
        let name: String? = item.isDefault ? nil : item.id
        UIApplication.shared.setAlternateIconName(name) { _ in }
    }

    private var list: some View {
        VStack(spacing: 0) {
            ForEach(Array(visibleItems.enumerated()), id: \.element.id) { index, item in
                if index > 0 {
                    RowLine()
                }
                row(item)
            }
        }
        .padding(.horizontal, 6)
        .appCard()
    }

    private func row(_ item: AppCosmeticItem) -> some View {
        Button {
            Haptics.tap()
            previewing = item
        } label: {
            AdaptiveStack(horizontalSpacing: 14, verticalSpacing: 8) {
                ShopItemPicture(item: item)
                VStack(alignment: .leading, spacing: 2) {
                    Text(item.name)
                        .font(.appBodyMedium)
                        .foregroundStyle(Palette.textPrimary)
                    if item.kind != .icon {
                        Text(item.detail)
                            .font(.appFootnote)
                            .foregroundStyle(Palette.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)
                state(of: item)
            }
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity, minHeight: 72, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(PressableButtonStyle(scale: 0.985, haptic: false))
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(settings.isSelected(item) ? .isSelected : [])
    }

    /// The two designs, each in the same eight colours, so four to a row fills
    /// both sets evenly.
    private var iconGrid: some View {
        VStack(alignment: .leading, spacing: Metrics.tileGap) {
            ForEach(iconSets, id: \.name) { set in
                VStack(alignment: .leading, spacing: 14) {
                    Text(set.name)
                        .font(.appSectionTitle)
                        .foregroundStyle(Palette.textPrimary)
                        .accessibilityAddTraits(.isHeader)
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8, alignment: .top), count: 4),
                              spacing: 18) {
                        ForEach(set.items) { iconCell($0) }
                    }
                }
                .padding(.horizontal, 2)
                .padding(.vertical, 4)
                .appCard()
            }
        }
    }

    private func iconCell(_ item: AppCosmeticItem) -> some View {
        Button {
            Haptics.tap()
            previewing = item
        } label: {
            VStack(spacing: 6) {
                AppIconTile(id: item.id, side: 60)
                VStack(spacing: 2) {
                    Text(Self.nameParts(item).last ?? item.name)
                        .font(.appFootnote.weight(.semibold))
                        .foregroundStyle(Palette.textPrimary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                    state(of: item)
                }
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(PressableButtonStyle(scale: 0.96, haptic: false))
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(settings.isSelected(item) ? .isSelected : [])
    }

    /// "Glass · Ruby" as the design and the colour.
    private static func nameParts(_ item: AppCosmeticItem) -> [String] {
        item.name.components(separatedBy: " · ")
    }

    /// Grouped by design, in the order the catalogue first names each one.
    private var iconSets: [(name: String, items: [AppCosmeticItem])] {
        var sets: [(name: String, items: [AppCosmeticItem])] = []
        for item in visibleItems {
            let name = Self.nameParts(item).first ?? item.name
            if let i = sets.firstIndex(where: { $0.name == name }) {
                sets[i].items.append(item)
            } else {
                sets.append((name, [item]))
            }
        }
        return sets
    }

    @ViewBuilder
    private func state(of item: AppCosmeticItem) -> some View {
        // Distinguish an owned but hidden companion from an active one.
        if item.kind == .companion, settings.owns(item), !settings.isSelected(item) {
            Text("Off")
                .font(.appCaptionBold)
                .foregroundStyle(Palette.textSecondary)
        } else {
            ShopPriceLabel(owned: settings.owns(item), equipped: settings.isSelected(item),
                           price: item.price, affordable: settings.coins >= item.price)
        }
    }

    /// Replaces an owned pack with the items it unlocked.
    private var visibleItems: [AppCosmeticItem] {
        AppCosmeticCatalogue.items(of: kind).filter { item in
            if item.isPack { return !settings.owns(item) }
            guard item.packMember else { return true }
            guard let pack = AppCosmeticCatalogue.pack(containing: item.id) else { return true }
            return settings.owns(pack)
        }
    }
}

/// The thing an item is, drawn small: an icon, a ground, a colour.
struct ShopItemPicture: View {
    let item: AppCosmeticItem

    /// A theme is its own blue top, and an intro sits on the student's. Items
    /// that draw their own picture sit on the sunken fill; the rest use their
    /// swatch colour.
    private func swatch(for item: AppCosmeticItem) -> AnyShapeStyle {
        switch item.kind {
        case .theme:             return AnyShapeStyle(AccentTheme(itemID: item.id).heroGradient)
        case .intro:             return AnyShapeStyle(Palette.heroGradient)
        case .companion, .sound: return AnyShapeStyle(Palette.cardSunken)
        default:                 return AnyShapeStyle(Color(hex: item.previewHex))
        }
    }

    /// The 46-point preview at the start of a shop row.
    @ViewBuilder
    var body: some View {
        if item.isPack {
            PackFan(ids: item.unlocks)
        } else {
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(swatch(for: item))
                .frame(width: 46, height: 46)
                .overlay {
                    if item.kind == .background {
                        // Render the background itself instead of its swatch.
                        AmbientPreview(background: AppBackground.from(itemID: item.id))
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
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
                            .foregroundStyle(Palette.textPrimary)
                            .decorative()
                    } else if item.kind == .intro {
                        // Show the wordmark in the intro's final state.
                        IntroMark(style: IntroStyle(itemID: item.id) ?? .standard)
                    }
                }
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .strokeBorder(.white.opacity(0.25), lineWidth: 0.5)
                )
        }
    }
}

/// What an item costs, or that it is owned or in use.
struct ShopPriceLabel: View {
    let owned: Bool
    let equipped: Bool
    let price: Int
    let affordable: Bool

    var body: some View {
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
                    .foregroundStyle(affordable ? Palette.accent : Palette.textSecondary)
                Text(price.formatted()).font(.appCaptionBold)
            }
            // In ink rather than `emphasis`, which is under 4.5:1 on this
            // card in dark mode.
            .foregroundStyle(affordable ? Palette.textPrimary : Palette.textSecondary)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(affordable ? "\(price) coins" : "\(price) coins, not enough yet")
        }
    }
}

// MARK: - Promo code

struct PromoCodeView: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.glassReduceMotion) private var reduceMotion

    @State private var promoEntry = ""
    @State private var promoResult: String?
    @State private var promoFailed = false
    @State private var shake: CGFloat = 0
    /// A code that takes coins and items away, waiting for the student to
    /// confirm it.
    @State private var pendingCode: PromoCode?
    @FocusState private var promoFocused: Bool

    private var settings: UserSettings { store.settings }

    var body: some View {
        ScrollView {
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
            .appCard()
            .padding(.horizontal, 12)
            .padding(.vertical, 14)
        }
        .appCanvas()
        .bluePage("Promo code")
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
