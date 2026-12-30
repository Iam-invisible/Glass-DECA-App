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

    /// What an achievement pays, set **per achievement by how much studying
    /// it takes**, not per tier. Paying by tier alone made a first session
    /// worth the same as a 3-day streak, and 5,000 questions the same as a
    /// 100-day streak.
    ///
    /// Two rules hold it together. **Tiers do not overlap**: every tier's
    /// cheapest badge pays more than the tier below's dearest (Common 20–50,
    /// Uncommon 60–120, Rare 150–250, Epic 300–500, Legendary 750–1,500), so
    /// a rarer badge always pays more. And **the first week barely moves**:
    /// the seven Common badges pay 215 together against 175 before, so the
    /// Shop does not empty on day one; the increase sits in the badges that
    /// take weeks or months. All 36 together pay 9,720 against 2,575.
    static func achievement(_ definition: AchievementDefinition) -> Int {
        achievementCoins[definition.code] ?? tierFloor(definition.tier)
    }

    /// The least and most any achievement in a tier pays, for copy that
    /// describes a tier rather than one badge.
    static func achievementRange(_ tier: AchievementTier) -> ClosedRange<Int> {
        let amounts = AchievementService.definitions
            .filter { $0.tier == tier }
            .map { achievement($0) }
        guard let low = amounts.min(), let high = amounts.max() else {
            return tierFloor(tier)...tierFloor(tier)
        }
        return low...high
    }

    /// What a badge without its own entry pays: the bottom of its tier. A
    /// new achievement added without an amount still pays sensibly.
    private static func tierFloor(_ tier: AchievementTier) -> Int {
        switch tier {
        case .common:    return 20
        case .uncommon:  return 60
        case .rare:      return 150
        case .epic:      return 300
        case .legendary: return 750
        }
    }

    /// Keyed by the stored code, which never changes (§6).
    private static let achievementCoins: [String: Int] = [
        // Common: the first day or so.
        "first_session": 20, "q_10": 20, "first_quickthink": 25,
        "first_roleplay": 30, "exam_crammer": 30, "q_50": 40, "streak_3": 50,
        // Uncommon: the first week or two.
        "q_100": 60, "sessions_10": 70, "mistake_master": 80, "streak_7": 90,
        "first_mock": 100, "goals_10": 100, "q_250": 100, "freeze_earned": 110,
        "roleplay_ready": 120,
        // Rare: about a month.
        "all_clusters": 150, "performance_pro": 150, "quickthink_25": 175,
        "q_500": 175, "mocks_5": 200, "mistakes_50": 200, "mock_80": 200,
        "streak_14": 225, "sharp_80": 250,
        // Epic: a season of steady work.
        "q_1000": 300, "roleplay_25": 300, "mock_90": 350, "indicators_10": 400,
        "mistakes_200": 400, "goals_50": 450, "streak_30": 500,
        // Legendary: the rarest things a student can do in the app.
        "mock_100": 750, "sharp_90": 1_000, "q_5000": 1_000, "streak_100": 1_500,
    ]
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
              detail: "A plain page with nothing behind the cards.",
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
        .init(id: "icon.default", name: "Award · Blue", detail: "The Glass logo",
              kind: .icon, price: 0, previewHex: 0x1B57E6, isDefault: true),
        .init(id: "AppIconInstrumentWhite", name: "Glass · White", detail: "White glass wordmark",
              kind: .icon, price: 400, previewHex: 0xE7F3FF),

        .init(id: "AppIconMichromaRuby", name: "G · Ruby", detail: "Ruby tinted glass",
              kind: .icon, price: 600, previewHex: 0xD46B86),
        .init(id: "AppIconMichromaAmber", name: "G · Amber", detail: "Amber tinted glass",
              kind: .icon, price: 600, previewHex: 0xE4AA58),
        .init(id: "AppIconMichromaEmerald", name: "G · Emerald", detail: "Emerald tinted glass",
              kind: .icon, price: 600, previewHex: 0x55AF83),
        .init(id: "AppIconMichromaTeal", name: "G · Teal", detail: "Teal tinted glass",
              kind: .icon, price: 600, previewHex: 0x5FAFC0),
        .init(id: "AppIconMichromaBlue", name: "G · Blue", detail: "Blue tinted glass",
              kind: .icon, price: 600, previewHex: 0x79A9DC),
        .init(id: "AppIconMichromaViolet", name: "G · Violet", detail: "Violet tinted glass",
              kind: .icon, price: 600, previewHex: 0xA789D1),

        .init(id: "AppIconInstrumentRuby", name: "Glass · Ruby", detail: "Ruby tinted wordmark",
              kind: .icon, price: 600, previewHex: 0xD46B86),
        .init(id: "AppIconInstrumentAmber", name: "Glass · Amber", detail: "Amber tinted wordmark",
              kind: .icon, price: 600, previewHex: 0xE4AA58),
        .init(id: "AppIconInstrumentEmerald", name: "Glass · Emerald", detail: "Emerald tinted wordmark",
              kind: .icon, price: 600, previewHex: 0x55AF83),
        .init(id: "AppIconInstrumentTeal", name: "Glass · Teal", detail: "Teal tinted wordmark",
              kind: .icon, price: 600, previewHex: 0x5FAFC0),
        .init(id: "AppIconInstrumentBlue", name: "Glass · Blue", detail: "Blue tinted wordmark",
              kind: .icon, price: 600, previewHex: 0x79A9DC),
        .init(id: "AppIconInstrumentViolet", name: "Glass · Violet", detail: "Violet tinted wordmark",
              kind: .icon, price: 600, previewHex: 0xA789D1),

        .init(id: "AppIconMichromaRainbow", name: "G · Rainbow", detail: "White glass with prism light",
              kind: .icon, price: 1200, previewHex: 0xA7B9E8),
        .init(id: "AppIconInstrumentRainbow", name: "Glass · Rainbow", detail: "White glass with prism light",
              kind: .icon, price: 1200, previewHex: 0xA7B9E8),
    ]

    /// Accent colours. See `AccentTheme` for how they were chosen and why
    /// the old Teal and Clay did not come back.
    static let themes: [AppCosmeticItem] = [
        .init(id: AccentTheme.deca.itemID, name: "Classic", detail: "The default blue",
              kind: .theme, price: 0, previewHex: 0x0F487C, isDefault: true),
        .init(id: AccentTheme.red.itemID, name: "Red", detail: "Scores and chosen answers stay muted",
              kind: .theme, price: 380, previewHex: 0xA41B3B),
        .init(id: AccentTheme.orange.itemID, name: "Orange", detail: "Scores and chosen answers stay muted",
              kind: .theme, price: 380, previewHex: 0x984D00),
        .init(id: AccentTheme.yellow.itemID, name: "Yellow", detail: "Scores and chosen answers stay muted",
              kind: .theme, price: 380, previewHex: 0x785E00),
        .init(id: AccentTheme.green.itemID, name: "Green", detail: "Scores and chosen answers stay muted",
              kind: .theme, price: 380, previewHex: 0x254E00),
        .init(id: AccentTheme.indigo.itemID, name: "Indigo", detail: "Deep blue-violet throughout",
              kind: .theme, price: 380, previewHex: 0x203E9E),
        .init(id: AccentTheme.violet.itemID, name: "Violet", detail: "Blue-violet throughout",
              kind: .theme, price: 380, previewHex: 0x4B339A),
        .init(id: AccentTheme.plum.itemID, name: "Plum", detail: "Purple throughout",
              kind: .theme, price: 380, previewHex: 0x682789),
        .init(id: AccentTheme.berry.itemID, name: "Berry", detail: "Pink-purple throughout",
              kind: .theme, price: 420, previewHex: 0x7B1B6F),
        .init(id: AccentTheme.mono.itemID, name: "Monotone", detail: "Greys throughout",
              kind: .theme, price: 380, previewHex: 0x29292A),
    ]

    static let intros: [AppCosmeticItem] = [
        // Two free ones. The first is the default.
        .init(id: "intro.logo",    name: "Logo",    detail: "Solid blocks, cut into shape", kind: .intro, price: 0, previewHex: 0x1B57E6, isDefault: true),
        .init(id: "intro.classic", name: "Etched",  detail: "Traced and filled",  kind: .intro, price: 0,   previewHex: 0x53627A, isDefault: true),
        .init(id: "intro.script",  name: "Script",  detail: "Handwritten glass",  kind: .intro, price: 300, previewHex: 0x2563EB),
        .init(id: "intro.serif",   name: "Serif",   detail: "Rises out of a line",  kind: .intro, price: 400, previewHex: 0x0F487C),
        .init(id: "intro.liquid",  name: "Liquid",  detail: "Rises out of a pool", kind: .intro, price: 500, previewHex: 0x2A71B9),
    ]

    /// Every pack but Default is synthesised by `Scripts/make_sound_packs.py`
    /// and level-matched to the default tone it replaces, so switching packs
    /// changes the sound and not the volume. Quiet is the exception on purpose.
    static let sounds: [AppCosmeticItem] = [
        .init(id: "sound.default", name: "Default", detail: "The original tones",      kind: .sound, price: 0,   previewHex: 0x0F487C, isDefault: true),
        .init(id: "sound.chime",   name: "Chime",   detail: "Softer, bell-like",       kind: .sound, price: 300, previewHex: 0x2A71B9),
        .init(id: "sound.glass",   name: "Glass",   detail: "Crystal pings",           kind: .sound, price: 400, previewHex: 0x61A1D7),
        .init(id: "sound.marimba", name: "Marimba", detail: "Wooden mallet tones",     kind: .sound, price: 300, previewHex: 0x0F487C),
        .init(id: "sound.kalimba", name: "Kalimba", detail: "Thumb piano plucks",      kind: .sound, price: 300, previewHex: 0x2A71B9),
        .init(id: "sound.harp",    name: "Harp",    detail: "Plucked strings",         kind: .sound, price: 300, previewHex: 0x61A1D7),
        .init(id: "sound.keys",    name: "Keys",    detail: "Soft electric piano",     kind: .sound, price: 300, previewHex: 0x0F487C),
        .init(id: "sound.quiet",   name: "Quiet",   detail: "Soft taps, much quieter", kind: .sound, price: 200, previewHex: 0x4C4C4E),
    ]

    /// What a sound pack's Shop row shows. A sound has nothing to look at, so
    /// the row names its instrument instead of showing a bare swatch.
    static func symbol(forSound id: String) -> String {
        switch id {
        case "sound.chime":   return "bell.fill"
        case "sound.glass":   return "wineglass.fill"
        case "sound.marimba": return "music.note"
        case "sound.kalimba": return "music.quarternote.3"
        case "sound.harp":    return "guitars.fill"
        case "sound.keys":    return "pianokeys"
        case "sound.quiet":   return "speaker.fill"
        default:              return "speaker.wave.2.fill"
        }
    }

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
/// **Every theme keeps the default's structure and turns its hue.** Accent and
/// soft fill are built to the default's luminance (or, for the warm themes and
/// Monotone, to a luminance chosen for that colour), and every one clears the
/// rules the default was measured against: 4.5:1 as text on a card, on the
/// page and on its own soft fill in both schemes, page-coloured ink at 4.5:1
/// on a filled accent, a soft fill that steps off the card, and separation
/// from `emphasis` by at least 1.6:1 in luminance **or**, failing that, by
/// CIEDE2000 20 under protan, deutan and tritan simulation. That last rule is
/// why answered and flagged stay apart for every kind of colour vision.
/// `Scripts/check_themes.py` re-measures all of it.
///
/// **Red, Orange, Yellow and Green sit on top of colours that already mean
/// something**: wrong is red, the streak flame is orange, correct is green,
/// and for a colour-blind student yellow lands on green and orange on red.
/// Measured, their closest state colour is CIEDE2000 5–20 away (the default
/// keeps 38 from correct) and 1.1–3.4 under colour-blind simulation (the
/// default keeps 10). The accent is also a grade: a chosen answer before it is
/// marked, the 65–85% band on every score, a roleplay 4, "proficient" mastery,
/// medium difficulty and the day's goal met all draw in it. So these four
/// **mark in a muted version of their own hue** (`mutesMarks`, read through
/// `Palette.markAccent`) and colour everything else at full strength. Without
/// that, a red theme shows a 70% score in nearly the red a failing one gets,
/// and a green theme makes a chosen answer look correct before it is
/// submitted. They used to mark in Classic's blue, which kept the rule and
/// left one blue thing on a red screen.
///
/// **The theme is the whole palette, not only the accent.** Surfaces, text,
/// strokes, `emphasis`, the metal and the coin are Classic's blues turned to
/// the theme's hue at the same luminance (`themed`, `Core/ThemeTable.swift`),
/// so a theme reads as one family the way Classic does in blue.
///
/// Other limits worth knowing: yellow text cannot be bright on a light card, so
/// Yellow is a dark gold in light mode; the purples are spaced at OKLCH hue
/// 266 / 288 / 312 / 334 against the default's ~250, which is as far apart as
/// that stretch allows (7.6 between the closest pair); and Monotone is ink
/// rather than a colour, so its links read closer to body text by design.
enum AccentTheme: String, CaseIterable {
    case deca, red, orange, yellow, green, indigo, violet, plum, berry, mono

    /// The Shop item that selects this theme. `theme.blue` and `theme.plum`
    /// are the ids the first themes shipped under, so a stored choice of
    /// either still resolves to the same idea.
    var itemID: String {
        self == .deca ? "theme.blue" : "theme.\(rawValue)"
    }

    /// Themes sold before the palette rebuild that are gone, mapped to the
    /// nearest one sold now. `UserSettings` grants and selects the replacement
    /// for a student who bought one. Teal was a cool green; Clay was a warm
    /// orange (#B4531F), so it maps to Orange.
    static let retiredItemIDs: [String: AccentTheme] = [
        "theme.teal": .green,
        "theme.clay": .orange,
    ]

    /// Unknown stored IDs fall back to the default.
    init(itemID: String) {
        self = Self.allCases.first { $0.itemID == itemID }
            ?? Self.retiredItemIDs[itemID]
            ?? .deca
    }

    /// True where the accent would sit on a colour that already marks work.
    /// These themes mark work, and draw `emphasis` and the coin, in a muted
    /// version of their own hue rather than at full strength
    /// (`themedQuiet`). `check_themes.py` fails a theme that is that close
    /// without saying so.
    var mutesMarks: Bool {
        switch self {
        case .red, .orange, .yellow, .green: return true
        default:                             return false
        }
    }

    var accent: Color {
        switch self {
        case .deca:   return Color(lightHex: 0x1B57E6, darkHex: 0x7CA3FB)
        case .red:    return Color(lightHex: 0xC90042, darkHex: 0xF3848E)
        case .orange: return Color(lightHex: 0xA04D00, darkHex: 0xEA8E52)
        case .yellow: return Color(lightHex: 0x7B6100, darkHex: 0xC6A029)
        case .green:  return Color(lightHex: 0x397100, darkHex: 0x7BB459)
        case .indigo: return Color(lightHex: 0x5A4AE6, darkHex: 0x979CFB)
        case .violet: return Color(lightHex: 0x7C3DDB, darkHex: 0xB096F4)
        case .plum:   return Color(lightHex: 0x9531C9, darkHex: 0xC58FE8)
        case .berry:  return Color(lightHex: 0xAC20AC, darkHex: 0xD88AD5)
        case .mono:   return Color(lightHex: 0x4A4A4E, darkHex: 0xB0B0B5)
        }
    }

    /// Selected rows and soft buttons. In dark mode each sits about 1.30:1
    /// above the card, as the default does, so a selected row never sinks
    /// into it.
    var accentSoft: Color {
        switch self {
        case .deca:   return Color(lightHex: 0xDCE7FF, darkHex: 0x1A2C5E)
        case .red:    return Color(lightHex: 0xFFDFE1, darkHex: 0x571822)
        case .orange: return Color(lightHex: 0xFCE2D3, darkHex: 0x4F2200)
        case .yellow: return Color(lightHex: 0xF0E6CD, darkHex: 0x3B2D00)
        case .green:  return Color(lightHex: 0xDCEBD4, darkHex: 0x183600)
        case .indigo: return Color(lightHex: 0xE2E5FF, darkHex: 0x29295E)
        case .violet: return Color(lightHex: 0xE9E3FD, darkHex: 0x36255A)
        case .plum:   return Color(lightHex: 0xEFE2FA, darkHex: 0x402153)
        case .berry:  return Color(lightHex: 0xF6E0F4, darkHex: 0x4A1D49)
        case .mono:   return Color(lightHex: 0xE9E9EC, darkHex: 0x2E2E33)
        }
    }
}

// MARK: - Feature gate

/// Enables the hamster catalogue when its artwork ships.
enum ShopFeatures {
    static let hamsterEnabled = false
}
