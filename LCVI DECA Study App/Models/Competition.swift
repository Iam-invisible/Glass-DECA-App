//
//  Competition.swift
//  LCVI DECA Study App
//
//  Which round the student is counting down to, and what the last two weeks
//  before it should hold. Glass ships no official dates: the student types
//  theirs in.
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
}

/// The one thing to do next in the last two weeks.
enum FinalDays {
    static let window = 1...14

    enum Suggestion {
        case exam, cram, roleplay
    }

    /// An exam a week, and Exam Cram between them. An event with no exam in
    /// its season gets a roleplay.
    static func suggestion(daysLeft: Int?, hasExam: Bool, lastExam: Date?,
                           now: Date = Date(), calendar: Calendar = .current) -> Suggestion? {
        guard let daysLeft, window.contains(daysLeft) else { return nil }
        guard hasExam else { return .roleplay }
        guard let lastExam,
              let gap = calendar.dateComponents([.day], from: calendar.startOfDay(for: lastExam),
                                                to: calendar.startOfDay(for: now)).day,
              gap < 7 else { return .exam }
        return .cram
    }
}
