//
//  ContentReportButton.swift
//  LCVI DECA Study App
//
//  Opens a prefilled email but sends nothing until the student reviews and
//  sends it themselves.
//

import SwiftUI

struct ContentIssueReport {
    enum Kind: String {
        case question = "Question"
        case roleplay = "Roleplay"
        case quickThink = "Quick Think prompt"
    }

    let kind: Kind
    let stableID: String
    let cluster: DECACluster
    let title: String
    let context: String

    static func question(_ presented: QuestionData) -> ContentIssueReport {
        // The bank's order, not this presentation's shuffle, so the letter
        // matches the question as it is stored and as it will be corrected.
        let question = presented.canonical()
        return ContentIssueReport(kind: .question,
                           stableID: question.id.uuidString,
                           cluster: question.cluster,
                           title: question.text,
                           context: "Correct answer: \(question.correctLetter)\nExam type: \(question.examType)")
    }

    static func roleplay(_ prompt: RoleplayPromptData) -> ContentIssueReport {
        ContentIssueReport(kind: .roleplay,
                           stableID: prompt.id.uuidString,
                           cluster: prompt.cluster,
                           title: prompt.title,
                           context: "Event type: \(prompt.eventType)\nSituation: \(prompt.situation)")
    }

    static func quickThink(_ scenario: QuickThinkScenario) -> ContentIssueReport {
        ContentIssueReport(kind: .quickThink,
                           stableID: scenario.id,
                           cluster: scenario.cluster,
                           title: scenario.prompt,
                           context: "Focus: \(scenario.focus)")
    }

    var buttonTitle: String {
        switch kind {
        case .question:   return "Report this question"
        case .roleplay:   return "Report this roleplay"
        case .quickThink: return "Report this prompt"
        }
    }

    var emailURL: URL? {
        var components = URLComponents()
        components.scheme = "mailto"
        components.path = PrivacyPolicy.contactEmail
        components.queryItems = [
            URLQueryItem(name: "subject", value: "Glass \(kind.rawValue) report: \(stableID)"),
            URLQueryItem(name: "body", value: emailBody)
        ]
        return components.url
    }

    private var emailBody: String {
        """
        Please describe what should be corrected:


        --- Glass content reference ---
        Type: \(kind.rawValue)
        Stable ID: \(stableID)
        Cluster: \(cluster.displayName)
        App version: \(AppMetadata.versionDisplay)

        Content:
        \(title)

        \(context)
        """
    }
}

struct ContentReportButton: View {
    let report: ContentIssueReport
    @Environment(\.openURL) private var openURL

    var body: some View {
        Button {
            guard let url = report.emailURL else { return }
            Haptics.tap()
            openURL(url)
        } label: {
            Label(report.buttonTitle, systemImage: "exclamationmark.bubble")
                .font(.appFootnote.weight(.semibold))
                .foregroundStyle(Palette.textSecondary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .relaxedFrame(height: 38)
                .contentShape(Rectangle())
        }
        .buttonStyle(PressableButtonStyle(scale: 0.99, haptic: false))
        .accessibilityHint("Opens a prefilled email containing the content ID. Nothing is sent automatically.")
    }
}
