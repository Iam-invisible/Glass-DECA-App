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
                Color(lightHex: themedQuiet(0x0E2453), darkHex: themedQuiet(0x0E2453)),
                Color(lightHex: themedQuiet(0x427CFA), darkHex: themedQuiet(0x427CFA)),
                Color(lightHex: themedQuiet(0xD3E2FE), darkHex: themedQuiet(0xD3E2FE)),
                Color(lightHex: themedQuiet(0x204EB3), darkHex: themedQuiet(0x204EB3)),
                Color(lightHex: themedQuiet(0x0A1A3A), darkHex: themedQuiet(0x0A1A3A)),
                Color(lightHex: themedQuiet(0x538AFF), darkHex: themedQuiet(0x538AFF)),
                Color(lightHex: themedQuiet(0xC0D5FE), darkHex: themedQuiet(0xC0D5FE)),
                Color(lightHex: themedQuiet(0x0E2453), darkHex: themedQuiet(0x0E2453))
            ])
        }
    }
}
