// Compile with IconPurchaseMigration.swift to exercise the actual upgrade map.
import Foundation

@main
struct CheckIconPurchaseMigration {
    static func main() {
        let oldIcons: Set<String> = ["AppIconRose", "AppIconMint", "AppIconLilac",
                                     "AppIconCyan", "AppIconMagenta", "AppIconAmber",
                                     "AppIconViolet", "AppIconRainbow"]
        let gIcons: Set<String> = ["AppIconMichromaRuby", "AppIconMichromaAmber",
                                   "AppIconMichromaEmerald", "AppIconMichromaTeal",
                                   "AppIconMichromaViolet", "AppIconMichromaBlue",
                                   "AppIconMichromaWhite"]

        let everything = IconPurchaseMigration.apply(
            owned: oldIcons.union(["pack.icon.pastel", "pack.icon.glow", "theme.plum", "sound.chime"]),
            selected: "AppIconRainbow")
        precondition(gIcons.isSubset(of: everything.owned))
        precondition(oldIcons.isSubset(of: everything.owned))
        precondition(everything.owned.contains("pack.icon.pastel"))
        precondition(everything.owned.contains("pack.icon.glow"))
        precondition(everything.owned.contains("theme.plum"))
        precondition(everything.owned.contains("sound.chime"))
        precondition(everything.selected == "AppIconMichromaWhite")
        precondition(!everything.owned.contains { $0.hasPrefix("AppIconInstrument") })
        precondition(IconPurchaseMigration.apply(owned: everything.owned,
                                               selected: everything.selected) == everything)

        let pastel = IconPurchaseMigration.apply(owned: ["pack.icon.pastel"],
                                                selected: "pack.icon.pastel")
        precondition(pastel.owned.isSuperset(of: ["AppIconMichromaRuby",
                                                 "AppIconMichromaEmerald",
                                                 "AppIconMichromaViolet"]))
        precondition(pastel.selected == "icon.default")

        let replacements = [
            "AppIconRose": "AppIconMichromaRuby",
            "AppIconMint": "AppIconMichromaEmerald",
            "AppIconLilac": "AppIconMichromaViolet",
            "AppIconCyan": "AppIconMichromaTeal",
            "AppIconMagenta": "AppIconMichromaRuby",
            "AppIconAmber": "AppIconMichromaAmber",
            "AppIconViolet": "AppIconMichromaViolet",
            "AppIconRainbow": "AppIconMichromaWhite"
        ]
        for (old, replacement) in replacements {
            let result = IconPurchaseMigration.apply(owned: [old], selected: old)
            precondition(result.owned.contains(old) && result.owned.contains(replacement))
            precondition(result.selected == replacement)
            precondition(!result.owned.contains { $0.hasPrefix("AppIconInstrument") })
        }

        let unpaid = IconPurchaseMigration.apply(owned: [], selected: "AppIconRose")
        precondition(unpaid.owned.isEmpty && unpaid.selected == "icon.default")

        let paidLogo = IconPurchaseMigration.apply(owned: ["AppIconInstrumentRuby"],
                                                  selected: "AppIconInstrumentRuby")
        precondition(paidLogo.owned == ["AppIconInstrumentRuby"])
        precondition(paidLogo.selected == "AppIconInstrumentRuby")

        // Rainbow was sold in both sets and is no longer made.
        for style in ["AppIconMichroma", "AppIconInstrument"] {
            let rainbow = style + "Rainbow"
            let set = Set(["White", "Ruby", "Amber", "Emerald", "Teal", "Blue", "Violet"].map { style + $0 })
            let result = IconPurchaseMigration.apply(owned: [rainbow], selected: rainbow)
            precondition(result.owned == set.union([rainbow]))
            precondition(result.selected == style + "White")
            precondition(IconPurchaseMigration.apply(owned: result.owned, selected: result.selected) == result)
            precondition(IconPurchaseMigration.apply(owned: [], selected: rainbow).selected == "icon.default")
        }

        print("Icon purchase migration checks passed")
    }
}
