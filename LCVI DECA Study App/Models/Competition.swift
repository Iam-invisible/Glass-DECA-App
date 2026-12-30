//
//  Competition.swift
//  LCVI DECA Study App
//
//  Which round the student is counting down to. Glass ships no official dates:
//  the student types theirs in. `StudyPlan` is what to do on the way there.
//

import Foundation

/// The rounds of a season, in order.
enum CompetitionStage: String, CaseIterable, Identifiable {
    case regionals, provincials, internationals

    var id: String { rawValue }

    /// At the start of a line.
    var title: String {
        switch self {
        case .regionals:      return "Regionals"
        case .provincials:    return "Provincials"
        case .internationals: return "Internationals"
        }
    }

    /// Inside a sentence.
    var name: String { title.lowercased() }

    var next: CompetitionStage? {
        switch self {
        case .regionals:      return .provincials
        case .provincials:    return .internationals
        case .internationals: return nil
        }
    }

    /// The round a date added now is most likely for. Only what the page opens
    /// on: the student can change it.
    static func likely(on date: Date = Date()) -> CompetitionStage {
        switch Calendar.current.component(.month, from: date) {
        case 12, 1, 2: return .provincials
        case 3, 4:     return .internationals
        default:       return .regionals
        }
    }
}

/// A day the student is counting down to.
struct Milestone: Equatable {
    let date: Date
    /// Follows "12 days to".
    let name: String
}
