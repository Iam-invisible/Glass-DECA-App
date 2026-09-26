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
    static let version = 1

    struct Item: Identifiable {
        let symbol: String
        let title: String
        let detail: String
        var id: String { title }
    }

    /// Biggest change first. Counts are taken from the code, not remembered:
    /// the question, roleplay and Quick Think totals are what
    /// `check_questions.py` and `check_roleplays.py` enforce, and the
    /// achievement count is `AchievementService.definitions`.
    static let items: [Item] = [
        Item(symbol: "books.vertical",
             title: "7,500 practice questions",
             detail: "The bank has grown from 600 questions to 7,500, with 1,250 in every cluster. Many new questions use short real-world situations like the ones on the exam, and some include a chart to read. General business questions now cover ideas tested on every exam. Roleplays and Quick Think prompts have grown to 600 and 1,200."),
        Item(symbol: "doc.text",
             title: "Cluster exams",
             detail: "Mock exams are now called cluster exams. A full one runs 100 questions in 70 minutes."),
        Item(symbol: "square.grid.2x2",
             title: "Combined exams",
             detail: "Principles events and prepared events now practise across all six clusters. If you had chosen one of those events, Glass has moved you to its combined exam. You can change it in Settings under Cluster."),
        Item(symbol: "wallet.pass",
             title: "Your profile and wallet",
             detail: "Tap Profile on the Progress tab to see your study card. Swipe it down to open your wallet, where each achievement you earn is kept as a card."),
        Item(symbol: "rosette",
             title: "36 achievements",
             detail: "They run from Common to Legendary, and rarer ones pay more coins. Work you have already done counts, so finish a session to collect them."),
        Item(symbol: "paintpalette",
             title: "Themes for the whole app",
             detail: "A colour theme now changes every screen. Teal and Clay are retired: if you bought one, you now own Green or Orange instead."),
        Item(symbol: "calendar",
             title: "Your month on Progress",
             detail: "A calendar shows the days you studied, with your streak drawn through it. On Study, the flame grows as your streak does."),
        Item(symbol: "arrow.triangle.branch",
             title: "Help choosing a cluster",
             detail: "A short quiz in Settings suggests the clusters and events that suit you."),
        Item(symbol: "figure.arms.open",
             title: "Settings for Glass alone",
             detail: "Accessibility in Settings sets text size and motion for this app only. Haptics also have a strength setting now."),
    ]
}
