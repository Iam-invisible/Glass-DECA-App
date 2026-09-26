//
//  ExpandedContent.swift
//  LCVI DECA Study App
//
//  Loads the large, generated practice banks bundled with the app. The source
//  catalogues and validation rules live in Scripts so these files stay
//  reproducible and reviewable.
//

import Foundation

enum ExpandedContent {
    /// The template bank (ExpandedQuestions.json) is being replaced by the
    /// scenario bank (ScenarioQuestions.json, Scripts/build_bank.py). Either
    /// file may be absent while that happens; `check_questions.py` is what
    /// says whether the bank is whole.
    static let questions: [QuestionData] =
        (load("ExpandedQuestions", fallback: [QuestionRecord](), required: false)
         + load("ScenarioQuestions", fallback: [QuestionRecord](), required: false))
        .compactMap(\.question)
    static let roleplays: [RoleplayPromptData] = load("ExpandedRoleplays", fallback: [RoleplayRecord]())
        .compactMap(\.roleplay)
    static let quickThink: [QuickThinkScenario] = load("ExpandedQuickThink", fallback: [QuickThinkRecord]())
        .compactMap(\.scenario)

    /// Charts by question id. A small file of its own, so showing one question
    /// never decodes the whole bank.
    static let figures: [UUID: QuestionFigure] = {
        let byKey = load("QuestionFigures", fallback: [String: LenientFigure](), required: false)
        var out: [UUID: QuestionFigure] = [:]
        for (key, figure) in byKey {
            if let value = figure.value { out[UUID.stable("question-\(key)")] = value }
        }
        return out
    }()

    private static func load<T: Decodable>(_ name: String, fallback: T, required: Bool = true) -> T {
        guard let url = Bundle.main.url(forResource: name, withExtension: "json") else {
            if required { assertionFailure("Missing bundled content file: \(name).json") }
            return fallback
        }
        do {
            return try JSONDecoder().decode(T.self, from: Data(contentsOf: url))
        } catch {
            assertionFailure("Could not decode \(name).json: \(error.localizedDescription)")
            return fallback
        }
    }

    private static func cluster(_ raw: String) -> DECACluster? {
        DECACluster(rawValue: raw)
    }

    private static func difficulty(_ raw: String) -> Difficulty? {
        switch raw {
        case "easy": return .easy
        case "medium": return .medium
        case "hard": return .hard
        default: return nil
        }
    }

    private struct QuestionRecord: Decodable {
        let key: String
        let cluster: String
        let difficulty: String
        let text: String
        let choices: [String]
        let correctIndex: Int
        let explanation: String
        let choiceRationales: [String]
        let tags: [String]
        let performanceIndicators: [String]

        var question: QuestionData? {
            guard let cluster = ExpandedContent.cluster(cluster),
                  let difficulty = ExpandedContent.difficulty(difficulty),
                  choices.count == 4,
                  choiceRationales.count == 4,
                  choices.indices.contains(correctIndex) else { return nil }
            return QuestionData(
                id: UUID.stable("question-\(key)"),
                text: text,
                choices: choices,
                correctIndex: correctIndex,
                explanation: explanation,
                choiceRationales: choiceRationales,
                cluster: cluster,
                examType: cluster.examName,
                difficulty: difficulty,
                tags: tags,
                performanceIndicators: performanceIndicators,
                isSample: true
            )
        }
    }

    private struct RoleplayRecord: Decodable {
        let key: String
        let title: String
        let cluster: String
        let eventCode: String
        let format: String
        let difficulty: String
        let situation: String
        let userRole: String
        let judgeRole: String
        let performanceIndicators: [String]
        let prepMinutes: Int
        let presentMinutes: Int

        var roleplay: RoleplayPromptData? {
            guard let cluster = ExpandedContent.cluster(cluster),
                  let difficulty = ExpandedContent.difficulty(difficulty) else { return nil }
            return RoleplayPromptData(
                id: UUID.stable("roleplay-\(key)"),
                title: title,
                cluster: cluster,
                eventType: "\(eventCode) · \(format)",
                situation: situation,
                userRole: userRole,
                judgeRole: judgeRole,
                performanceIndicators: performanceIndicators,
                difficulty: difficulty,
                prepMinutes: prepMinutes,
                presentMinutes: presentMinutes,
                isSample: true
            )
        }
    }

    private struct QuickThinkRecord: Decodable {
        let id: String
        let cluster: String
        let prompt: String
        let focus: String
        let eventCodes: [String]

        var scenario: QuickThinkScenario? {
            guard let cluster = ExpandedContent.cluster(cluster) else { return nil }
            return QuickThinkScenario(id: id,
                                      cluster: cluster,
                                      prompt: prompt,
                                      focus: focus,
                                      eventCodes: eventCodes)
        }
    }
}
