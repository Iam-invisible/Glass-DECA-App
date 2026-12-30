//
//  CompetitionCards.swift
//  LCVI DECA Study App
//
//  What Today adds around a competition date: one suggestion in the last two
//  weeks, and a question once the day has gone.
//

import SwiftUI

/// Asked from the day after the date until it is answered.
struct CompetitionResultCard: View {
    let stage: CompetitionStage
    let onAdvance: () -> Void
    let onFinish: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 4) {
                Text("How did \(stage.name) go?")
                    .font(.appSectionTitle)
                    .tracking(-0.4)
                    .foregroundStyle(Palette.textPrimary)
                    .accessibilityAddTraits(.isHeader)
                Text(detail)
                    .font(.appCallout)
                    .foregroundStyle(Palette.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if stage.next == nil {
                SecondaryButton(title: "Finish this season", action: onFinish)
            } else {
                AdaptiveStack(horizontalSpacing: 8, verticalSpacing: 8) {
                    SecondaryButton(title: "I'm done this year", action: onFinish)
                    PrimaryButton(title: "I advanced", minHeight: 54, action: onAdvance)
                }
            }
        }
        .appCard()
    }

    private var detail: String {
        guard let next = stage.next else {
            return "This clears the date. Your progress stays, and you can add regionals when you have the next date."
        }
        return "Answer when you have your results. If you advanced, you can add the date for \(next.name)."
    }
}

/// The one thing worth doing next, with the days left beside it.
struct FinalDaysCard: View {
    let suggestion: FinalDays.Suggestion
    let daysLeft: Int
    let stage: CompetitionStage
    let action: () -> Void

    var body: some View {
        PageSection(title: "Before \(stage.name)",
                    note: daysLeft == 1 ? "Tomorrow" : "\(daysLeft) days left") {
            PlainRowButton(row: row)
        }
    }

    private var row: PlainRow {
        switch suggestion {
        case .exam:
            return PlainRow(title: "Take a cluster exam", value: "",
                            detail: "You haven't taken one in the last 7 days.",
                            symbol: "timer", action: action)
        case .cram:
            return PlainRow(title: "Do an Exam Cram", value: "",
                            detail: "A short timed session on what you miss most.",
                            symbol: "bolt.horizontal", action: action)
        case .roleplay:
            return PlainRow(title: "Practise a roleplay", value: "",
                            detail: "Time the preparation as you would on the day.",
                            symbol: "bubble.left.and.bubble.right", action: action)
        }
    }
}
