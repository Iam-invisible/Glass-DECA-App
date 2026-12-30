//
//  BulkImportView.swift
//  LCVI DECA Study App
//
//  Paste-in question format with validation and duplicate detection.
//

import SwiftUI

struct BulkImportView: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss
    var onParsed: (ImportReport) -> Void

    @State private var text = ""
    @State private var defaultCluster: DECACluster = .marketing
    @FocusState private var focused: Bool

    private static let sample = """
    Which pricing strategy sets a high introductory price for early adopters?
    A) Penetration pricing
    B) Price skimming
    C) Loss-leader pricing
    D) Cost-plus pricing
    Correct: B
    Explanation: Skimming captures revenue from customers who are least price-sensitive, then lowers price over time.
    Cluster: Marketing
    Performance Indicator: MK:002
    Tags: pricing, strategy
    """

    var body: some View {
        ScrollView {
            VStack(spacing: Metrics.tileGap) {
                PageSection(title: "Paste your questions") {
                    TextEditor(text: $text)
                        .font(.system(size: 14, design: .monospaced))
                        .frame(minHeight: 240)
                        .fieldPlate()
                        .focused($focused)
                        .accessibilityLabel("Bulk question text")
                        .padding(.top, 6)
                    AdaptiveStack(horizontalSpacing: 6, verticalSpacing: 6) {
                        SecondaryButton(title: "Insert example") {
                            text = text.isEmpty ? Self.sample : text + "\n\n" + Self.sample
                        }
                        SecondaryButton(title: "Clear") { text = "" }
                    }
                    .padding(.vertical, 12)
                }

                PageSection {
                    HStack {
                        VStack(alignment: .leading, spacing: 3) {
                            Text("Default cluster")
                                .font(.appBodyMedium)
                                .foregroundStyle(Palette.textPrimary)
                            Text("Used when a block has no Cluster line.")
                                .font(.appFootnote)
                                .foregroundStyle(Palette.textSecondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        Spacer(minLength: 8)
                        AppMenuPicker("Cluster", selection: $defaultCluster,
                                      options: DECACluster.allCases) { $0.shortName }
                    }
                    .padding(.vertical, 12)
                }

                PageSection(title: "Format") {
                    Text("One question per block, separated by a blank line or ---")
                        .font(.appFootnote)
                        .foregroundStyle(Palette.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(Self.sample)
                        .font(.system(size: 13, design: .monospaced))
                        .foregroundStyle(Palette.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.vertical, 14)
                    RowLine()
                    Text("Explanation, Cluster, Performance Indicator, Tags, Difficulty and Exam are all optional. Anything missing falls back to the default cluster above.")
                        .font(.appFootnote)
                        .foregroundStyle(Palette.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.vertical, 14)
                }

                PrimaryButton(title: "Check questions",
                              isEnabled: !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty) {
                    focused = false
                    let report = store.importExport.parseBulkText(text, defaultCluster: defaultCluster)
                    onParsed(report)
                }
                .padding(.horizontal, 10)
                .padding(.top, 10)
            }
            .padding(Metrics.tileGap)
            .padding(.bottom, 20)
        }
        .appCanvas()
        .bluePage("Bulk paste", symbol: "xmark", label: "Cancel") { dismiss() }
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("Done") { focused = false }
            }
        }
        .onAppear { defaultCluster = store.settings.cluster }
    }
}

// MARK: - Report

struct ImportReportView: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss

    let report: ImportReport
    var onCommit: (Int) -> Void

    @State private var includeDuplicates = false

    /// How many rows each list draws. Importing the app's own export used
    /// to lay out a card for every one of 7,500 duplicates at once.
    private static let shownPerList = 20

    private var willImport: Int {
        includeDuplicates
            ? report.candidates.filter { $0.question != nil && $0.errors.isEmpty }.count
            : report.importable.count
    }

    var body: some View {
        ScrollView {
            VStack(spacing: Metrics.tileGap) {
                VStack(alignment: .leading, spacing: 4) {
                    HeroLabel("Ready to import")
                    TwoTone.hero(report.importable.count.formatted(),
                                 report.importable.count == 1 ? "question" : "questions", size: 66)
                    AdaptiveStack(horizontalSpacing: 6, verticalSpacing: 6) {
                        if !report.duplicates.isEmpty {
                            BlueChip(text: "\(report.duplicates.count.formatted()) duplicate\(report.duplicates.count == 1 ? "" : "s")")
                        }
                        if !report.invalid.isEmpty {
                            BlueChip(text: "\(report.invalid.count.formatted()) with errors")
                        }
                    }
                    .padding(.top, 6)
                }
                .padding(.horizontal, 24)
                .padding(.top, pinnedBarHeight)
                .blueHero(bottom: 26)

                VStack(spacing: Metrics.tileGap) {
                    if !report.invalid.isEmpty { invalidSection }

                    if !report.duplicates.isEmpty {
                        PageSection(title: "Possible duplicates") {
                            SwitchRow(title: "Import them anyway",
                                      detail: "Your bank already has questions worded almost the same.",
                                      isOn: $includeDuplicates)
                            rows(report.duplicates)
                        }
                    }

                    if !report.importable.isEmpty {
                        PageSection(title: "Ready to import") { rows(report.importable) }
                    }

                    PrimaryButton(title: willImport == 0
                                    ? "Nothing to import"
                                    : "Import \(willImport.formatted()) question\(willImport == 1 ? "" : "s")",
                                  isEnabled: willImport > 0) {
                        let count = store.importExport.commit(report.candidates,
                                                              includeDuplicates: includeDuplicates)
                        Haptics.success()
                        onCommit(count)
                    }
                    .padding(.horizontal, 10)
                    .padding(.top, 10)
                }
                .padding(.horizontal, Metrics.tileGap)
            }
            .padding(.bottom, 30)
        }
        .appCanvas()
        .pinnedBar(symbol: "xmark", label: "Cancel") { dismiss() }
    }

    /// The first rows of a list, and how many it left out.
    @ViewBuilder
    private func rows(_ candidates: [ImportCandidate]) -> some View {
        ForEach(candidates.prefix(Self.shownPerList)) { candidate in
            RowLine()
            candidateRow(candidate)
        }
        moreLine(total: candidates.count)
    }

    @ViewBuilder
    private func moreLine(total: Int) -> some View {
        if total > Self.shownPerList {
            RowLine()
            Text("and \((total - Self.shownPerList).formatted()) more")
                .font(.appFootnote)
                .foregroundStyle(Palette.textSecondary)
                .padding(.vertical, 14)
        }
    }

    private var invalidSection: some View {
        PageSection(title: "Can't be imported", note: "\(report.invalid.count.formatted())") {
            ForEach(Array(report.invalid.prefix(Self.shownPerList).enumerated()), id: \.element.id) { index, candidate in
                if index > 0 { RowLine() }
                VStack(alignment: .leading, spacing: 6) {
                    Text(candidate.sourceLabel.isEmpty ? "Unnamed block" : candidate.sourceLabel)
                        .font(.appCallout.weight(.medium))
                        .foregroundStyle(Palette.textPrimary)
                        .lineLimit(2)
                    ForEach(candidate.errors, id: \.self) { error in
                        Text(error)
                            .font(.appFootnote)
                            .foregroundStyle(Palette.danger)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.vertical, 13)
                .accessibilityElement(children: .combine)
            }
            moreLine(total: report.invalid.count)
        }
    }

    private func candidateRow(_ candidate: ImportCandidate) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            if let question = candidate.question {
                Text(question.text)
                    .font(.appCallout.weight(.medium))
                    .foregroundStyle(Palette.textPrimary)
                    .lineLimit(3)
                    .fixedSize(horizontal: false, vertical: true)
                Text("\(question.cluster.shortName) · Answer \(question.correctLetter)")
                    .font(.appFootnote)
                    .foregroundStyle(Palette.textSecondary)
                if let dupe = candidate.duplicateText {
                    Text("Matches: \"\(String(dupe.prefix(60)))...\"")
                        .font(.appFootnote)
                        .foregroundStyle(Palette.textSecondary)
                        .lineLimit(2)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, 13)
        .accessibilityElement(children: .combine)
    }
}

extension View {
    /// The ground a text box sits on inside a card.
    func fieldPlate() -> some View {
        scrollContentBackground(.hidden)
            .padding(8)
            .background(RoundedRectangle(cornerRadius: Metrics.controlRadius, style: .continuous)
                .fill(Palette.cardSunken))
    }
}
