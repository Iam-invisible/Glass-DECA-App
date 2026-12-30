//
//  CoachingReport.swift
//  LCVI DECA Study App
//
//  Groups coaching into three sections: what worked, what to fix and what to
//  try next. Each section uses one tint. Empty rows and sections are hidden.
//

import SwiftUI

struct CoachingReport: View {

    struct Item {
        let title: String
        let body: String
        /// Something for the student to say aloud, drawn as a quote.
        var isSpoken = false
    }

    struct Group: Identifiable {
        /// The title, which is unique within a report. A fresh `UUID` gave
        /// every group a new identity each time the parent's body ran, which
        /// rebuilt all three cards and cross-faded them inside any animation.
        var id: String { title }
        let title: String
        let symbol: String
        let tint: Color
        let items: [Item]

        /// Only the rows the model actually filled in.
        var present: [Item] { items.filter { !$0.body.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty } }
    }

    let groups: [Group]
    /// True when no model reviewed the answer and the report is a checklist.
    var isSelfCheck = false

    private var populated: [Group] { groups.filter { !$0.present.isEmpty } }

    var body: some View {
        VStack(spacing: Metrics.tileGap) {
            ForEach(populated) { group in
                VStack(alignment: .leading, spacing: 14) {
                    // The glyph carries the group's tint and the words take
                    // the ink (§8.62): `emphasis` on a card is 3.63:1 in dark
                    // mode, under the 4.5 a 12pt heading needs.
                    Label {
                        Text(group.title).foregroundStyle(Palette.textPrimary)
                    } icon: {
                        Image(systemName: group.symbol).foregroundStyle(group.tint)
                    }
                    .font(.appSectionTitle)
                    .accessibilityAddTraits(.isHeader)

                    ForEach(Array(group.present.enumerated()), id: \.offset) { index, item in
                        if index > 0 {
                            Divider().overlay(Palette.stroke)
                        }
                        VStack(alignment: .leading, spacing: 6) {
                            // The section tint already carries the category. A
                            // section with one row is named by its own heading.
                            if group.items.count > 1 {
                                Text(item.title)
                                    .font(.appFootnote.weight(.semibold))
                                    .foregroundStyle(Palette.textSecondary)
                                    .accessibilityAddTraits(.isHeader)
                            }
                            AIProse(item.body)
                                .padding(.leading, item.isSpoken ? 14 : 0)
                                .overlay(alignment: .leading) {
                                    if item.isSpoken {
                                        Capsule().fill(Palette.accent).frame(width: 3)
                                    }
                                }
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

    /// Groups the six roleplay feedback fields by purpose.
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
                  items: [Item(title: "Stronger phrasing", body: strongerPhrasing),
                          Item(title: "Suggested order", body: suggestedStructure),
                          Item(title: "Try saying", body: sampleAnswer, isSpoken: true)])
        ])
    }

    /// Groups the six Quick Think feedback fields by purpose.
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
                          Item(title: "Try saying", body: strongerAnswer, isSpoken: true)])
        ])
    }

    /// A self-check stays in one section because no model reviewed the answer.
    static func selfCheck(_ items: [(String, String)]) -> CoachingReport {
        CoachingReport(groups: [
            Group(title: "Check your answer",
                  symbol: "checklist", tint: Palette.accent,
                  items: items.map { Item(title: $0.0, body: $0.1) })
        ], isSelfCheck: true)
    }
}
