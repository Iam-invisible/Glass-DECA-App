//
//  TodayState.swift
//  LCVI DECA Study App
//
//  Where the day stands: the count, the goal and the words that go with them.
//

import SwiftUI

/// Today's two goals as one line of words.
struct TodayState: Equatable {
    let answered: Int
    let goal: Int
    let quickThinkDone: Int
    let quickThinkGoal: Int
    /// False for events that never score a roleplay, which have no such goal.
    let countsQuickThink: Bool

    var questionsMet: Bool { answered >= goal }
    var quickThinksLeft: Int {
        countsQuickThink ? max(0, max(1, quickThinkGoal) - quickThinkDone) : 0
    }
    var allMet: Bool { questionsMet && quickThinksLeft == 0 }

    var fraction: Double {
        goal <= 0 ? 1 : min(1, Double(answered) / Double(goal))
    }

    var title: String {
        if allMet { return "Done today" }
        if fraction >= 0.7 { return "Nearly there" }
        if answered == 0 && quickThinkDone == 0 { return "Start today" }
        return "Keep going"
    }
}
