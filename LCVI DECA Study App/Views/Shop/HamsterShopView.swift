//
//  HamsterShopView.swift
//  LCVI DECA Study App
//
//  The hamster and its clothes. Parked behind `ShopFeatures.hamsterEnabled`
//  until its artwork ships.
//

import SwiftUI

struct HamsterShopView: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.glassReduceMotion) private var reduceMotion

    @State private var slot: CosmeticSlot = .hair
    @State private var deniedItem: String?
    @State private var shake: CGFloat = 0

    private var settings: UserSettings { store.settings }

    var body: some View {
        ScrollView {
            VStack(spacing: Metrics.sectionSpacing) {
                stage
                hamsterShop
            }
            .padding(.horizontal, Metrics.gutter)
            .padding(.vertical, 14)
        }
        .appCanvas()
        .navigationTitle("Hamster")
        .toolbar(.visible, for: .navigationBar)
        .navigationBarTitleDisplayMode(.inline)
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
        Menu {
            ForEach(CosmeticSlot.allCases) { s in
                Button {
                    Haptics.select()
                    withAnimation(reduceMotion ? nil : Motion.snappy) { slot = s }
                } label: {
                    Label(s.title, systemImage: slot == s ? "checkmark" : s.symbol)
                }
                .accessibilityAddTraits(slot == s ? .isSelected : [])
            }
        } label: {
            shopCategoryMenuLabel(slot.title, symbol: slot.symbol)
        }
        .accessibilityLabel("Shop category, \(slot.title)")
        .accessibilityHint("Choose a category")
    }

    private func shopCategoryMenuLabel(_ title: String, symbol: String) -> some View {
        HStack(spacing: 8) {
            Text("Category")
                .font(.appCaptionBold)
                .foregroundStyle(Palette.textSecondary)
            Spacer(minLength: 8)
            Image(systemName: symbol)
                .font(.system(size: 14, weight: .semibold))
                .decorative()
            Text(title)
                .font(.appCallout)
                .fixedSize(horizontal: false, vertical: true)
            Image(systemName: "chevron.up.chevron.down")
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(Palette.textSecondary)
                .decorative()
        }
        .foregroundStyle(Palette.textPrimary)
        .padding(.horizontal, 12)
        .frame(maxWidth: .infinity, minHeight: 46)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Palette.cardSunken)
        )
        .contentShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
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

                ShopPriceLabel(owned: owned, equipped: equipped,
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
}
