//
//  Cosmetics.swift
//  LCVI DECA Study App
//
//  Cosmetic shop catalogue and coin prices. Coins come only from studying,
//  and purchases never change questions or scoring.
//

import SwiftUI

// MARK: - Earning

/// Coin rewards, kept together so prices can be checked against the earn rate.
enum CoinRate {
    static let answer = 1
    static let correctAnswer = 3
    static let dailyGoal = 15
    static let streakMilestone = 50
    static let achievement = 25
}

// MARK: - Slots

/// Where an item sits on the hamster. One item per slot at a time.
enum CosmeticSlot: String, CaseIterable, Codable, Identifiable {
    case hair, headwear, facialHair, earrings, chain

    var id: String { rawValue }

    var title: String {
        switch self {
        case .hair:       return "Hair"
        case .headwear:   return "Hats"
        case .facialHair: return "Facial hair"
        case .earrings:   return "Earrings"
        case .chain:      return "Chains"
        }
    }

    var symbol: String {
        switch self {
        case .hair:       return "comb.fill"
        case .headwear:   return "graduationcap.fill"
        case .facialHair: return "mustache.fill"
        case .earrings:   return "circle.circle.fill"
        case .chain:      return "link"
        }
    }
}

// MARK: - Designs

/// Drawing styles handled by `HamsterAvatar`.
enum HairStyle: String, Codable { case buzz, dreads, long, sidePart, mohawk, afro, spikes }
enum HeadwearStyle: String, Codable { case cap, beanie, topHat, crown, headphones, visor }
enum FacialHairStyle: String, Codable { case stubble, moustache, goatee, beard, muttonChops }
enum EarringStyle: String, Codable { case studs, hoops, drops }
enum ChainStyle: String, Codable { case thin, cuban, pendant }

enum CosmeticDesign: Hashable {
    case hair(HairStyle)
    case headwear(HeadwearStyle)
    case facialHair(FacialHairStyle)
    case earrings(EarringStyle)
    case chain(ChainStyle)
}

// MARK: - Item

struct CosmeticItem: Identifiable, Hashable {
    /// Stable UserDefaults key. Renaming it removes existing ownership records.
    let id: String
    let name: String
    let slot: CosmeticSlot
    let price: Int
    let design: CosmeticDesign
    /// The item's own colour, where it has one.
    var tintHex: UInt32 = 0x4A3426
}

// MARK: - Hamster catalogue

enum CosmeticCatalogue {
    static let all: [CosmeticItem] = hair + headwear + facialHair + earrings + chains

    static let hair: [CosmeticItem] = [
        .init(id: "hair.buzz",     name: "Buzz cut",   slot: .hair, price: 120, design: .hair(.buzz),     tintHex: 0x60482F),
        .init(id: "hair.side",     name: "Side part",  slot: .hair, price: 150, design: .hair(.sidePart), tintHex: 0x3A2C22),
        .init(id: "hair.long",     name: "Long hair",  slot: .hair, price: 200, design: .hair(.long),     tintHex: 0x4A3426),
        .init(id: "hair.dreads",   name: "Dreads",     slot: .hair, price: 240, design: .hair(.dreads),   tintHex: 0x3A281E),
        .init(id: "hair.afro",     name: "Afro",       slot: .hair, price: 240, design: .hair(.afro),     tintHex: 0x2E2018),
        .init(id: "hair.spikes",   name: "Spikes",     slot: .hair, price: 220, design: .hair(.spikes),   tintHex: 0x2A2A32),
        .init(id: "hair.mohawk",   name: "Mohawk",     slot: .hair, price: 260, design: .hair(.mohawk),   tintHex: 0xC4404A),
    ]

    static let headwear: [CosmeticItem] = [
        .init(id: "hat.cap",        name: "Ball cap",    slot: .headwear, price: 160, design: .headwear(.cap),        tintHex: 0x265AA0),
        .init(id: "hat.beanie",     name: "Beanie",      slot: .headwear, price: 180, design: .headwear(.beanie),     tintHex: 0x964646),
        .init(id: "hat.visor",      name: "Visor",       slot: .headwear, price: 200, design: .headwear(.visor),      tintHex: 0x2F7D5C),
        .init(id: "hat.headphones", name: "Headphones",  slot: .headwear, price: 260, design: .headwear(.headphones), tintHex: 0x33343C),
        .init(id: "hat.top",        name: "Top hat",     slot: .headwear, price: 340, design: .headwear(.topHat),     tintHex: 0x1E1E24),
        .init(id: "hat.crown",      name: "Crown",       slot: .headwear, price: 400, design: .headwear(.crown),      tintHex: 0xD4AF37),
    ]

    static let facialHair: [CosmeticItem] = [
        .init(id: "face.stubble",   name: "Stubble",      slot: .facialHair, price: 90,  design: .facialHair(.stubble),     tintHex: 0x967C60),
        .init(id: "face.moustache", name: "Moustache",    slot: .facialHair, price: 130, design: .facialHair(.moustache),   tintHex: 0x4A3426),
        .init(id: "face.goatee",    name: "Goatee",       slot: .facialHair, price: 150, design: .facialHair(.goatee),      tintHex: 0x4A3426),
        .init(id: "face.chops",     name: "Mutton chops", slot: .facialHair, price: 180, design: .facialHair(.muttonChops), tintHex: 0x5A3E2C),
        .init(id: "face.beard",     name: "Full beard",   slot: .facialHair, price: 200, design: .facialHair(.beard),       tintHex: 0x4A3426),
    ]

    static let earrings: [CosmeticItem] = [
        .init(id: "ear.studs", name: "Studs",  slot: .earrings, price: 100, design: .earrings(.studs), tintHex: 0xE4E4EE),
        .init(id: "ear.hoops", name: "Hoops",  slot: .earrings, price: 140, design: .earrings(.hoops), tintHex: 0xD4AF37),
        .init(id: "ear.drops", name: "Drops",  slot: .earrings, price: 180, design: .earrings(.drops), tintHex: 0xD4AF37),
    ]

    static let chains: [CosmeticItem] = [
        .init(id: "chain.thin",    name: "Thin chain",  slot: .chain, price: 150, design: .chain(.thin),    tintHex: 0xD4AF37),
        .init(id: "chain.cuban",   name: "Cuban link",  slot: .chain, price: 260, design: .chain(.cuban),   tintHex: 0xD4AF37),
        .init(id: "chain.pendant", name: "Pendant",     slot: .chain, price: 350, design: .chain(.pendant), tintHex: 0xD4AF37),
    ]

    static func items(in slot: CosmeticSlot) -> [CosmeticItem] {
        all.filter { $0.slot == slot }
    }

    static func item(id: String) -> CosmeticItem? {
        all.first { $0.id == id }
    }
}

// MARK: - App catalogue

/// App-level cosmetics that change a corresponding setting when selected.
enum AppCosmeticKind: String, CaseIterable, Identifiable {
    case companion, icon, background, theme, intro, sound
    var id: String { rawValue }

    var title: String {
        switch self {
        case .companion:  return "Companion"
        case .icon:       return "App icons"
        case .background: return "Backgrounds"
        case .theme:      return "Themes"
        case .intro:      return "Intros"
        case .sound:      return "Sounds"
        }
    }

    var symbol: String {
        switch self {
        case .companion:  return "hare.fill"
        case .icon:       return "app.badge"
        case .background: return "square.stack.3d.up.fill"
        case .theme:      return "paintpalette.fill"
        case .intro:      return "sparkles"
        case .sound:      return "speaker.wave.2.fill"
        }
    }
}

struct AppCosmeticItem: Identifiable, Hashable {
    let id: String
    let name: String
    let detail: String
    let kind: AppCosmeticKind
    let price: Int
    /// Swatch shown in the shop tile.
    let previewHex: UInt32
    /// Free and owned from the start; the default in its category.
    var isDefault: Bool = false

    /// Item IDs granted by a pack. Pack members have no separate price.
    var unlocks: [String] = []
    var isPack: Bool { !unlocks.isEmpty }

    /// Hidden until the pack containing this item is owned.
    var packMember: Bool = false
}

enum AppCosmeticCatalogue {
    static let all: [AppCosmeticItem] = companions + icons + backgrounds + themes + intros + sounds

    /// Screen backgrounds, sold separately. See `AppBackground` for rendering.
    static let backgrounds: [AppCosmeticItem] = [
        .init(id: AppBackground.ambient.itemID, name: "Ambient",
              detail: "Two soft pools and grain",
              kind: .background, price: 0, previewHex: 0x0F487C, isDefault: true),
        .init(id: AppBackground.aurora.itemID, name: "Aurora",
              detail: "Three glows in different blues",
              kind: .background, price: 600, previewHex: 0x61A1D7),
        .init(id: AppBackground.ledger.itemID, name: "Ledger",
              detail: "Ruled like accounting paper",
              kind: .background, price: 600, previewHex: 0x2A71B9),
        .init(id: AppBackground.halftone.itemID, name: "Halftone",
              detail: "A field of fine dots",
              kind: .background, price: 600, previewHex: 0x4C4C4E)
    ]

    /// There is no companion until the student buys one.
    static let companions: [AppCosmeticItem] = [
        .init(id: BunnyCompanion.itemID, name: "Bunny",
              detail: "Changes expression after answers and milestones",
              kind: .companion, price: BunnyCompanion.price, previewHex: 0x0F487C),
    ]

    /// Icon IDs must match `CFBundleAlternateIcons`; the default passes nil.
    static let icons: [AppCosmeticItem] = [
        .init(id: "icon.default", name: "Glass", detail: "The G, in glass",
              kind: .icon, price: 0, previewHex: 0x4E84E8, isDefault: true),

        .init(id: "pack.icon.pastel", name: "Pastel pack", detail: "Three tinted-glass icons",
              kind: .icon, price: 700, previewHex: 0xE87EA8,
              unlocks: ["AppIconRose", "AppIconMint", "AppIconLilac"]),
        .init(id: "AppIconRose",  name: "Rose",  detail: "Pastel pink glass",
              kind: .icon, price: 0, previewHex: 0xE87EA8, packMember: true),
        .init(id: "AppIconMint",  name: "Mint",  detail: "Pastel green glass",
              kind: .icon, price: 0, previewHex: 0x4ED2A6, packMember: true),
        .init(id: "AppIconLilac", name: "Lilac", detail: "Pastel violet glass",
              kind: .icon, price: 0, previewHex: 0x9A7EE8, packMember: true),

        .init(id: "pack.icon.glow", name: "Glow pack", detail: "Four icons lit from outside",
              kind: .icon, price: 900, previewHex: 0x00D8FF,
              unlocks: ["AppIconCyan", "AppIconMagenta", "AppIconAmber", "AppIconViolet"]),
        .init(id: "AppIconCyan",    name: "Cyan",    detail: "Cyan halo",
              kind: .icon, price: 0, previewHex: 0x00D8FF, packMember: true),
        .init(id: "AppIconMagenta", name: "Magenta", detail: "Magenta halo",
              kind: .icon, price: 0, previewHex: 0xFF2EC4, packMember: true),
        .init(id: "AppIconAmber",   name: "Amber",   detail: "Amber halo",
              kind: .icon, price: 0, previewHex: 0xFFA60C, packMember: true),
        .init(id: "AppIconViolet",  name: "Violet",  detail: "Violet halo",
              kind: .icon, price: 0, previewHex: 0x7C3AED, packMember: true),

        .init(id: "AppIconRainbow", name: "Rainbow", detail: "White glass, rainbow glow",
              kind: .icon, price: 1200, previewHex: 0x9B72CB),
    ]

    /// Accent colours. See `AccentTheme` for how they were chosen and why
    /// the old Teal and Moss did not come back.
    static let themes: [AppCosmeticItem] = [
        .init(id: AccentTheme.deca.itemID, name: "Classic", detail: "The default blue",
              kind: .theme, price: 0, previewHex: 0x0F487C, isDefault: true),
        .init(id: AccentTheme.violet.itemID, name: "Violet", detail: "Blue-violet accent",
              kind: .theme, price: 380, previewHex: 0x42369D),
        .init(id: AccentTheme.plum.itemID, name: "Plum", detail: "Purple accent",
              kind: .theme, price: 380, previewHex: 0x64298D),
        .init(id: AccentTheme.berry.itemID, name: "Berry", detail: "Pink-purple accent",
              kind: .theme, price: 420, previewHex: 0x7A1C72),
    ]

    static let intros: [AppCosmeticItem] = [
        .init(id: "intro.classic", name: "Etched",  detail: "Traced and filled",  kind: .intro, price: 0,   previewHex: 0x53627A, isDefault: true),
        .init(id: "intro.script",  name: "Script",  detail: "Handwritten glass",  kind: .intro, price: 300, previewHex: 0x2563EB),
    ]

    static let sounds: [AppCosmeticItem] = [
        .init(id: "sound.default", name: "Default", detail: "The original tones", kind: .sound, price: 0,   previewHex: 0x0F487C, isDefault: true),
        .init(id: "sound.chime",   name: "Chime",   detail: "Softer, bell-like",  kind: .sound, price: 300, previewHex: 0x2A71B9),
    ]

    static func items(of kind: AppCosmeticKind) -> [AppCosmeticItem] {
        all.filter { $0.kind == kind }
    }

    static func item(id: String) -> AppCosmeticItem? {
        all.first { $0.id == id }
    }

    /// The pack that grants `id`, if any.
    static func pack(containing id: String) -> AppCosmeticItem? {
        all.first { $0.unlocks.contains(id) }
    }

    static func defaultItem(of kind: AppCosmeticKind) -> AppCosmeticItem {
        items(of: kind).first(where: \.isDefault) ?? items(of: kind)[0]
    }
}

// MARK: - Accent themes

/// The student's accent colour, sold in the Shop.
///
/// **Every theme is the default with its hue turned, and nothing else.** Each
/// accent and each soft fill was built to the default's luminance in both
/// schemes, so every contrast the app measured on `deep`/`sky` carries over to
/// within hex rounding: 8.41–8.44:1 on a card in light and 6.59–6.63 in dark,
/// 6.84–6.90 / 5.04–5.11 on its own soft fill, page-coloured ink on a filled
/// accent at 7.78–7.81 / 7.55–7.61, and **1.85–1.86 / 1.82–1.83 from
/// `emphasis`**. `Scripts/check_themes.py` re-measures all of it. That last one is the reason themes were
/// taken out once: every conditional that separates accent from emphasis
/// (answered vs flagged, goal met vs in progress) has to survive colour
/// blindness, and luminance is the one channel every kind of vision keeps.
/// The five supplied colours had exactly one pairing that cleared it; a new
/// hue at the default's own luminance clears it by construction.
///
/// **What limits the hues is the three state colours.** Correct is green,
/// wrong is red and the streak flame is orange, and an accent near any of
/// them makes the app say two things with one colour. Scanned at every 5° of
/// OKLCH hue, only 225–345° keeps a CIEDE2000 distance of 20 from all three
/// and, under protan, deutan and tritan simulation, at least the distance the
/// default itself keeps (10, against green in dark). Everything green, teal,
/// gold, orange and red fails, which is why the old **Teal** and **Moss** did
/// not come back: both sat under ΔE 20 from the correct-answer green and at 3
/// to 7 for a colour-blind student. Blues under ~270° pass and look like the
/// default, so the three sold are spaced across what is left, at OKLCH hue
/// 282 / 308 / 332 and chroma 0.16. They sit 13–37 from the default and at
/// least 8.4 from one another.
enum AccentTheme: String, CaseIterable {
    case deca, violet, plum, berry

    /// The Shop item that selects this theme. `theme.blue` and `theme.plum`
    /// are the ids the first themes shipped under, so a stored choice of
    /// either still resolves to the same idea.
    var itemID: String {
        switch self {
        case .deca:   return "theme.blue"
        case .violet: return "theme.violet"
        case .plum:   return "theme.plum"
        case .berry:  return "theme.berry"
        }
    }

    /// Themes sold before the palette rebuild that could not come back,
    /// mapped to what replaced them. `UserSettings` grants and selects the
    /// replacement for a student who bought one.
    static let retiredItemIDs: [String: AccentTheme] = [
        "theme.teal": .violet,
        "theme.clay": .berry,
    ]

    /// Unknown stored IDs fall back to the default.
    init(itemID: String) {
        self = Self.allCases.first { $0.itemID == itemID }
            ?? Self.retiredItemIDs[itemID]
            ?? .deca
    }

    /// The default uses `deep` in light mode and the brighter `sky` in dark.
    var accent: Color {
        switch self {
        case .deca:   return Color(lightHex: 0x0F487C, darkHex: 0x61A1D7)
        case .violet: return Color(lightHex: 0x42369D, darkHex: 0x918FFF)
        case .plum:   return Color(lightHex: 0x64298D, darkHex: 0xBC82ED)
        case .berry:  return Color(lightHex: 0x7A1C72, darkHex: 0xDA79CE)
        }
    }

    /// Selected rows and soft buttons. In dark mode each sits 1.30:1 above the
    /// card, as the default does, so a selected row never sinks into it.
    var accentSoft: Color {
        switch self {
        case .deca:   return Color(lightHex: 0xD4DEE7, darkHex: 0x092D4D)
        case .violet: return Color(lightHex: 0xDADBEF, darkHex: 0x282164)
        case .plum:   return Color(lightHex: 0xE2D9EB, darkHex: 0x3F195A)
        case .berry:  return Color(lightHex: 0xE9D8E6, darkHex: 0x4D1148)
        }
    }
}

// MARK: - Feature gate

/// Enables the hamster catalogue when its artwork ships.
enum ShopFeatures {
    static let hamsterEnabled = false
}
