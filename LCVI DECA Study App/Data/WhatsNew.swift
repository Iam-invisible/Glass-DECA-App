//
//  WhatsNew.swift
//  LCVI DECA Study App
//
//  What an update brings, shown once to a student who had already set Glass
//  up before it. A fresh install never sees it: onboarding and the tour cover
//  the same ground, and `OnboardingView.finish()` marks this version seen.
//
//  To announce a later update, rewrite `items` and raise `version`. Everyone
//  whose stored version is lower is asked once more.
//

import Foundation

enum WhatsNew {
    /// Compared with `UserSettings.seenWhatsNewVersion`, which is 0 on any
    /// install that has never been shown a list.
    static let version = 2

    struct Item: Identifiable {
        let symbol: String
        let title: String
        let detail: String
        var id: String { title }
    }

    /// The five changes a student would not find alone. The rest are left out
    /// because they show themselves where they are used, like the calculator
    /// on a question. Keep it to about five: a longer list is not read.
    static let items: [Item] = [
        Item(symbol: "square.stack",
             title: "A new look",
             detail: "Glass now has three places: Today, Concepts and You. The Shop, Settings and your wallet are all in You."),
        Item(symbol: "flag",
             title: "A plan for competition day",
             detail: "Add your dates from Today and get one thing to do each day. It follows your round, and counts down to your exam if that comes first."),
        Item(symbol: "play.rectangle.on.rectangle",
             title: "150 concepts to swipe through",
             detail: "Each one explains an idea with a picture, and your phone can read it to you. Underlined words in a practice question open the same pages."),
        Item(symbol: "timer",
             title: "Leave an exam and come back",
             detail: "A cluster exam now saves as you go. You can also share a code so a friend gets the same questions."),
        Item(symbol: "mic",
             title: "Roleplays out loud",
             detail: "Record yourself and listen back. The judge now asks two questions at the end, with a minute to answer each one.")
    ]

    /// Kept for students who go straight from 1.0 to 3.0. The bank totals are
    /// enforced by `check_questions.py` and `check_roleplays.py`; the
    /// achievement total comes from `AchievementService.definitions`.
    static let earlier: [Item] = [
        Item(symbol: "books.vertical",
             title: "7,500 practice questions",
             detail: "The bank has grown from 600 to 7,500 questions, with 1,250 in each cluster. There are also 600 roleplays and 1,200 Quick Think prompts."),
        Item(symbol: "square.grid.2x2",
             title: "Combined exams",
             detail: "Principles and prepared events now practise across all six clusters. If you had chosen one of those events, Glass has moved you to its combined exam. You can change this in Settings under Cluster."),
        Item(symbol: "wallet.pass",
             title: "An achievement wallet",
             detail: "There are now 36 achievements, and past work counts toward them. Tap the wallet in You to see yours."),
        Item(symbol: "paintpalette",
             title: "Themes and icons",
             detail: "A colour theme now changes every screen. If you bought the retired Teal or Clay theme, you own Green or Orange instead. Icons you bought before unlock the new ones in matching colours.")
    ]
}
