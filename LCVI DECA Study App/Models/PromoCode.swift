//
//  PromoCode.swift
//  LCVI DECA Study App
//
//  Public test codes for cosmetic shop state. Do not use them to protect paid
//  content, study content or any other sensitive action.
//

import Foundation

enum PromoCode: String, CaseIterable {
    /// Unlocks every shop item and every achievement, and adds test coins.
    case unlockEverything = "GLASSUNLOCK"
    /// Clears ownership and coins, then restores default selections.
    case resetEverything = "GLASSRESET"
    /// What `GLASSRESET` does, and every achievement locked as well,
    /// including ones earned by studying.
    case lockEverything = "GLASSLOCK"
    #if DEBUG
    /// Loads screenshot data after clearing progress. Debug builds only.
    case previewState = "GLASSPREVIEW"
    #endif

    /// Matched case- and whitespace-insensitively; nobody types a code exactly.
    init?(entry: String) {
        let cleaned = entry
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .uppercased()
        guard let match = PromoCode.allCases.first(where: { $0.rawValue == cleaned }) else {
            return nil
        }
        self = match
    }

    var confirmation: String {
        switch self {
        case .unlockEverything: return "Every Shop item and achievement unlocked, and coins topped up."
        case .resetEverything:  return "Reset. Nothing owned and no coins. Achievements from GLASSUNLOCK are locked again."
        case .lockEverything:   return "Everything locked. Nothing owned and no coins, and every achievement is locked again."
        #if DEBUG
        case .previewState:     return "Preview state loaded."
        #endif
        }
    }

    /// Enough to buy anything without being so large the balance stops
    /// looking like a number.
    static let unlockGrant = 9_999
}
