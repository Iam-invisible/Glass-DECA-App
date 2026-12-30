//
//  CustomPracticeView.swift
//  LCVI DECA Study App
//

import SwiftUI

struct CustomPracticeView: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss
    var onStart: (SessionOptions) -> Void

    @State private var cluster: DECACluster = .marketing
    @State private var allClusters = false
    @State private var count = 10
    @State private var difficulties: Set<Difficulty> = Set(Difficulty.allCases)
    @State private var selectedTags: Set<String> = []
    @State private var includeMissed = true
    @State private var includeNew = true
    @State private var includeDue = true
    /// Most common first, so the tags worth filtering by lead the list.
    @State private var availableTags: [String] = []
    /// A cluster carries hundreds of tags, most on a handful of questions.
    /// Laid out at once they took seconds and pushed Start thousands of
    /// points down the page, so the list opens short and grows on request.
    @State private var shownTagCount = Self.tagPage
    private static let tagPage = 24

    var body: some View {
        ScrollView {
            VStack(spacing: Metrics.tileGap) {
                PageSection {
                    SwitchRow(title: "All clusters", isOn: $allClusters)
                    if !allClusters {
                        RowLine()
                        HStack {
                            Text("Cluster")
                                .font(.appBodyMedium)
                                .foregroundStyle(Palette.textPrimary)
                            Spacer(minLength: 8)
                            AppMenuPicker("Cluster", selection: $cluster,
                                          options: DECACluster.allCases) { $0.shortName }
                        }
                        .frame(minHeight: 60)
                    }
                }

                PageSection(title: "Questions") {
                    HStack(spacing: 6) {
                        ForEach([5, 10, 20, 30], id: \.self) { value in
                            PickChip(title: "\(value)", selected: count == value) { count = value }
                                .accessibilityLabel("\(value) questions")
                        }
                    }
                    .padding(.vertical, 8)
                    AppStepper(value: $count, in: 1...100) {
                        Text("\(count) question\(count == 1 ? "" : "s")")
                            .font(.appBodyMedium)
                            .foregroundStyle(Palette.textPrimary)
                            .monospacedDigit()
                    }
                    .frame(minHeight: 60)
                }

                PageSection(title: "Difficulty") {
                    HStack(spacing: 6) {
                        ForEach(Difficulty.allCases) { level in
                            PickChip(title: level.title, selected: difficulties.contains(level)) {
                                if difficulties.contains(level) {
                                    if difficulties.count > 1 { difficulties.remove(level) }
                                } else {
                                    difficulties.insert(level)
                                }
                            }
                        }
                    }
                    .padding(.top, 8)
                    .padding(.bottom, 16)
                }

                PageSection(title: "Include") {
                    SwitchRow(title: "Questions I've missed", isOn: $includeMissed)
                    RowLine()
                    SwitchRow(title: "New questions", isOn: $includeNew)
                    RowLine()
                    SwitchRow(title: "Due review questions", isOn: $includeDue)
                }

                if !availableTags.isEmpty {
                    PageSection(title: "Topics",
                                note: selectedTags.isEmpty ? "Any" : "\(selectedTags.count) picked") {
                        FlowRow(spacing: 6) {
                            ForEach(availableTags.prefix(shownTagCount), id: \.self) { tag in
                                PickChip(title: tag.sentenceCased,
                                         selected: selectedTags.contains(tag),
                                         stretches: false) {
                                    if selectedTags.contains(tag) {
                                        selectedTags.remove(tag)
                                    } else {
                                        selectedTags.insert(tag)
                                    }
                                }
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.vertical, 8)
                        AdaptiveStack(horizontalSpacing: 20, verticalSpacing: 0) {
                            if availableTags.count > shownTagCount {
                                textButton("Show more") { shownTagCount += Self.tagPage }
                            }
                            if !selectedTags.isEmpty {
                                textButton("Clear") { selectedTags.removeAll() }
                            }
                        }
                        .padding(.bottom, 6)
                    }
                }

                PrimaryButton(title: "Start practice", systemImage: "play.fill") {
                    var options = SessionOptions(mode: .custom,
                                                 cluster: allClusters ? nil : cluster,
                                                 count: count)
                    options.difficulties = difficulties
                    options.tags = selectedTags
                    options.includeMissed = includeMissed
                    options.includeNew = includeNew
                    options.includeDue = includeDue
                    dismiss()
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { onStart(options) }
                }
                .padding(.horizontal, 10)
                .padding(.top, 10)
            }
            .padding(Metrics.tileGap)
            .padding(.bottom, 20)
        }
        .appCanvas()
        .bluePage("Custom practice")
        .onAppear {
            cluster = store.settings.cluster
            // A combined-exam student starts with every cluster in scope, which
            // is what their exam covers. They can still narrow it here.
            allClusters = store.settings.studiesBusinessCore
            // Scoped to the cluster from the start. Unscoped, a marketing
            // student was offered finance tags that start an empty session.
            refreshTags()
        }
        .onChange(of: allClusters) { _ in refreshTags() }
        .onChange(of: cluster) { _ in refreshTags() }
    }

    private func refreshTags() {
        availableTags = store.bank.tagCounts(cluster: allClusters ? nil : cluster).map(\.tag)
        selectedTags = selectedTags.filter { availableTags.contains($0) }
        shownTagCount = Self.tagPage
    }

    private func textButton(_ title: String, action: @escaping () -> Void) -> some View {
        Button {
            Haptics.tap()
            action()
        } label: {
            Text(title)
                .font(.appCallout.weight(.medium))
                .foregroundStyle(Palette.accent)
                .hitTarget()
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Exam Cram setup

struct ExamCramSetupView: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss
    var onStart: (SessionPayload) -> Void

    @State private var minutes = 10
    @State private var useTimer = true
    @State private var customCount = 15

    private let presets = [5, 10, 20]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: Metrics.tileGap) {
                    VStack(alignment: .leading, spacing: 4) {
                        HeroLabel("Exam Cram")
                        if useTimer {
                            TwoTone.hero("\(minutes)", "minutes", rolls: true)
                            HeroChoice(title: "Session length", selection: $minutes,
                                       options: presets) { "\($0) min" }
                                .padding(.horizontal, -8)
                                .padding(.top, 14)
                        } else {
                            TwoTone.hero("\(customCount)", "questions", rolls: true)
                        }
                    }
                    .padding(.horizontal, 24)
                    .padding(.top, pinnedBarHeight)
                    .blueHero(bottom: useTimer ? 16 : 26)

                    VStack(spacing: Metrics.tileGap) {
                        PageSection {
                            SwitchRow(title: "Timed session", isOn: $useTimer)
                            if !useTimer {
                                RowLine()
                                AppStepper(value: $customCount, in: 5...60, step: 5) {
                                    Text("\(customCount) questions")
                                        .font(.appBodyMedium)
                                        .foregroundStyle(Palette.textPrimary)
                                        .monospacedDigit()
                                }
                                .frame(minHeight: 60)
                            }
                        }
                        PageNote("It starts with questions you have missed or are due to review, then fills up from the indicators you are weakest on.")
                        PrimaryButton(title: "Start Exam Cram", systemImage: "bolt.fill") { start() }
                            .padding(.horizontal, 10)
                    }
                    .padding(.horizontal, Metrics.tileGap)
                }
                .padding(.bottom, 24)
            }
            .appCanvas()
            .pinnedBar(symbol: "xmark", label: "Cancel") { dismiss() }
        }
    }

    private func start() {
        // Roughly 30 seconds per question in a timed cram.
        let count = useTimer ? max(5, minutes * 2) : customCount
        let options = SessionOptions(mode: .examCram, cluster: store.settings.selectionCluster, count: count)
        let built = store.sessions.build(options)
        guard !built.questions.isEmpty else { return }
        onStart(SessionPayload(session: built,
                               timeLimitSeconds: useTimer ? Double(minutes * 60) : nil,
                               title: "Exam Cram"))
    }
}
