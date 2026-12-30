//
//  CompetitionCards.swift
//  LCVI DECA Study App
//
//  What Today asks once a competition date has gone.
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
