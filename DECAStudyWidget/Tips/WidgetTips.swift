//
//  WidgetTips.swift
//  DECAStudyWidget
//
//  Original daily study facts stored in the widget target. These are not
//  official DECA material. `Scripts/check_tips.py` validates the corpus.
//

import Foundation

enum WidgetTips {

    /// Returns the tip pool for a stored study-track key.
    static func all(for clusterKey: String) -> [String] {
        switch clusterKey {
        case "marketing":                 return marketing
        case "finance":                   return finance
        case "hospitality":               return hospitality
        case "businessManagement":        return businessManagement
        case "entrepreneurship":          return entrepreneurship
        case "personalFinancialLiteracy": return personalFinance
        // The three tracks that draw on every cluster. `businessCore` is the
        // key older builds wrote, so a snapshot from one still reads.
        case "businessCore", "businessAdministrationCore",
             "ontarioPrepared", "undecided":
            return everything
        default:                          return marketing
        }
    }

    /// All six clusters' facts, in a fixed order. Fixed matters: the
    /// permutation is seeded from the salt and the key, so the pool it walks
    /// has to be the same array on every refresh or the same day would land on
    /// a different fact.
    static let everything: [String] = marketing + finance + hospitality
        + businessManagement + entrepreneurship + personalFinance

    /// Stable daily tip from an install-specific shuffled order. A full pool is
    /// shown before that install repeats an item.
    static func tip(clusterKey: String, salt: UInt64, on date: Date = Date()) -> String {
        let pool = all(for: clusterKey)
        guard !pool.isEmpty else { return "" }

        // The order is per cluster as well as per install, so switching cluster
        // does not resume someone else's position in a different list.
        var rng = TipRandom(seed: salt ^ stableHash(clusterKey))
        var order = Array(pool.indices)
        for i in stride(from: order.count - 1, to: 0, by: -1) {
            order.swapAt(i, Int(rng.next() % UInt64(i + 1)))
        }
        return pool[order[dayIndex(date) % order.count]]
    }

    /// Calendar days since 1 January 2001, in the student's own time zone, so
    /// the tip turns over at their midnight rather than at UTC's.
    ///
    /// Counted in days, not seconds. Dividing local midnight by 86,400 moved
    /// by an hour at each clock change wherever the offset crosses UTC, so
    /// London saw one fact twice in spring and skipped one in autumn. This
    /// gives the same number as before for every zone at or behind UTC.
    static func dayIndex(_ date: Date) -> Int {
        let gregorian = Calendar(identifier: .gregorian)
        guard let origin = gregorian.date(from: DateComponents(year: 2001, month: 1, day: 1)) else { return 0 }
        let days = gregorian.dateComponents([.day], from: origin, to: gregorian.startOfDay(for: date)).day ?? 0
        return max(0, days)
    }

    /// FNV-1a. `hashValue` is salted per process and would hand back a
    /// different order on every launch.
    private static func stableHash(_ s: String) -> UInt64 {
        var hash: UInt64 = 0xCBF2_9CE4_8422_2325
        for byte in s.utf8 {
            hash ^= UInt64(byte)
            hash = hash &* 0x0000_0100_0000_01B3
        }
        return hash
    }
}

/// A seedable generator. `SystemRandomNumberGenerator` cannot be seeded, and
/// this needs the same order tomorrow that it produced today.
///
/// SplitMix64, the same one the app uses to shuffle answer choices. Duplicated
/// rather than shared because the extension cannot import the app. The same
/// reason `WidgetSnapshot` exists twice.
struct TipRandom: RandomNumberGenerator {
    private var state: UInt64

    init(seed: UInt64) { state = seed }

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}
