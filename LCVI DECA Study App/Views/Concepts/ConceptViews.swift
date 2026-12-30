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

    /// Set on the first page of the sheet, which closes instead of going back.
    var onClose: (() -> Void)?

    @EnvironmentObject private var store: AppStore
    @State private var writingNotes = false
    @State private var listening: ListenPayload?

    private var notes: [ConceptNote] { store.settings.conceptNotes[concept.id] ?? [] }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Metrics.tileGap) {
                VStack(alignment: .leading, spacing: 14) {
                    Text(concept.definition)
                        .font(.appSectionTitle)
                        .foregroundStyle(Palette.textPrimary)
                        .lineSpacing(3)
                    Text(concept.explanation)
                        .font(.appBody)
                        .foregroundStyle(Palette.textPrimary)
                        .lineSpacing(4)
                }
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                .appCard(padding: 20)

                if let diagram = concept.diagram {
                    ConceptDiagramView(diagram: diagram)
                        .frame(maxWidth: .infinity)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 18)
                        .background(RoundedRectangle(cornerRadius: Metrics.cardRadius, style: .continuous)
                            .fill(Palette.card))
                }
                if let formula = concept.formula {
                    formulaCard(formula)
                }
                PageSection(title: "Example") {
                    Text(concept.example)
                        .font(.appCallout)
                        .foregroundStyle(Palette.textPrimary)
                        .lineSpacing(3)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.bottom, 14)
                }
                notesCard
                if !relatedConcepts.isEmpty {
                    related
                }
                PageNote("Original study notes written for Glass. Not official DECA material.")
            }
            .padding(Metrics.tileGap)
            .padding(.bottom, 20)
        }
        .appCanvas()
        .bluePage(concept.term, symbol: onClose == nil ? "chevron.left" : "xmark",
                  label: onClose == nil ? "Back" : "Close", onClose: onClose) {
            RoundButton(symbol: "headphones", label: "Listen to this page",
                        ink: .white, fill: .white.opacity(0.16)) {
                listening = ListenPayload(concepts: [concept] + relatedConcepts)
            }
        }
        .fullScreenCover(item: $listening) { ListenView(concepts: $0.concepts).environmentObject(store) }
        .sheet(isPresented: $writingNotes) {
            ConceptNotesSheet(concept: concept)
                .environmentObject(store)
        }
    }

    /// The notes written on this concept in the concept feed, and the way to
    /// add one from here.
    private var notesCard: some View {
        PageSection(title: notes.isEmpty ? nil : "Your notes") {
            ForEach(Array(notes.enumerated()), id: \.element.id) { index, note in
                if index > 0 { RowLine() }
                Text(note.text)
                    .font(.appCallout)
                    .foregroundStyle(Palette.textPrimary)
                    .lineSpacing(3)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.vertical, 10)
            }
            AdaptiveStack(horizontalSpacing: 6, verticalSpacing: 6) {
                chip(notes.isEmpty ? "Add a note" : "Edit notes",
                     systemImage: notes.isEmpty ? "square.and.pencil" : "pencil") {
                    writingNotes = true
                }
                .accessibilityHint("Only you can see your notes")
                chip(isAgain ? "Showing again" : "Show again",
                     systemImage: isAgain ? "checkmark" : "arrow.counterclockwise") {
                    if isAgain {
                        store.settings.againConceptIDs.remove(concept.id)
                    } else {
                        store.settings.againConceptIDs.insert(concept.id)
                    }
                }
                .accessibilityHint("Puts this concept first in your next set of concept cards")
                .accessibilityAddTraits(isAgain ? .isSelected : [])
            }
            .padding(.vertical, 12)
        }
    }

    private var isAgain: Bool { store.settings.againConceptIDs.contains(concept.id) }

    private func chip(_ title: String, systemImage: String, action: @escaping () -> Void) -> some View {
        Button {
            Haptics.tap()
            action()
        } label: {
            Label(title, systemImage: systemImage)
                .font(.appFootnote.weight(.semibold))
                .axLineLimit(1)
                .axScale(0.8)
                .foregroundStyle(Palette.textPrimary)
                .frame(maxWidth: .infinity)
                .relaxedFrame(height: 48)
                .background(Capsule(style: .continuous).fill(Palette.cardSunken))
        }
        .buttonStyle(PressableButtonStyle(scale: 0.97, haptic: false))
    }

    private func formulaCard(_ formula: String) -> some View {
        PageSection(title: "Formula") {
            Text(formula)
                .font(.appBodyMedium)
                .foregroundStyle(Palette.textPrimary)
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.bottom, 14)
            if let onOpenCalculator {
                chip("Open calculator", systemImage: "x.squareroot", action: onOpenCalculator)
                    .padding(.bottom, 14)
            }
        }
    }

    private var relatedConcepts: [Concept] {
        concept.related.compactMap { ConceptLibrary.concept($0) }
    }

    private var related: some View {
        PageSection(title: "Related") {
            ForEach(Array(relatedConcepts.enumerated()), id: \.element.id) { index, other in
                if index > 0 { RowLine() }
                NavigationLink(value: other) { ConceptRow(concept: other) }
                    .buttonStyle(PressableButtonStyle(scale: 0.99, haptic: false))
            }
        }
    }
}

/// A concept in a list: its name and the start of its definition.
private struct ConceptRow: View {
    let concept: Concept

    var body: some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 3) {
                Text(concept.term)
                    .font(.appBodyMedium)
                    .foregroundStyle(Palette.textPrimary)
                Text(concept.definition)
                    .font(.appFootnote)
                    .foregroundStyle(Palette.textSecondary)
                    .axLineLimit(2)
            }
            .multilineTextAlignment(.leading)
            .frame(maxWidth: .infinity, alignment: .leading)
            Image(systemName: "chevron.right")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Palette.textTertiary)
                .decorative()
        }
        .padding(.vertical, 12)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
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
            ConceptPageView(concept: concept, onOpenCalculator: onOpenCalculator) { dismiss() }
                .navigationDestination(for: Concept.self) { other in
                    ConceptPageView(concept: other, onOpenCalculator: onOpenCalculator)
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
    @State private var filter: Filter = .all
    @State private var listening: ListenPayload?

    private enum Filter: Hashable, CaseIterable {
        case all, saved, liked, notes
    }

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: Metrics.tileGap) {
                PageSection {
                    SearchField(placeholder: "Search concepts", text: $query)
                        .frame(minHeight: 60)
                }

                if filters.count > 1 {
                    AppSegmentedPicker("Show", selection: $filter, options: filters) { option in
                        switch option {
                        case .all:   return "All"
                        case .saved: return "Saved (\(ids(for: .saved)?.count ?? 0))"
                        case .liked: return "Liked (\(ids(for: .liked)?.count ?? 0))"
                        case .notes: return "Notes (\(ids(for: .notes)?.count ?? 0))"
                        }
                    }
                }

                if !sections.isEmpty {
                    let shown = sections.flatMap(\.concepts)
                    PageSection {
                        PlainRowButton(row: PlainRow(title: "Listen",
                                                     value: listenLength(shown),
                                                     detail: "Your phone reads these pages aloud, with the screen locked too.",
                                                     symbol: "headphones") {
                            listening = ListenPayload(concepts: shown)
                        })
                    }
                }

                if sections.isEmpty {
                    EmptyStateView(systemImage: "magnifyingglass",
                                   title: "No matches",
                                   message: "No concept matches \u{201C}\(query)\u{201D}. Try a shorter word.")
                        .appCard()
                }

                ForEach(sections, id: \.area) { section in
                    PageSection(title: section.area.title) {
                        ForEach(Array(section.concepts.enumerated()), id: \.element.id) { index, concept in
                            if index > 0 { RowLine() }
                            NavigationLink(value: concept) { ConceptRow(concept: concept) }
                                .buttonStyle(PressableButtonStyle(scale: 0.99, haptic: false))
                        }
                    }
                }

                PageNote("Underlined words in a practice question open these pages too.")
            }
            .padding(Metrics.tileGap)
            .padding(.bottom, 20)
        }
        .appCanvas()
        .bluePage("Concepts")
        .fullScreenCover(item: $listening) { ListenView(concepts: $0.concepts).environmentObject(store) }
        .navigationDestination(for: Concept.self) { concept in
            ConceptPageView(concept: concept)
        }
    }

    private func listenLength(_ concepts: [Concept]) -> String {
        let minutes = Int((concepts.reduce(0) { $0 + $1.listenSeconds } / 60).rounded(.up))
        guard minutes >= 60 else { return "\(minutes) min" }
        let hours = minutes / 60, left = minutes % 60
        return left == 0 ? "\(hours) h" : "\(hours) h \(left) min"
    }

    private struct Section {
        let area: ConceptArea
        let concepts: [Concept]
    }

    /// The student's own cluster first, then the ideas every cluster shares,
    /// then the rest. A combined-exam or undecided student has no cluster of
    /// their own, so it is shared first. Alphabetical inside each.
    /// The concepts a filter keeps, or nil for all of them.
    private func ids(for filter: Filter) -> Set<String>? {
        switch filter {
        case .all:   return nil
        case .saved: return store.settings.savedConceptIDs
        case .liked: return store.settings.likedConceptIDs
        case .notes: return Set(store.settings.conceptNotes.filter { !$0.value.isEmpty }.keys)
        }
    }

    /// Only the filters with something in them. One that empties while it is
    /// chosen (the last note deleted) falls back to all.
    private var filters: [Filter] {
        Filter.allCases.filter { $0 == .all || !(ids(for: $0)?.isEmpty ?? true) }
    }

    private var sections: [Section] {
        let needle = query.trimmingCharacters(in: .whitespaces).lowercased()
        let kept = ids(for: filters.contains(filter) ? filter : .all)
        let matching = ConceptLibrary.all.filter { concept in
            (kept?.contains(concept.id) ?? true) && (needle.isEmpty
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
