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
    /// True when no model reviewed the answer and the report is a checklist.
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
                            // The section tint already carries the category.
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
                          Item(title: "Suggested structure", body: suggestedStructure),
                          Item(title: "A stronger answer", body: sampleAnswer)])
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
                          Item(title: "A stronger answer", body: strongerAnswer)])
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
