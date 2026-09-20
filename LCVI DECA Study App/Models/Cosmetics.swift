//
//  Cosmetics.swift
//  LCVI DECA Study App
//
//  The customise catalogue: what the hamster can wear, what the app itself can
//  wear, and what each costs.
//
//  Two rules shape the prices below.
//
//  First, coins are earned only by studying — 1 per question, 2 more for a
//  correct one, 15 for finishing the day's goal, 50 at each ten-day streak
//  mark, 25 per achievement. A student hitting a 10-question goal at ~70%
//  accuracy earns around 39 a day. Nothing is purchasable with money; adding
//  that would mean StoreKit, receipts and restore, which breaks the app's
//  no-account rule.
//
//  Second, nothing here touches studying. Every item is cosmetic. The moment a
//  purchase changes what questions you get or how they are marked, the shop
//  stops being a reward and starts being a tax on learning.
//

import SwiftUI

// MARK: - Earning

/// Every coin in the app is minted at one of these four events. Kept together
/// so the earn rate can be read against the prices below without hunting
/// through `AppStore`.
///
/// A 10-question goal at ~70% accuracy pays 10 + 14 + 15 = 39 a day, so the
/// cheapest item is about two days' work and the dearest about a fortnight.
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

/// The drawing instruction for an item. `HamsterAvatar` switches on these, so
/// adding a style means adding a case here and a shape there — the catalogue
/// entry alone will not draw anything.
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
    /// Stable and stored in UserDefaults — renaming one un-owns it for every
    /// student who bought it, the same trap the seed content's stable IDs
    /// exist to avoid.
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

/// The other half of the shop. Unlike the hamster items these each drive a
/// real setting, so buying one has to actually change the app — a shop row
/// that unlocks nothing is worse than no row.
enum AppCosmeticKind: String, CaseIterable, Identifiable {
    case companion, icon, background, intro, sound
    var id: String { rawValue }

    var title: String {
        switch self {
        case .companion:  return "Companion"
        case .icon:       return "App icons"
        case .background: return "Backgrounds"
        case .intro:      return "Intros"
        case .sound:      return "Sounds"
        }
    }

    var symbol: String {
        switch self {
        case .companion:  return "hare.fill"
        case .icon:       return "app.badge"
        case .background: return "square.stack.3d.up.fill"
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
    /// Free and owned from the start — the default in its category.
    var isDefault: Bool = false

    /// Item ids this purchase also grants. A pack is bought once and unlocks
    /// several icons; the icons themselves are never individually for sale,
    /// which is why their own price is zero.
    var unlocks: [String] = []
    var isPack: Bool { !unlocks.isEmpty }

    /// Hidden in the shop until the pack that contains it is owned. Without
    /// this the list would show four icons at zero coins that cannot be
    /// selected, which reads as free items that are quietly broken.
    var packMember: Bool = false
}

enum AppCosmeticCatalogue {
    static let all: [AppCosmeticItem] = companions + icons + backgrounds + themes + intros + sounds

    /// The ground behind every screen.
    ///
    /// Sold individually rather than as a pack: unlike the icon packs, where
    /// the members are variations of one letterform and only make sense
    /// together, each of these is a different idea about what should be behind
    /// a page, and a student wants one of them rather than all three.
    ///
    /// 600 is about fifteen days at the rates in `CoinRate` — between an icon
    /// pack and a single icon, which is where a thing you see on every screen
    /// belongs. §5a's constraint is why none of them recolours the ground: see
    /// `AppBackground`.
    static let backgrounds: [AppCosmeticItem] = [
        .init(id: AppBackground.ambient.itemID, name: "Ambient",
              detail: "Two soft pools and grain",
              kind: .background, price: 0, previewHex: 0x0F487C, isDefault: true),
        .init(id: AppBackground.aurora.itemID, name: "Aurora",
              detail: "Lit from three corners",
              kind: .background, price: 600, previewHex: 0x61A1D7),
        .init(id: AppBackground.ledger.itemID, name: "Ledger",
              detail: "Ruled like accounting paper",
              kind: .background, price: 600, previewHex: 0x2A71B9),
        .init(id: AppBackground.halftone.itemID, name: "Halftone",
              detail: "A field of fine dots",
              kind: .background, price: 600, previewHex: 0x4C4C4E)
    ]

    /// The only item with no free default: there is no companion until one is
    /// bought, and "None" as a purchasable row would be a joke.
    static let companions: [AppCosmeticItem] = [
        .init(id: BunnyCompanion.itemID, name: "Bunny",
              detail: "Reacts to how you're doing",
              kind: .companion, price: BunnyCompanion.price, previewHex: 0x0F487C),
    ]

    /// `id` doubles as the value written to `UIApplication.setAlternateIconName`,
    /// except for the default, which passes nil. The names must match the keys
    /// in `CFBundleAlternateIcons`.
    /// The G, in one form or another. Every entry is the same letterform, so
    /// the set reads as a family rather than as five unrelated pictures — the
    /// only thing that changes is what the glass is made of.
    ///
    /// Rainbow is the dearest because it is the only one that abandons the
    /// glass treatment entirely, which makes it the one that looks least like
    /// the free icon and most like something you chose.
    /// The G, in one form or another. Every entry is the same letterform, so
    /// the set reads as a family rather than as unrelated pictures.
    ///
    /// Pastels tint the glass; the glow pack leaves the glass white and lights
    /// it from outside. Rainbow is the same white glass as the free icon with
    /// a Gemini-style sweep in the halo — the logo lit differently rather than
    /// a different logo, which is why it can be the dearest without being the
    /// loudest.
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

    static let themes: [AppCosmeticItem] = [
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

/// The app's accent, as a type rather than a constant.
///
/// **There is one case, and that is a finding rather than an oversight.** This
/// used to carry four purchasable accents. The app is now built from five
/// supplied colours, and a themed accent has to clear 4.5:1 on a card in *both*
/// schemes while staying more than ~1.6:1 from `Palette.emphasis` — or it
/// collapses the dozen conditionals that tell flagged from answered, running
/// from stopped, developing from proficient.
///
/// Every candidate in the palette was measured against those two bars and
/// exactly one pairing passed: `deep` in light (8.44:1) and `sky` in dark
/// (6.62:1), which is this one.
///
///     sky      dim in light (2.49:1)
///     royal    dim in dark (3.63:1), and *is* emphasis (1.00:1)
///     deep     dim in dark (1.95:1)
///     slate    dim in dark (2.14:1)
///     pale mix dim in light (2.87:1), and 1.58:1 from emphasis
///
/// So the Themes category is gone from the Shop rather than shipping accents
/// that are either unreadable in one scheme or indistinguishable from the
/// colour that means "you marked this". The type stays because `UserSettings`
/// persists `themeID` and `Palette.accent` reads through it — it is the seam a
/// sixth colour would re-open, not dead weight.
///
/// The meaning colours are still not themeable: green for correct and red for
/// wrong carry information, and letting a student repaint "correct" to red
/// would be a legibility bug sold as a feature.
enum AccentTheme: String, CaseIterable {
    case deca

    /// Any unknown id — including `theme.plum` and friends, still sitting in
    /// the defaults of anyone who bought one — resolves here rather than
    /// throwing or blanking the accent.
    init(itemID: String) { self = .deca }

    /// `deep` in light so white text holds on it, `sky` in dark because a deep
    /// blue on #000 is close to invisible.
    var accent: Color { Color(lightHex: 0x0F487C, darkHex: 0x61A1D7) }

    var accentSoft: Color { Color(lightHex: 0xD4DEE7, darkHex: 0x092D4D) }
}

// MARK: - Feature gate

/// The hamster is built and works, but the app ships without artwork for it,
/// so it is parked rather than removed: `HamsterAvatar` and the hamster half of
/// the catalogue above still compile and are still correct. Flipping this to
/// true restores the avatar, the worn-items row and the two-tab shop with no
/// other change.
enum ShopFeatures {
    static let hamsterEnabled = false
}
