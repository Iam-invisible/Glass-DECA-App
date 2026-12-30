//
//  PracticeView.swift
//  LCVI DECA Study App
//
//  Browses the question bank by cluster, topic or performance indicator, and
//  provides a custom practice setup.
//

import SwiftUI

struct LibraryView: View {
    @EnvironmentObject private var store: AppStore
    @State private var session: SessionPayload?
    @State private var showingCramSetup = false
    @State private var pushConcepts = false
    @State private var pushClusters = false
    @State private var pushTopics = false
    @State private var pushIndicators = false
    @State private var pushCustom = false

    private var dash: DashboardState { store.dashboard }

    var body: some View {
        ScrollView {
            VStack(spacing: Metrics.tileGap) {
                if dash.questionBankCount == 0 {
                    EmptyStateView(systemImage: "tray",
                                   title: "No questions yet",
                                   message: "Add questions manually, paste a batch, or import a CSV or JSON file to start practising.",
                                   actionTitle: "Add questions") {
                        store.openQuestionBankManager()
                    }
                    .appCard()
                } else {
                    PlainList(rows: browse).appearIn(0)
                }
            }
            .padding(.horizontal, Metrics.tileGap)
            .padding(.vertical, Metrics.tileGap)
        }
        .appCanvas()
        .bluePage("Library") {
            if dash.questionBankCount > 0 {
                BlueChip(text: "\(dash.questionBankCount.formatted()) questions")
            }
        }
        .navigationDestination(isPresented: $pushConcepts) { ConceptListView() }
        .navigationDestination(isPresented: $pushClusters) { ClusterPracticeList { launch($0) } }
        .navigationDestination(isPresented: $pushTopics) { TopicPracticeList { launch($0) } }
        .navigationDestination(isPresented: $pushIndicators) { IndicatorPracticeList { launch($0) } }
        .navigationDestination(isPresented: $pushCustom) { CustomPracticeView { launch($0) } }
        .fullScreenCover(item: $session) { payload in
            PracticeSessionView(payload: payload).environmentObject(store)
        }
        .sheet(isPresented: $showingCramSetup) {
            ExamCramSetupView { payload in
                showingCramSetup = false
                // The sheet has to be gone before the cover can present.
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { session = payload }
            }
            .environmentObject(store)
        }
    }

    // MARK: - Browse

    private var browse: [PlainRow] {
        [
            PlainRow(title: "Concepts", value: ConceptLibrary.all.isEmpty ? "" : "\(ConceptLibrary.all.count)",
                     detail: "Short explanations of the ideas the questions test.",
                     symbol: "book.closed") { pushConcepts = true },
            PlainRow(title: "By cluster", value: "",
                     detail: "Practise any of the six DECA Ontario clusters.",
                     symbol: "square.grid.2x2") { pushClusters = true },
            PlainRow(title: "By topic", value: "",
                     detail: "Focus on one tag, such as pricing or risk management.",
                     symbol: "tag") { pushTopics = true },
            PlainRow(title: "By performance indicator", value: "",
                     detail: "Drill the exact indicators judges score you on.",
                     symbol: "target") { pushIndicators = true },
            PlainRow(title: "Exam Cram", value: "",
                     detail: "A short timed session on what you miss most.",
                     symbol: "timer") { showingCramSetup = true },
            PlainRow(title: "Custom practice", value: "",
                     detail: "Pick the length, the difficulty and the question sources.",
                     symbol: "slider.horizontal.3") { pushCustom = true }
        ]
    }

    private func launch(_ options: SessionOptions) {
        let built = store.sessions.build(options)
        guard !built.questions.isEmpty else { return }
        session = SessionPayload(session: built)
    }
}

// MARK: - By cluster

struct ClusterPracticeList: View {
    @EnvironmentObject private var store: AppStore
    var onStart: (SessionOptions) -> Void

    @State private var counts: [DECACluster: Int] = [:]

    var body: some View {
        ScrollView {
            VStack(spacing: 10) {
                ForEach(DECACluster.allCases) { cluster in
                    let count = counts[cluster] ?? 0
                    NavigationRowCard(title: cluster.displayName,
                                      subtitle: count == 0
                                        ? "No questions in this cluster yet."
                                        : "\(count.formatted()) question\(count == 1 ? "" : "s") available",
                                      systemImage: cluster.symbol,
                                      tint: cluster.tint,
                                      badge: count > 0 ? "\(min(count, 20))" : nil,
                                      badgeTint: cluster.tint) {
                        guard count > 0 else { return }
                        onStart(SessionOptions(mode: .cluster, cluster: cluster, count: min(count, 20)))
                    }
                }
            }
            .padding(.horizontal, Metrics.gutter)
            .padding(.vertical, 12)
        }
        .appCanvas()
        .bluePage("By cluster")
        // Six counts in the store rather than a read of every question's
        // cluster, which on the full bank is 7,500 rows for six numbers.
        .onAppear {
            counts = Dictionary(uniqueKeysWithValues: DECACluster.allCases.map {
                ($0, store.bank.questionCount(in: $0))
            })
        }
    }
}

// MARK: - By topic

struct TopicPracticeList: View {
    @EnvironmentObject private var store: AppStore
    var onStart: (SessionOptions) -> Void

    private struct Topic: Identifiable {
        let tag: String
        let count: Int
        var id: String { tag }
    }

    @State private var topics: [Topic] = []
    @State private var scopeToCluster = true
    @State private var loaded = false

    var body: some View {
        ScrollView {
            // Lazy, because a cluster has about 600 tags and a combined track
            // lists all 3,000: an eager stack laid out every row before the
            // push could finish, which was seconds on an iPhone 8.
            LazyVStack(spacing: 12) {
                // Hidden for a combined-exam student: every cluster is
                // already in scope, so the switch would move nothing.
                if !store.settings.studiesBusinessCore {
                    Toggle("Only my cluster", isOn: $scopeToCluster)
                        .font(.appCallout)
                        .tint(Palette.accent)
                        .appCard(padding: 13)
                }

                if topics.isEmpty {
                    EmptyStateView(systemImage: "tag",
                                   title: "No topics yet",
                                   message: "Tag your questions in the Question bank in Settings to practise by topic.")
                        .appCard()
                } else {
                    // Most questions first, as Custom practice lists them,
                    // with the count on the row: of that many tags, most
                    // carry only a few questions, and alphabetical order
                    // buried the big topics among them.
                    ForEach(topics) { topic in
                        NavigationRowCard(title: topic.tag.capitalized,
                                          subtitle: "\(topic.count.formatted()) question\(topic.count == 1 ? "" : "s") available",
                                          systemImage: "tag.fill",
                                          tint: Palette.emphasis) {
                            var options = SessionOptions(mode: .topic,
                                                         cluster: scopeToCluster ? store.settings.selectionCluster : nil,
                                                         count: 15)
                            options.tags = [topic.tag]
                            onStart(options)
                        }
                    }
                }
            }
            .padding(.horizontal, Metrics.gutter)
            .padding(.vertical, 12)
        }
        .appCanvas()
        .bluePage("By topic")
        // Once, then on the switch. `onAppear` fires again when a session's
        // cover closes, and the tags have not changed in between.
        .onAppear { if !loaded { reload() } }
        .onChange(of: scopeToCluster) { _ in reload() }
    }

    private func reload() {
        loaded = true
        topics = store.bank.tagCounts(cluster: scopeToCluster ? store.settings.selectionCluster : nil)
            .map { Topic(tag: $0.tag, count: $0.count) }
    }
}

// MARK: - By performance indicator

struct IndicatorPracticeList: View {
    @EnvironmentObject private var store: AppStore
    var onStart: (SessionOptions) -> Void

    @State private var stats: [IndicatorStat] = []
    @State private var availableCodes: Set<String> = []

    var body: some View {
        ScrollView {
            // Lazy: a combined track has no cluster filter and lists all 113.
            LazyVStack(spacing: 10) {
                if stats.isEmpty {
                    EmptyStateView(systemImage: "target",
                                   title: "No indicators yet",
                                   message: "Tag questions with performance indicators to drill them here.")
                        .appCard()
                } else {
                    ForEach(stats) { stat in
                        Button {
                            guard availableCodes.contains(stat.code) else { return }
                            Haptics.tap()
                            var options = SessionOptions(mode: .indicator,
                                                         cluster: nil,
                                                         count: 12)
                            options.indicators = [stat.code]
                            onStart(options)
                        } label: {
                            VStack(alignment: .leading, spacing: 8) {
                                PerformanceIndicatorBar(code: stat.code,
                                                        text: stat.text,
                                                        value: stat.masteryScore,
                                                        detail: detail(for: stat),
                                                        valueLabel: "mastery")
                            }
                            .appCard()
                            .opacity(availableCodes.contains(stat.code) ? 1 : 0.55)
                        }
                        .buttonStyle(PressableButtonStyle(scale: 0.99, haptic: false))
                        .disabled(!availableCodes.contains(stat.code))
                    }
                }
            }
            .padding(.horizontal, Metrics.gutter)
            .padding(.vertical, 12)
        }
        .appCanvas()
        .bluePage("Performance indicators")
        .onAppear {
            // Mastery moves after every drill, so the stats reload each time.
            // Which codes have questions does not, so that is read once.
            stats = store.indicators.stats(cluster: store.settings.selectionCluster)
            if availableCodes.isEmpty {
                availableCodes = store.bank.indicatorCodesInUse()
            }
        }
    }

    private func detail(for stat: IndicatorStat) -> String {
        guard availableCodes.contains(stat.code) else { return "No questions tagged with this indicator yet" }
        if stat.timesAnswered == 0 { return "Not practised yet. Tap to start." }
        return "\(stat.timesCorrect) of \(stat.timesAnswered) correct · \(MasteryBand.title(score: stat.masteryScore, answered: stat.timesAnswered))"
    }
}
