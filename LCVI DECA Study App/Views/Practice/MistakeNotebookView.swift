//
//  MistakeNotebookView.swift
//  LCVI DECA Study App
//

import SwiftUI

struct MistakeNotebookView: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss
    @Environment(\.glassReduceMotion) private var reduceMotion

    @State private var entries: [MistakeEntry] = []
    @State private var sort: MistakeSort = .recent
    @State private var clusterFilter: DECACluster?
    @State private var tagFilter: String?
    @State private var indicatorFilter: String?
    @State private var showMastered = false
    @State private var session: SessionPayload?
    @State private var expanded: Set<UUID> = []

    private var openCount: Int { entries.filter { !$0.mastered }.count }

    var body: some View {
        ScrollView {
            VStack(spacing: Metrics.tileGap) {
                hero

                // Lazy: the notebook has no upper bound, and every entry is a
                // card carrying the question. An eager stack builds and lays
                // out all of them the moment the screen opens.
                LazyVStack(spacing: Metrics.tileGap) {
                    if entries.isEmpty && !hasAnyFilter {
                        EmptyStateView(systemImage: "book.closed",
                                       title: "No mistakes yet",
                                       message: "Mistakes you make during practice will appear here automatically, along with the correct answer and an explanation.")
                            .appCard()
                    } else {
                        controls
                        if entries.isEmpty {
                            EmptyStateView(systemImage: "line.3.horizontal.decrease.circle",
                                           title: "Nothing matches",
                                           message: "Try clearing a filter to see more of your notebook.")
                                .appCard()
                        } else {
                            ForEach(entries) { entry in
                                MistakeCard(entry: entry,
                                            isExpanded: expanded.contains(entry.id)) {
                                    Haptics.tap()
                                    withAnimation(reduceMotion ? nil : Motion.snappy) {
                                        if expanded.contains(entry.id) {
                                            expanded.remove(entry.id)
                                        } else {
                                            expanded.insert(entry.id)
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
                .padding(.horizontal, Metrics.tileGap)
            }
            .padding(.bottom, 30)
        }
        .appCanvas()
        .pinnedBar()
        .onAppear(perform: reload)
        .fullScreenCover(item: $session) { payload in
            PracticeSessionView(payload: payload)
                .environmentObject(store)
                .onDisappear(perform: reload)
        }
    }

    private var hasAnyFilter: Bool {
        clusterFilter != nil || tagFilter != nil || indicatorFilter != nil || showMastered
    }

    // MARK: Controls

    private var hero: some View {
        VStack(alignment: .leading, spacing: 4) {
            HeroLabel("Mistake notebook")
            TwoTone.hero(openCount.formatted(), openCount == 1 ? "question to fix" : "questions to fix", size: 66)
            if openCount > 0 {
                WhiteButton(title: "Practise \(min(openCount, 20))", arrow: true, action: practise)
                    .padding(.horizontal, -8)
                    .padding(.top, 14)
            }
        }
        .padding(.horizontal, 24)
        .padding(.top, pinnedBarHeight)
        .blueHero(bottom: openCount > 0 ? 16 : 26)
    }

    private var controls: some View {
        PageSection {
            FlowRow(spacing: 6) {
                Menu {
                    Picker("Sort", selection: $sort) {
                        ForEach(MistakeSort.allCases) { option in
                            Text(option.title).tag(option)
                        }
                    }
                } label: {
                    filterChip(title: sort.title, active: false)
                }
                .accessibilityLabel("Sort by \(sort.title)")

                Menu {
                    Button("All clusters") { clusterFilter = nil }
                    ForEach(DECACluster.allCases) { cluster in
                        Button(cluster.shortName) { clusterFilter = cluster }
                    }
                } label: {
                    filterChip(title: clusterFilter?.shortName ?? "Cluster", active: clusterFilter != nil)
                }

                Menu {
                    Button("All topics") { tagFilter = nil }
                    ForEach(availableTags, id: \.self) { tag in
                        Button(tag.sentenceCased) { tagFilter = tag }
                    }
                } label: {
                    filterChip(title: tagFilter?.sentenceCased ?? "Topic", active: tagFilter != nil)
                }

                Menu {
                    Button("All indicators") { indicatorFilter = nil }
                    ForEach(availableIndicators, id: \.self) { code in
                        Button(code) { indicatorFilter = code }
                    }
                } label: {
                    filterChip(title: indicatorFilter ?? "Indicator", active: indicatorFilter != nil)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.vertical, 12)
            RowLine()
            SwitchRow(title: "Show mastered", isOn: $showMastered)
        }
        .onChange(of: sort) { _ in reload() }
        .onChange(of: clusterFilter) { _ in reload() }
        .onChange(of: tagFilter) { _ in reload() }
        .onChange(of: indicatorFilter) { _ in reload() }
        .onChange(of: showMastered) { _ in reload() }
    }

    private func filterChip(title: String, active: Bool) -> some View {
        HStack(spacing: 6) {
            Text(title).font(.appFootnote.weight(.semibold)).axLineLimit(1)
            Image(systemName: "chevron.down").font(.system(size: 10, weight: .bold)).decorative()
        }
        .foregroundStyle(active ? Palette.canvas : Palette.textPrimary)
        .padding(.horizontal, 16)
        .relaxedFrame(height: 44)
        .background(Capsule(style: .continuous).fill(active ? Palette.textPrimary : Palette.cardSunken))
    }

    private func practise() {
        let ids = entries.filter { !$0.mastered }.map(\.question.id)
        let questions = store.bank.questions(for: Array(ids.prefix(20)))
        guard !questions.isEmpty else { return }
        let built = BuiltSession(mode: .mistakes,
                                 cluster: clusterFilter,
                                 questions: questions.shuffled(),
                                 composition: ["\(questions.count) from your Mistake Notebook"])
        session = SessionPayload(session: built, title: "Mistake notebook")
    }

    private var availableTags: [String] {
        Array(Set(entries.flatMap { $0.question.tags })).sorted()
    }

    private var availableIndicators: [String] {
        Array(Set(entries.flatMap { $0.question.performanceIndicators })).sorted()
    }

    private func reload() {
        entries = store.mistakes.entries(cluster: clusterFilter,
                                         tag: tagFilter,
                                         indicator: indicatorFilter,
                                         includeMastered: showMastered,
                                         sort: sort)
        store.refresh()
    }
}

// MARK: - Card

private struct MistakeCard: View {
    let entry: MistakeEntry
    let isExpanded: Bool
    let onToggle: () -> Void

    @EnvironmentObject private var store: AppStore
    @Environment(\.glassReduceMotion) private var reduceMotion
    @State private var isBookmarked = false

    private var question: QuestionData { entry.question }

    var body: some View {
        VStack(alignment: .leading, spacing: 11) {
            HStack(spacing: 6) {
                if entry.mastered {
                    BlueChip(text: "Mastered", symbol: "checkmark",
                             ink: Palette.successInk, fill: Palette.successSoft)
                } else {
                    BlueChip(text: entry.timesMissed == 1 ? "Missed once" : "Missed \(entry.timesMissed) times",
                             ink: Palette.dangerInk, fill: Palette.dangerSoft)
                }
                Spacer(minLength: 0)
                bookmarkButton
                Button(action: onToggle) {
                    Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(Palette.textPrimary)
                        .frame(width: 36, height: 36)
                        .background(Circle().fill(Palette.cardSunken))
                        .hitTarget()
                }
                .buttonStyle(.plain)
                .accessibilityLabel(isExpanded ? "Collapse question" : "Expand question")
            }

            Button(action: onToggle) {
                VStack(alignment: .leading, spacing: 9) {
                    Text(question.text)
                        .font(.appBodyMedium)
                        .lineSpacing(3)
                        .foregroundStyle(Palette.textPrimary)
                        .multilineTextAlignment(.leading)
                        .lineLimit(isExpanded ? nil : 3)
                        .fixedSize(horizontal: false, vertical: true)

                    if isExpanded, let figure = QuestionFigure.forQuestion(question.id) {
                        QuestionFigureView(figure: figure)
                    }

                    Text(footLine)
                        .font(.appFootnote)
                        .foregroundStyle(Palette.textSecondary)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .buttonStyle(.plain)

            if isExpanded {
                VStack(alignment: .leading, spacing: 0) {
                    RowLine()
                    ChoiceRationaleList(question: question, selectedIndex: entry.selectedIndex)

                    if !question.explanation.isEmpty {
                        RowLine()
                        Text(question.explanation)
                            .font(.appCallout)
                            .lineSpacing(3)
                            .foregroundStyle(Palette.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.vertical, 14)
                    }

                    if !question.performanceIndicators.isEmpty {
                        RowLine()
                        FlowRow(spacing: 6) {
                            ForEach(question.performanceIndicators, id: \.self) { TagPill(text: $0, icon: "target") }
                        }
                        .padding(.vertical, 14)
                    }

                    RowLine()
                    ContentReportButton(report: .question(question))
                        .padding(.top, 6)
                }
                .transition(reduceMotion ? .opacity : .opacity.combined(with: .move(edge: .top)))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .appCard()
        .onAppear { isBookmarked = question.isBookmarked }
    }

    private var bookmarkButton: some View {
        Button {
            toggleBookmark()
        } label: {
            Image(systemName: isBookmarked ? "bookmark.fill" : "bookmark")
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(isBookmarked ? Palette.emphasis : Palette.textPrimary)
                .frame(width: 36, height: 36)
                .background(Circle().fill(isBookmarked ? Palette.emphasisSoft : Palette.cardSunken))
                .hitTarget()
        }
        .buttonStyle(PressableButtonStyle(scale: 0.94, haptic: false))
        .accessibilityLabel(isBookmarked ? "Remove bookmark" : "Bookmark question")
    }

    private func toggleBookmark() {
        Haptics.select()
        let next = !isBookmarked
        if store.bank.setBookmarked(next, questionID: question.id) {
            withAnimation(Motion.quick) { isBookmarked = next }
            store.refresh()
        }
    }

    private var footLine: String {
        var parts = [question.cluster.shortName, relativeDate]
        if !entry.mastered {
            let left = MistakeNotebookService.masteryThreshold - entry.consecutiveCorrect
            parts.append("\(left) in a row to master")
        }
        return parts.joined(separator: " · ")
    }

    private var relativeDate: String {
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .abbreviated
        return "missed " + formatter.localizedString(for: entry.lastMissedAt, relativeTo: Date())
    }
}
