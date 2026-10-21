//
//  ConceptViews.swift
//  LCVI DECA Study App
//
//  A concept page, the sheet it opens in from a question, and the list the
//  Library pushes. The page reads top to bottom in the order a student needs
//  it: what the idea is, how it works, a picture if one helps, the formula if
//  there is one, a worked example, then where to go next.
//
//  The page carries no "practise this" button, by decision: a page explains,
//  and practice stays where it already is (V3_BRAINSTORM.md).
//

import SwiftUI

// MARK: - Page

struct ConceptPageView: View {
    let concept: Concept
    /// Shown only on a question screen, where the calculator lives.
    var onOpenCalculator: (() -> Void)?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                header
                Text(concept.explanation)
                    .font(.appBody)
                    .foregroundStyle(Palette.textPrimary)
                    .lineSpacing(4)
                    .fixedSize(horizontal: false, vertical: true)

                if let diagram = concept.diagram {
                    ConceptDiagramView(diagram: diagram)
                }
                if let formula = concept.formula {
                    formulaCard(formula)
                }
                exampleCard
                if !relatedConcepts.isEmpty {
                    related
                }
                Text("Original study notes written for Glass. Not official DECA material.")
                    .font(.appCaption)
                    .foregroundStyle(Palette.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 4)
            }
            .padding(.horizontal, Metrics.gutter)
            .padding(.top, 12)
            .padding(.bottom, 28)
        }
        .background(Palette.canvas.ignoresSafeArea())
        .navigationTitle(concept.term)
        .navigationBarTitleDisplayMode(.inline)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 10) {
            TagPill(text: concept.area.shortTitle, color: Palette.accent,
                    soft: Palette.accentSoft, icon: concept.area.symbol)
            Text(concept.term)
                .font(.appTitle)
                .foregroundStyle(Palette.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            Text(concept.definition)
                .font(.appBodyMedium)
                .foregroundStyle(Palette.textPrimary)
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func formulaCard(_ formula: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("Formula", systemImage: "function")
                .font(.appCaptionBold)
                .foregroundStyle(Palette.textSecondary)
            Text(formula)
                .font(.appSans(16, weight: .semibold))
                .foregroundStyle(Palette.textPrimary)
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)
            if let onOpenCalculator {
                Button {
                    Haptics.tap()
                    onOpenCalculator()
                } label: {
                    Label("Open calculator", systemImage: "x.squareroot")
                        .font(.appSans(15, weight: .semibold))
                        .foregroundStyle(Palette.accent)
                        .padding(.horizontal, 14)
                        .frame(height: 38)
                        .background(Capsule().fill(Palette.accentSoft))
                        .hitTarget()
                }
                .buttonStyle(PressableButtonStyle(scale: 0.96, haptic: false))
                .padding(.top, 2)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .appCard()
    }

    private var exampleCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("Example", systemImage: "text.alignleft")
                .font(.appCaptionBold)
                .foregroundStyle(Palette.textSecondary)
            Text(concept.example)
                .font(.appCallout)
                .foregroundStyle(Palette.textPrimary)
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .appCard()
    }

    private var relatedConcepts: [Concept] {
        concept.related.compactMap { ConceptLibrary.concept($0) }
    }

    private var related: some View {
        VStack(alignment: .leading, spacing: Metrics.headerGap) {
            Text("Related")
                .font(.appCaptionBold)
                .foregroundStyle(Palette.textSecondary)
            VStack(spacing: 8) {
                ForEach(relatedConcepts) { other in
                    NavigationLink(value: other) {
                        HStack(spacing: 10) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(other.term)
                                    .font(.appBodyMedium)
                                    .foregroundStyle(Palette.textPrimary)
                                Text(other.definition)
                                    .font(.appFootnote)
                                    .foregroundStyle(Palette.textSecondary)
                                    .lineLimit(2)
                                    .multilineTextAlignment(.leading)
                            }
                            Spacer(minLength: 4)
                            Image(systemName: "chevron.right")
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(Palette.textSecondary)
                                .decorative()
                        }
                        .frame(maxWidth: .infinity, minHeight: Metrics.rowMinHeight, alignment: .leading)
                        .appCard(padding: 14)
                        .accessibilityElement(children: .combine)
                    }
                    .buttonStyle(PressableButtonStyle(scale: 0.99, haptic: false))
                }
            }
        }
    }
}

// MARK: - Sheet

/// A page opened from a question. Half height first, so the stem stays in
/// view above it; drag up for the whole page. Related concepts push inside
/// the sheet, and the question is still there when it closes.
struct ConceptSheet: View {
    let concept: Concept
    var onOpenCalculator: (() -> Void)?

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ConceptPageView(concept: concept, onOpenCalculator: onOpenCalculator)
                .navigationDestination(for: Concept.self) { other in
                    ConceptPageView(concept: other, onOpenCalculator: onOpenCalculator)
                }
                .toolbar {
                    ToolbarItem(placement: .navigationBarTrailing) {
                        Button {
                            Haptics.tap()
                            dismiss()
                        } label: {
                            Image(systemName: "xmark")
                                .font(.system(size: 13, weight: .bold))
                                .foregroundStyle(Palette.textPrimary)
                                .frame(width: 30, height: 30)
                                .background(Circle().fill(Palette.cardSunken))
                                .hitTarget()
                        }
                        .accessibilityLabel("Close")
                    }
                }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .presentationBackground(Palette.canvas)
    }
}

// MARK: - Library list

struct ConceptListView: View {
    @EnvironmentObject private var store: AppStore
    @State private var query = ""
    @State private var showsSaved = false

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: Metrics.stackSpacing) {
                Text("Short explanations of the ideas the questions test. Underlined words in a practice question open these pages too.")
                    .font(.appFootnote)
                    .foregroundStyle(Palette.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)

                SearchField(placeholder: "Search concepts", text: $query)

                if !store.settings.savedConceptIDs.isEmpty {
                    AppSegmentedPicker("Show", selection: $showsSaved, options: [false, true]) {
                        $0 ? "Saved (\(store.settings.savedConceptIDs.count))" : "All"
                    }
                }

                if sections.isEmpty {
                    EmptyStateView(systemImage: "magnifyingglass",
                                   title: "No matches",
                                   message: "No concept matches \u{201C}\(query)\u{201D}. Try a shorter word.")
                        .appCard()
                }

                ForEach(sections, id: \.area) { section in
                    VStack(alignment: .leading, spacing: Metrics.headerGap) {
                        Label(section.area.title, systemImage: section.area.symbol)
                            .font(.appCaptionBold)
                            .foregroundStyle(Palette.textSecondary)
                            .padding(.top, 8)
                            .accessibilityAddTraits(.isHeader)
                        VStack(spacing: 0) {
                            ForEach(Array(section.concepts.enumerated()), id: \.element.id) { index, concept in
                                NavigationLink(value: concept) {
                                    row(concept)
                                }
                                .buttonStyle(PressableButtonStyle(scale: 0.99, haptic: false))
                                if index < section.concepts.count - 1 {
                                    Divider().overlay(Palette.stroke)
                                }
                            }
                        }
                        .appCard(padding: 0)
                    }
                }
            }
            .padding(.horizontal, Metrics.gutter)
            .padding(.vertical, 12)
        }
        .appCanvas()
        .navigationTitle("Concepts")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
        .navigationDestination(for: Concept.self) { concept in
            ConceptPageView(concept: concept)
        }
    }

    private func row(_ concept: Concept) -> some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 3) {
                Text(concept.term)
                    .font(.appBodyMedium)
                    .foregroundStyle(Palette.textPrimary)
                Text(concept.definition)
                    .font(.appFootnote)
                    .foregroundStyle(Palette.textSecondary)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
            }
            Spacer(minLength: 4)
            Image(systemName: "chevron.right")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Palette.textSecondary)
                .decorative()
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .frame(minHeight: Metrics.rowMinHeight)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }

    private struct Section {
        let area: ConceptArea
        let concepts: [Concept]
    }

    /// The student's own cluster first, then the ideas every cluster shares,
    /// then the rest. A combined-exam or undecided student has no cluster of
    /// their own, so it is shared first. Alphabetical inside each.
    private var sections: [Section] {
        let needle = query.trimmingCharacters(in: .whitespaces).lowercased()
        let saved = store.settings.savedConceptIDs
        let matching = ConceptLibrary.all.filter { concept in
            (!showsSaved || saved.isEmpty || saved.contains(concept.id)) && (needle.isEmpty
                || concept.term.lowercased().contains(needle)
                || concept.aliases.contains { $0.lowercased().contains(needle) }
                || concept.definition.lowercased().contains(needle))
        }
        let own = store.settings.selectionCluster.flatMap { ConceptArea(rawValue: $0.rawValue) }
        var order: [ConceptArea] = []
        if let own { order.append(own) }
        order.append(.shared)
        order += ConceptArea.allCases.filter { !order.contains($0) }
        return order.compactMap { area in
            let items = matching.filter { $0.area == area }
                .sorted { $0.term.localizedCaseInsensitiveCompare($1.term) == .orderedAscending }
            return items.isEmpty ? nil : Section(area: area, concepts: items)
        }
    }
}
