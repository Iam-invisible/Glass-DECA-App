//
//  CoachingReport.swift
//  LCVI DECA Study App
//
//  What the coach said, in three groups instead of six blocks.
//
//  Roleplay and Quick Think both ask the same model the same six questions and
//  both rendered the answers as a flat list — and they failed in **opposite
//  directions from the same cause.** Quick Think gave every block its own
//  `.appCard()`, so a piece of feedback was **seven cards** down the screen;
//  the roleplay put all six inside one card, so it was a wall. Neither had a
//  hierarchy, which is what was actually missing: the student was handed six
//  equally-weighted things and left to work out how they related.
//
//  **They are three pairs.** Both screens' six are the same three questions
//  asked twice over:
//
//  - **What worked** — the strongest part, and the concept used well
//  - **What to fix** — the weakest part, and the concept that was missing
//  - **Next time** — the phrasing, and what a stronger answer looks like
//
//  So a group is a card and an item is a row inside it, hairline-divided. Three
//  cards where there were seven, and the reader is told *how* to read the six
//  rather than only what they say. Same move §6 records for Progress, where
//  fourteen blocks under nine equal-weight headings became four groups.
//
//  **Colour becomes a channel again.** Quick Think was spending six tints on
//  six blocks — success, emphasis, accent, danger, accent, emphasis — so two
//  pairs collided and the colour said nothing. One tint per group says which of
//  the three questions you are reading, and **`danger` is deliberately not one
//  of them**: §6a's rule is that nothing aimed at the student is ever harsher
//  than concern, and "you missed a concept" is concern. `emphasis` carries it.
//
//  Empty bodies drop their row and an empty group drops entirely, because the
//  model does not always answer all six and a heading over nothing is worse
//  than a shorter report.
//

import SwiftUI

struct CoachingReport: View {

    struct Item {
        let title: String
        let body: String
    }

    struct Group: Identifiable {
        let id = UUID()
        let title: String
        let symbol: String
        let tint: Color
        let items: [Item]

        /// Only the rows the model actually filled in.
        var present: [Item] { items.filter { !$0.body.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty } }
    }

    let groups: [Group]
    /// Set when nothing read the student's answer, which changes what the whole
    /// thing *is* — see `selfCheck(_:)`.
    var isSelfCheck = false

    private var populated: [Group] { groups.filter { !$0.present.isEmpty } }

    var body: some View {
        VStack(spacing: Metrics.stackSpacing) {
            ForEach(populated) { group in
                VStack(alignment: .leading, spacing: 11) {
                    Label(group.title, systemImage: group.symbol)
                        .font(.appCaptionBold)
                        .foregroundStyle(group.tint)
                        .accessibilityAddTraits(.isHeader)

                    ForEach(Array(group.present.enumerated()), id: \.offset) { index, item in
                        if index > 0 {
                            Divider().overlay(Palette.stroke)
                        }
                        VStack(alignment: .leading, spacing: 4) {
                            // The row's own title is `textSecondary` rather than
                            // a second tint. The group already said which of the
                            // three questions this is; tinting the row again is
                            // the colour saying one thing twice.
                            Text(item.title)
                                .font(.appFootnote.weight(.semibold))
                                .foregroundStyle(Palette.textSecondary)
                            AIProse(item.body, style: .compact)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .appCard()
            }
        }
    }
}

// MARK: - The two reports

extension CoachingReport {

    /// Roleplay's six. `wentWell` is on its own in the first group and three sit
    /// in the last, which is lopsided and honest — a judge's note on a whole
    /// presentation has more to say about what to do next than about what
    /// landed.
    static func roleplay(wentWell: String, couldImprove: String, missingConcepts: String,
                         strongerPhrasing: String, suggestedStructure: String,
                         sampleAnswer: String) -> CoachingReport {
        CoachingReport(groups: [
            Group(title: "What worked", symbol: "hand.thumbsup.fill", tint: Palette.success,
                  items: [Item(title: "Strongest part", body: wentWell)]),
            Group(title: "What to fix", symbol: "exclamationmark.triangle.fill", tint: Palette.emphasis,
                  items: [Item(title: "Weakest part", body: couldImprove),
                          Item(title: "Business concepts you missed", body: missingConcepts)]),
            Group(title: "Next time", symbol: "arrow.forward.circle.fill", tint: Palette.accent,
                  items: [Item(title: "Say it like this", body: strongerPhrasing),
                          Item(title: "Structure to aim for", body: suggestedStructure),
                          Item(title: "A stronger answer", body: sampleAnswer)])
        ])
    }

    /// Quick Think's six, which split two apiece.
    static func quickThink(strongest: String, weakest: String, conceptUsedWell: String,
                           conceptMissing: String, moreProfessional: String,
                           strongerAnswer: String) -> CoachingReport {
        CoachingReport(groups: [
            Group(title: "What worked", symbol: "hand.thumbsup.fill", tint: Palette.success,
                  items: [Item(title: "Strongest part", body: strongest),
                          Item(title: "Business concept used well", body: conceptUsedWell)]),
            Group(title: "What to fix", symbol: "exclamationmark.triangle.fill", tint: Palette.emphasis,
                  items: [Item(title: "Weakest part", body: weakest),
                          Item(title: "Business concept missing", body: conceptMissing)]),
            Group(title: "Next time", symbol: "arrow.forward.circle.fill", tint: Palette.accent,
                  items: [Item(title: "Say it more professionally", body: moreProfessional),
                          Item(title: "A stronger answer", body: strongerAnswer)])
        ])
    }

    /// **Self-check is one group, not three, and that is the honest shape.**
    ///
    /// With no AI on the device nothing has read the answer, so there is no
    /// "what worked" — there is only a list of things to check it against.
    /// Splitting a checklist into findings would be the screen claiming to know
    /// something it does not, which is the §2.4 posture applied to coaching
    /// rather than to answers.
    static func selfCheck(_ items: [(String, String)]) -> CoachingReport {
        CoachingReport(groups: [
            Group(title: "Check your answer against these",
                  symbol: "checklist", tint: Palette.accent,
                  items: items.map { Item(title: $0.0, body: $0.1) })
        ], isSelfCheck: true)
    }
}
