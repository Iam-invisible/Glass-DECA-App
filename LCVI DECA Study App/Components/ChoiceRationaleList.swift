//
//  ChoiceRationaleList.swift
//  LCVI DECA Study App
//
//  The four answers with the right one and the student's own marked, and the
//  reason beside each where the question carries one.
//

import SwiftUI

struct ChoiceRationaleList: View {
    let question: QuestionData
    /// The student's answer, so their own wrong pick can be called out rather
    /// than sitting anonymously among the other three.
    var selectedIndex: Int?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(question.choices.enumerated()), id: \.offset) { index, choice in
                if index > 0 { RowLine() }
                row(index: index, choice: choice, rationale: question.rationale(for: index))
            }
        }
    }

    private func row(index: Int, choice: String, rationale: String?) -> some View {
        let isCorrect = index == question.correctIndex
        let isChosen = index == selectedIndex
        let marked = isCorrect || isChosen
        let letter = AnswerLetter(rawValue: index)?.label ?? "?"

        return HStack(alignment: .top, spacing: 12) {
            Group {
                if marked {
                    Image(systemName: isCorrect ? "checkmark" : "xmark")
                        .font(.system(size: 12, weight: .bold))
                } else {
                    Text(letter).font(.appCaptionBold)
                }
            }
            .foregroundStyle(marked ? Palette.card : Palette.textPrimary)
            .frame(width: 28, height: 28)
            .background(Circle().fill(isCorrect ? Palette.success
                                      : isChosen ? Palette.danger : Palette.cardSunken))

            VStack(alignment: .leading, spacing: 4) {
                // The letter stays in words on a marked row, because the
                // explanation names answers by it.
                Text(marked ? "\(letter). \(choice)" : choice)
                    .font(.appCallout.weight(.medium))
                    .foregroundStyle(Palette.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                if let rationale {
                    Text(rationale)
                        .font(.appFootnote)
                        .foregroundStyle(Palette.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(.top, 3)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.vertical, 13)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(letter), \(choice). \(isCorrect ? "Correct." : isChosen ? "Your answer. Incorrect." : "Incorrect.")")
        .accessibilityValue(rationale ?? "")
    }
}
