//
//  InputSanitizer.swift
//  LCVI DECA Study App
//
//  Validates and cleans typed or imported content before storage and model use.
//  Stored questions always have four choices and a valid answer index.
//

import Foundation

// MARK: - Limits

/// Text limits that protect memory, interface performance and model context.
enum InputLimits {
    static let questionText = 2_000
    static let choice = 600
    static let explanation = 4_000
    static let rationale = 1_200
    static let tag = 40
    static let tagCount = 12
    static let indicatorCode = 24
    static let indicatorCount = 12
    static let examType = 120

    /// Roleplay transcripts and Quick Think answers, which are the longest
    /// things a student produces in one go.
    static let freeResponse = 12_000

    /// What a restored roleplay or Quick Think field may carry. The app saves
    /// these uncapped, so a genuine backup can hold more than `freeResponse`;
    /// this bounds only a crafted file, never a real presentation.
    static let restoredText = 200_000

    /// What any single field is allowed to contribute to a model prompt.
    static let promptField = 4_000

    /// Roughly how much of a student's own writing, transcript and notes
    /// together, each model can read in one request, at about four characters
    /// a token. The downloaded coach has 2,048 tokens and Apple's model 4,096,
    /// and the scenario, the rules and the reply take the rest. Past these a
    /// roleplay can fail on every retry, so the screen says why instead.
    static let localCoachReading = 3_500
    static let appleModelReading = 11_000
}

// MARK: - Strings

extension String {

    /// Trims, caps, and removes control characters except tabs and newlines.
    func sanitized(maxLength: Int) -> String {
        let cleaned = String(unicodeScalars.filter { scalar in
            scalar == "\n" || scalar == "\t"
                || (!CharacterSet.controlCharacters.contains(scalar)
                    && !scalar.properties.isDefaultIgnorableCodePoint)
        })
        let trimmed = cleaned.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count > maxLength else { return trimmed }
        return String(trimmed.prefix(maxLength)).trimmingCharacters(in: .whitespacesAndNewlines) + "…"
    }

    /// Prepared for interpolation into a model prompt.
    ///
    /// Removes fence closers and repeated blank lines before prompt interpolation.
    func promptSafe(maxLength: Int = InputLimits.promptField) -> String {
        var text = sanitized(maxLength: maxLength)
        text = text.replacingOccurrences(of: "```", with: "'''")
        while text.contains("\n\n\n") {
            text = text.replacingOccurrences(of: "\n\n\n", with: "\n\n")
        }
        return text
    }
}

// MARK: - Questions

extension QuestionData {

    /// True when this can be displayed and answered without special-casing.
    ///
    /// Deliberately narrow: it asks only what the rest of the app assumes,
    /// which is four choices and a correct answer among them.
    var isStructurallyValid: Bool {
        choices.count == 4
            && choices.allSatisfy { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
            && (0..<4).contains(correctIndex)
            && !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    /// Returns a safe four-choice copy with a clamped answer index.
    func sanitized() -> QuestionData {
        var copy = self

        copy.text = text.sanitized(maxLength: InputLimits.questionText)
        copy.explanation = explanation.sanitized(maxLength: InputLimits.explanation)
        copy.examType = examType.sanitized(maxLength: InputLimits.examType)

        var fixedChoices = choices
            .prefix(4)
            .map { $0.sanitized(maxLength: InputLimits.choice) }
        while fixedChoices.count < 4 { fixedChoices.append("—") }
        copy.choices = fixedChoices.map { $0.isEmpty ? "—" : $0 }

        copy.correctIndex = min(max(correctIndex, 0), 3)

        // Rationales are optional, so an odd count is normalised to either
        // none at all or exactly four; never a partial array that would make
        // `rationale(for:)` answer for some choices and not others.
        if choiceRationales.contains(where: { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }) {
            var fixed = choiceRationales
                .prefix(4)
                .map { $0.sanitized(maxLength: InputLimits.rationale) }
            while fixed.count < 4 { fixed.append("") }
            copy.choiceRationales = fixed
        } else {
            copy.choiceRationales = []
        }

        copy.tags = tags
            .prefix(InputLimits.tagCount)
            .map { $0.sanitized(maxLength: InputLimits.tag) }
            .filter { !$0.isEmpty }

        copy.performanceIndicators = performanceIndicators
            .prefix(InputLimits.indicatorCount)
            .map { $0.sanitized(maxLength: InputLimits.indicatorCode) }
            .filter { !$0.isEmpty }

        return copy
    }
}
