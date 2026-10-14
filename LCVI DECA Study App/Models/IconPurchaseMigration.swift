//
//  IconPurchaseMigration.swift
//  LCVI DECA Study App
//
//  Carry 1.0 icon purchases into the replacement Michroma G collection.
//  The new Glass wordmark icons are separate Shop purchases.
//

import Foundation

enum IconPurchaseMigration {
    struct Result: Equatable {
        let owned: Set<String>
        let selected: String
    }

    private static let grants: [String: Set<String>] = [
        "pack.icon.pastel": ["AppIconMichromaRuby", "AppIconMichromaEmerald", "AppIconMichromaViolet"],
        "pack.icon.glow": ["AppIconMichromaTeal", "AppIconMichromaRuby",
                           "AppIconMichromaAmber", "AppIconMichromaViolet"],
        "AppIconRose": ["AppIconMichromaRuby"],
        "AppIconMint": ["AppIconMichromaEmerald"],
        "AppIconLilac": ["AppIconMichromaViolet"],
        "AppIconCyan": ["AppIconMichromaTeal"],
        "AppIconMagenta": ["AppIconMichromaRuby"],
        "AppIconAmber": ["AppIconMichromaAmber"],
        "AppIconViolet": ["AppIconMichromaViolet"],
        "AppIconRainbow": ["AppIconMichromaRainbow"]
    ]

    private static let selections: [String: String] = [
        "AppIconRose": "AppIconMichromaRuby",
        "AppIconMint": "AppIconMichromaEmerald",
        "AppIconLilac": "AppIconMichromaViolet",
        "AppIconCyan": "AppIconMichromaTeal",
        "AppIconMagenta": "AppIconMichromaRuby",
        "AppIconAmber": "AppIconMichromaAmber",
        "AppIconViolet": "AppIconMichromaViolet",
        "AppIconRainbow": "AppIconMichromaRainbow"
    ]

    static func apply(owned: Set<String>, selected: String) -> Result {
        var migrated = owned
        // Keep the original IDs as purchase history. A later migration can
        // still tell which pack or individual icon the student paid for.
        for (oldID, replacements) in grants where owned.contains(oldID) {
            migrated.formUnion(replacements)
        }

        if selected == "pack.icon.pastel" || selected == "pack.icon.glow" {
            // Packs were never Home Screen icons. A previous build could save
            // one as the selection, so bring the Shop back to its free icon.
            return Result(owned: migrated, selected: "icon.default")
        }
        guard let replacement = selections[selected] else {
            return Result(owned: migrated, selected: selected)
        }
        // A saved icon alone is not proof of purchase: old reset paths could
        // leave the Home Screen showing a skin after ownership was cleared.
        return Result(owned: migrated,
                      selected: owned.contains(selected) ? replacement : "icon.default")
    }
}
