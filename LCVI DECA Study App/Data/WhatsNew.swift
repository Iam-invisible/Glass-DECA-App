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

    /// Changes since 1.0, with the ones that affect studying first. The bank
    /// totals are enforced by `check_questions.py` and `check_roleplays.py`;
    /// the achievement total comes from `AchievementService.definitions`.
    static let items: [Item] = [
        Item(symbol: "books.vertical",
             title: "7,500 practice questions",
             detail: "The bank has grown from 600 to 7,500 questions, with 1,250 in each cluster. Many new questions put you in a short business situation, some include a chart, and every cluster now has general business questions."),
        Item(symbol: "person.2",
             title: "More roleplays and Quick Thinks",
             detail: "There are now 600 roleplays and 1,200 Quick Think prompts across the six clusters."),
        Item(symbol: "doc.text",
             title: "Cluster exams for your event",
             detail: "Mock exams are now called cluster exams. Choose a full 100-question, 70-minute exam, a shorter 25-question exam, or your own setup. The question mix follows the available blueprint for your exam."),
        Item(symbol: "square.grid.2x2",
             title: "Combined exams",
             detail: "Principles and prepared events now practise across all six clusters. If you had chosen one of those events, Glass has moved you to its combined exam. You can change this in Settings under Cluster."),
        Item(symbol: "wallet.pass",
             title: "A profile and achievement wallet",
             detail: "Tap Profile on Progress to see your study card, then swipe down to open your wallet. It holds the achievement cards you earn. There are now 36 achievements, and past work counts toward them."),
        Item(symbol: "paintpalette",
             title: "Themes across Glass",
             detail: "A colour theme now changes every screen. If you bought the retired Teal or Clay theme, you now own Green or Orange instead."),
        Item(symbol: "app.badge",
             title: "New icons in the Shop",
             detail: "Icons you bought before now unlock their matching Michroma G colours. The new Glass wordmark icons are separate purchases."),
        Item(symbol: "calendar",
             title: "A calendar on Progress",
             detail: "See the days you studied and follow your streak through the month. The flame on Study grows with your streak."),
        Item(symbol: "arrow.triangle.branch",
             title: "Help choosing a cluster",
             detail: "If you are undecided, a short quiz in Settings suggests clusters and events to explore."),
        Item(symbol: "figure.arms.open",
             title: "More control in Settings",
             detail: "Set text size and motion for Glass without changing your phone's settings. You can also choose how strong the haptics feel."),
    ]
}
