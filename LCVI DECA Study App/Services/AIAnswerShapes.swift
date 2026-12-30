//
//  AIAnswerShapes.swift
//  LCVI DECA Study App
//
//  The parts each AI answer is made of. Apple's model is held to these while it
//  writes, so it cannot leave a part out or add a preamble. The downloaded coach
//  is asked for the same labels in words, and both end up as the same labelled
//  text, which is what `AIProse` and the report parsers read.
//

import Foundation

#if canImport(FoundationModels)
import FoundationModels
#endif

// MARK: - Which answer

/// One of the answers the app asks for.
nonisolated enum AIAnswerShape {
    case wrongAnswer(correctLetter: String)
    case rightAnswer
    case roleplayTips
    case studyAdvice
    case judge
    case quickThink

    /// The label the answer starts with. Anything written before it is dropped.
    var opening: String {
        switch self {
        case .wrongAnswer:  return "Where you went wrong:"
        case .rightAnswer:  return "Why it works:"
        case .roleplayTips: return "Build it around:"
        case .studyAdvice:  return "Biggest gap:"
        case .judge:        return "WENT WELL:"
        case .quickThink:   return "STRONGEST:"
        }
    }

    /// What the downloaded coach is asked to write. It is far smaller than
    /// Apple's model and cannot be held to a shape, so this is said in words.
    var spelledOut: String {
        switch self {
        case .wrongAnswer(let letter):
            return """
            Write exactly three lines to the student as "you", each starting with its label. Use short \
            sentences:

            Where you went wrong: one or two sentences on why the option you chose is wrong.
            Why \(letter) is right: one or two sentences on why it is the better business answer.
            Exam tip: one short sentence on recognising this on the exam.
            Write no other lines, no bullets and no markdown.
            """
        case .rightAnswer:
            return """
            Write exactly three lines to the student as "you", each starting with its label. Use short \
            sentences:

            Why it works: one or two sentences on why it is the best answer, naming the business concept.
            Watch out for: one sentence on the trap that catches students on questions like this one.
            Exam tip: one short sentence on spotting this quickly under time.
            Write no other lines, no bullets and no markdown.
            """
        case .roleplayTips:
            return """
            Give preparation tips in exactly this layout, with one short sentence after each number and label:

            Build it around:
            1. the first part of the presentation
            2. the second part
            3. the third part
            Lead with: the performance indicator to open on, and why.
            Judges reward: one thing students usually forget.
            Write no other lines and no markdown.
            """
        case .studyAdvice:
            return """
            Answer in exactly this layout:

            Biggest gap: one short sentence naming it.
            What to do:
            1. Two or three words naming the step: one sentence saying what to do.
            Write three or four numbered steps like that, in the order to do them. The last step is a \
            practice activity. No other lines and no markdown.
            """
        case .judge:
            return """
            Act as the judge. Reply using EXACTLY these labels, each on its own line, each followed by \
            one or two short sentences and nothing else:

            WENT WELL:
            IMPROVE:
            MISSING:
            PHRASING:
            STRUCTURE:
            SAMPLE:
            SCORES:

            For PHRASING, write You said: with one sentence copied from the student, then Say instead: \
            with a more professional version.
            For STRUCTURE, write three numbered steps for a better presentation, each on its own line.
            For SAMPLE, write two to three sentences of a stronger opening the student could say aloud.
            For SCORES, output exactly eight integers from 1 to 5 separated by commas, in this order: \
            understanding, indicators, professionalism, creativity, clarity, persuasiveness, \
            practicality, reasoning. Output only the numbers on that line.
            """
        case .quickThink:
            return """
            Reply using EXACTLY these labels, each on its own line, each followed by one short sentence \
            except SAMPLE, which may use three:

            STRONGEST:
            WEAKEST:
            CONCEPT USED:
            CONCEPT MISSING:
            REPHRASE:
            SAMPLE:

            For REPHRASE, write You said: with one sentence copied from the student, then Say instead: \
            with a more professional version.
            For SAMPLE, write a stronger version of the whole answer the student could say aloud.
            """
        }
    }
}

// MARK: - Apple's model

#if canImport(FoundationModels)

// The descriptions are read by the model, and properties are written in the
// order they are declared. All of them speak to the student.

@available(iOS 26.0, *)
@Generable
nonisolated struct WrongAnswerShape {
    @Guide(description: "Why the option they chose is wrong, to the student as you. One or two short sentences.")
    var mistake: String
    @Guide(description: "Why the correct answer is right. One or two short sentences.")
    var reason: String
    @Guide(description: "How to recognise this kind of question on the exam, without this question's names or numbers. One short sentence.")
    var tip: String
}

@available(iOS 26.0, *)
@Generable
nonisolated struct RightAnswerShape {
    @Guide(description: "The reasoning that makes the correct answer right, from the reason given. One or two short sentences.")
    var reason: String
    @Guide(description: "The mistake other students make on a question like this, which this student avoided. One short sentence.")
    var trap: String
    @Guide(description: "How to spot this kind of question on the exam, without this question's names or numbers. One short sentence.")
    var tip: String
}

@available(iOS 26.0, *)
@Generable
nonisolated struct RoleplayTipsShape {
    @Guide(description: "What to present in this scenario, in speaking order. One short sentence each, starting with a verb.", .count(3))
    var parts: [String]
    @Guide(description: "Which performance indicator to open on, in plain words without its code, and why. One sentence.")
    var lead: String
    @Guide(description: "One thing judges reward in this scenario that students usually forget. One sentence.")
    var reward: String
}

@available(iOS 26.0, *)
@Generable
nonisolated struct StudyStepShape {
    @Guide(description: "A name for the step, two to four words, no code.")
    var name: String
    @Guide(description: "What to do, specifically. One short sentence.")
    var action: String
}

@available(iOS 26.0, *)
@Generable
nonisolated struct StudyAdviceShape {
    @Guide(description: "The student's biggest gap, to the student as you, in plain words without its code. One short sentence.")
    var gap: String
    @Guide(description: "Study steps in the order to do them. The last one is a practice activity.", .count(3))
    var steps: [StudyStepShape]
}

@available(iOS 26.0, *)
@Generable
nonisolated struct JudgeShape {
    @Guide(description: "What the student did best, as you. One or two short sentences.")
    var wentWell: String
    @Guide(description: "What to fix first, as you. One or two short sentences.")
    var improve: String
    @Guide(description: "The business concept they left out and why it matters here. One or two short sentences.")
    var missing: String
    @Guide(description: "One weak sentence copied exactly from the student's presentation.")
    var theirSentence: String
    @Guide(description: "That same sentence with the same meaning, reworded so it sounds professional. It is still the student speaking to the judge, never advice.")
    var betterSentence: String
    @Guide(description: "Steps for a better presentation of this scenario. One short sentence each, starting with a verb.", .count(3))
    var structure: [String]
    @Guide(description: "A stronger opening in the student's own voice, as they would say it to the judge. Two or three sentences.")
    var sample: String
    @Guide(description: "Scores from 1 to 5 in this order: understanding, indicators, professionalism, creativity, clarity, persuasiveness, practicality, reasoning.", .count(8), .element(.range(1...5)))
    var scores: [Int]
}

@available(iOS 26.0, *)
@Generable
nonisolated struct QuickThinkShape {
    @Guide(description: "The strongest part of the student's answer, as you. One short sentence.")
    var strongest: String
    @Guide(description: "The weakest part of the student's answer, as you. One short sentence.")
    var weakest: String
    @Guide(description: "A business concept the student used and how. One short sentence.")
    var conceptUsed: String
    @Guide(description: "A business concept the student left out and why it matters here. One short sentence.")
    var conceptMissing: String
    @Guide(description: "One weak sentence copied exactly from the student's answer.")
    var theirSentence: String
    @Guide(description: "That same sentence with the same meaning, reworded so it sounds professional. It is still the student speaking to the judge, never advice.")
    var betterSentence: String
    @Guide(description: "A stronger answer to the scenario in the student's own voice, as they would say it aloud. Three sentences.")
    var sample: String
}

// MARK: As labelled text

/// Turns what has been written so far into labelled text, one part to a line.
@available(iOS 26.0, *)
nonisolated enum AIAnswerText {

    static func of(_ answer: WrongAnswerShape.PartiallyGenerated, letter: String) -> String {
        lines(("Where you went wrong", answer.mistake), ("Why \(letter) is right", answer.reason),
              ("Exam tip", answer.tip))
    }

    static func of(_ answer: RightAnswerShape.PartiallyGenerated) -> String {
        lines(("Why it works", answer.reason), ("Watch out for", answer.trap), ("Exam tip", answer.tip))
    }

    static func of(_ answer: RoleplayTipsShape.PartiallyGenerated) -> String {
        lines(("Build it around", numbered(answer.parts)), ("Lead with", answer.lead),
              ("Judges reward", answer.reward))
    }

    static func of(_ answer: StudyAdviceShape.PartiallyGenerated) -> String {
        let steps = answer.steps?.compactMap { step -> String? in
            guard let name = step.name, let action = step.action else { return nil }
            return "\(name.trimmingCharacters(in: CharacterSet(charactersIn: " :."))): \(action)"
        }
        return lines(("Biggest gap", answer.gap), ("What to do", numbered(steps)))
    }

    static func of(_ answer: JudgeShape.PartiallyGenerated) -> String {
        // Half a list of scores is not a score.
        let scores = answer.scores.flatMap { $0.count == 8 ? $0.map(String.init).joined(separator: ", ") : nil }
        return lines(("WENT WELL", answer.wentWell), ("IMPROVE", answer.improve), ("MISSING", answer.missing),
                     ("PHRASING", rewrite(answer.theirSentence, answer.betterSentence)),
                     ("STRUCTURE", numbered(answer.structure)), ("SAMPLE", answer.sample), ("SCORES", scores))
    }

    static func of(_ answer: QuickThinkShape.PartiallyGenerated) -> String {
        lines(("STRONGEST", answer.strongest), ("WEAKEST", answer.weakest),
              ("CONCEPT USED", answer.conceptUsed), ("CONCEPT MISSING", answer.conceptMissing),
              ("REPHRASE", rewrite(answer.theirSentence, answer.betterSentence)), ("SAMPLE", answer.sample))
    }

    private static func lines(_ parts: (label: String, text: String?)...) -> String {
        parts.compactMap { part in
            guard let text = part.text, !text.isEmpty else { return nil }
            // A list starts under its label; a sentence follows it.
            return text.hasPrefix("\n") ? "\(part.label):\(text)" : "\(part.label): \(oneLine(text))"
        }
        .joined(separator: "\n")
    }

    private static func numbered(_ items: [String]?) -> String? {
        guard let items, !items.isEmpty else { return nil }
        return items.enumerated().map { "\n\($0.offset + 1). \(oneLine($0.element))" }.joined()
    }

    private static func rewrite(_ said: String?, _ better: String?) -> String? {
        guard let said, !said.isEmpty else { return nil }
        let first = "\nYou said: \(oneLine(said))"
        guard let better, !better.isEmpty else { return first }
        return first + "\nSay instead: \(oneLine(better))"
    }

    /// A line break inside a part would look like the start of another one.
    private static func oneLine(_ text: String) -> String {
        text.split(whereSeparator: \.isWhitespace).joined(separator: " ")
    }
}
#endif
