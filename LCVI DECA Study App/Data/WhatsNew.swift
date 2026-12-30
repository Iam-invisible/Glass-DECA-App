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

    /// What 3.0 brings, with the changes that affect studying first.
    static let items: [Item] = [
        Item(symbol: "square.stack",
             title: "A new look",
             detail: "Glass now has three places: Today, Concepts and You. The Shop, Settings and your wallet are all in You."),
        Item(symbol: "play.rectangle.on.rectangle",
             title: "150 concepts to swipe through",
             detail: "Concepts explains one idea at a time with a picture. Underlined words in a practice question open the same pages."),
        Item(symbol: "headphones",
             title: "Listen to concepts",
             detail: "Your phone can read the pages to you, with the screen locked too. Look for the headphones on a concept."),
        Item(symbol: "flag",
             title: "A plan for competition day",
             detail: "Add your dates from Today and get one thing to do each day. It follows your round, and counts down to your exam if that comes first."),
        Item(symbol: "target",
             title: "What's costing you marks",
             detail: "The You screen shows which exam areas to work on first. Daily practice gives you more new questions from them."),
        Item(symbol: "questionmark.bubble",
             title: "Questions from the judge",
             detail: "After a roleplay the judge asks two questions, with a minute to answer each one."),
        Item(symbol: "timer",
             title: "Leave an exam and come back",
             detail: "A cluster exam now saves as you go. When you finish, it shows where your time went."),
        Item(symbol: "person.2",
             title: "The same exam as a friend",
             detail: "Share a code and you both get the same questions. You can send your score as a picture."),
        Item(symbol: "mic",
             title: "Record your roleplay",
             detail: "Listen back, then check your pace and the words you lean on if your phone can do it without the internet. Recordings stay on your phone."),
        Item(symbol: "doc.text",
             title: "Help with prepared events",
             detail: "The Library has an outline and a checklist for every written entry and pitch deck, with judge questions to practise."),
        Item(symbol: "x.squareroot",
             title: "A calculator and a formula sheet",
             detail: "Practice and cluster exams have a scientific calculator. All 64 formulas are in the Library with a quick drill."),
        Item(symbol: "strikethrough",
             title: "Cross out answers",
             detail: "Hold an answer to rule it out while you decide. This works in practice and in cluster exams."),
        Item(symbol: "arrow.counterclockwise",
             title: "Try the ones you missed",
             detail: "Answer them again straight after a session. If a right answer was a guess, say so and the question comes back tomorrow."),
        Item(symbol: "snowflake",
             title: "A streak freeze to start with",
             detail: "Everyone now has a freeze from the first day. It covers one missed day so your streak carries on.")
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
