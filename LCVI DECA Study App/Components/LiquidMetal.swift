//
//  LiquidMetal.swift
//  LCVI DECA Study App
//
//  The metal ramp coins and the black badge card are drawn in.
//

import SwiftUI

/// The ramp for struck-metal objects: coins, and the rim of the black card.
enum MetalTone {
    /// Struck metal based on `emphasis`, identical in both colour schemes.
    case coin

    /// Eight-stop ramp with repeated light and dark values.
    var ramp: Gradient {
        switch self {
        case .coin:
            // Two dark troughs and two bright crests around `emphasis`, so a
            // single disc carries a full turn of the light rather than one
            // gradient across it. The crests stop short of white; a coin that
            // reaches paper white at its brightest reads as plastic.
            return Gradient(colors: [
                Color(lightHex: themedQuiet(0x0E2743), darkHex: themedQuiet(0x0E2743)),
                Color(lightHex: themedQuiet(0x3C86CE), darkHex: themedQuiet(0x3C86CE)),
                Color(lightHex: themedQuiet(0xCFE4F7), darkHex: themedQuiet(0xCFE4F7)),
                Color(lightHex: themedQuiet(0x1E5691), darkHex: themedQuiet(0x1E5691)),
                Color(lightHex: themedQuiet(0x0A1C2F), darkHex: themedQuiet(0x0A1C2F)),
                Color(lightHex: themedQuiet(0x4A93D8), darkHex: themedQuiet(0x4A93D8)),
                Color(lightHex: themedQuiet(0xBBD8F2), darkHex: themedQuiet(0xBBD8F2)),
                Color(lightHex: themedQuiet(0x0E2743), darkHex: themedQuiet(0x0E2743))
            ])
        }
    }
}
