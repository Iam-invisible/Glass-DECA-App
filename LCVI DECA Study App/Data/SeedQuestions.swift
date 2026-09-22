//
//  SeedQuestions.swift
//  LCVI DECA Study App
//
//  Original practice questions for this app, not official DECA exam content.
//  Cluster files live under Data/Questions; this file provides shared assembly.
//

import Foundation

/// Builds a bundled question. `why` follows choice order and explains each option.
func q(_ key: String,
       _ cluster: DECACluster,
       _ difficulty: Difficulty,
       _ text: String,
       _ a: String, _ b: String, _ c: String, _ d: String,
       correct: Int,
       explanation: String,
       why: [String] = [],
       tags: [String],
       pis: [String]) -> QuestionData {
    QuestionData(
        id: UUID.stable("question-\(key)"),
        text: text,
        choices: [a, b, c, d],
        correctIndex: correct,
        explanation: explanation,
        choiceRationales: why,
        cluster: cluster,
        examType: cluster.examName,
        difficulty: difficulty,
        tags: tags,
        performanceIndicators: pis,
        isSample: true
    )
}

enum SeedQuestions {

    /// Every bundled question. Base arrays are hand-authored; `*Extra` arrays
    /// are generated from `Scripts/batches` and validated per batch.
    static let all: [QuestionData] = marketing + finance + hospitality
        + businessManagement + entrepreneurship + personalFinance
        + marketingExtra + financeExtra + hospitalityExtra
        + businessExtra + entrepreneurshipExtra + personalExtra
        + marketingExtra2 + financeExtra2 + hospitalityExtra2
        + businessExtra2 + entrepreneurshipExtra2 + personalExtra2
        + marketingExtra3 + financeExtra3 + hospitalityExtra3
        + businessExtra3 + entrepreneurshipExtra3 + personalExtra3
        + marketingExtra4 + financeExtra4 + hospitalityExtra4
        + businessExtra4 + entrepreneurshipExtra4 + personalExtra4
        + marketingExtra5 + financeExtra5 + hospitalityExtra5
        + businessExtra5 + entrepreneurshipExtra5 + personalExtra5
        + marketingExtra6 + financeExtra6 + hospitalityExtra6
        + businessExtra6 + entrepreneurshipExtra6 + personalExtra6
        + marketingExtra7 + financeExtra7 + hospitalityExtra7
        + businessExtra7 + entrepreneurshipExtra7 + personalExtra7
        + marketingExtra8 + financeExtra8 + hospitalityExtra8
        + businessExtra8 + entrepreneurshipExtra8 + personalExtra8
        + marketingExtra9 + financeExtra9 + hospitalityExtra9
        + businessExtra9 + entrepreneurshipExtra9 + personalExtra9
        + marketingExtra10 + financeExtra10 + hospitalityExtra10
        + businessExtra10 + entrepreneurshipExtra10 + personalExtra10
        + marketingExtra11 + financeExtra11 + hospitalityExtra11
        + businessExtra11 + entrepreneurshipExtra11 + personalExtra11
        + marketingExtra12 + financeExtra12 + hospitalityExtra12
        + businessExtra12 + entrepreneurshipExtra12 + personalExtra12
        + marketingExtra13 + financeExtra13 + hospitalityExtra13
        + businessExtra13 + entrepreneurshipExtra13 + personalExtra13
        + ExpandedContent.questions
}
