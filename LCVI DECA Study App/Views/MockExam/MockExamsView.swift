//
//  MockExamsView.swift
//  LCVI DECA Study App
//
//  Setup, history and launch for full-length mock exams.
//

import SwiftUI

struct MockExamsView: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.glassReduceMotion) private var reduceMotion

    @State private var config = MockExamConfig(track: .cluster(.marketing))
    @State private var preset: MockExamPreset = .official
    @State private var flow: ExamFlow?
    @State private var summaries: [MockExamSummary] = []
    @State private var bankCount = 0
    /// The exam left part way through, if there is one.
    @State private var draft: ExamDraft?
    /// A new exam waiting for the student to agree to lose the saved one.
    @State private var replacement: MockExamPayload?
    @State private var showingReplace = false
    @State private var couldNotResume = false
    @State private var pushFriend = false

    var body: some View {
        ScrollView {
            VStack(spacing: Metrics.tileGap) {
                hero.appearIn(0)
                if bankCount == 0 {
                    EmptyStateView(systemImage: "doc.text",
                                   title: "No questions yet",
                                   message: "Add or import a question bank to build a cluster exam.",
                                   actionTitle: "Add questions") {
                        store.openQuestionBankManager()
                    }
                    .appCard()
                    .padding(.horizontal, Metrics.tileGap)
                } else {
                    if let draft {
                        ExamDraftCard(draft: draft, onResume: resume) {
                            store.exams.discardDraft()
                            withAnimation(reduceMotion ? nil : Motion.gentle) { self.draft = nil }
                        }
                        .padding(.horizontal, Metrics.tileGap)
                        .appearIn(1)
                    }
                    setupCard
                        .padding(.horizontal, Metrics.tileGap)
                        .appearIn(1)
                    PlainList(rows: [PlainRow(title: "Same exam as a friend", value: "",
                                              detail: "Share a code and compare scores.",
                                              symbol: "person.2") { pushFriend = true }])
                        .padding(.horizontal, Metrics.tileGap)
                        .appearIn(2)
                    history
                        .padding(.horizontal, Metrics.tileGap)
                        .appearIn(2)
                }
            }
            .padding(.bottom, 24)
        }
        .appCanvas()
        .pinnedBar()
        .onAppear(perform: reload)
        .navigationDestination(isPresented: $pushFriend) {
            FriendExamView(track: config.track, onStart: open)
        }
        .confirmationDialog("Start a new exam?", isPresented: $showingReplace, titleVisibility: .visible) {
            Button("Start new exam", role: .destructive) {
                if let replacement { flow = ExamFlow(stage: .running(replacement)) }
                replacement = nil
            }
            Button("Cancel", role: .cancel) { replacement = nil }
        } message: {
            Text("The exam you left part way through will be deleted.")
        }
        .alert("This exam can't be resumed", isPresented: $couldNotResume) {
            Button("OK", role: .cancel) { }
        } message: {
            Text("Too many of its questions have been deleted from your question bank.")
        }
        // One cover for the exam and its results. There were two, so
        // submitting closed one, left the root in charge for a moment and
        // opened the other: three hosts, and a badge the exam unlocked
        // started its entrance, sound and all, on each.
        .fullScreenCover(item: $flow, onDismiss: reload) { presented in
            // The layers go on a container that stays put while the exam
            // gives way to its results, and outside the results'
            // `NavigationStack`, whose root is told it has disappeared when
            // "Review every question" pushes.
            ZStack {
                examCover(presented.stage)
            }
            .celebrationLayer(isFullScreen: true)
            .bunnyLayer(isFullScreen: true)
            .environmentObject(store)
        }
    }

    @ViewBuilder
    private func examCover(_ stage: ExamFlow.Stage) -> some View {
        switch stage {
        case .running(let payload):
            MockExamRunView(payload: payload) { attemptID in
                reload()
                // The same cover, so the id stays and only the stage moves on.
                guard var next = flow else { return }
                next.stage = .review(AttemptReview(id: attemptID))
                withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.3)) { flow = next }
            }
            .transition(.opacity)
        case .review(let attempt):
            NavigationStack {
                MockExamReviewView(attemptID: attempt.id) { flow = nil }
            }
            .transition(.opacity)
        }
    }

    // MARK: Setup

    /// The length on the blue, and the one button. The rest of the setup is
    /// under it, and only for an exam the student is building.
    private var hero: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Cluster exam")
                .font(.appLargeTitle)
                .tracking(-1.1)
                .foregroundStyle(.white)
                .accessibilityAddTraits(.isHeader)
            AdaptiveStack(horizontalSpacing: 16, verticalSpacing: 0) {
                TwoTone.hero("\(config.questionCount)", "questions", size: 58, rolls: true)
                AXGate { if !$0 { Spacer(minLength: 0) } }
                if config.timed {
                    TwoTone.hero("\(config.timeLimitMinutes)", "minutes", size: 58, rolls: true)
                }
            }
            .padding(.top, 18)

            if bankCount > 0 {
                VStack(spacing: 10) {
                    HeroChoice(title: "Exam length", selection: $preset,
                               options: MockExamPreset.allCases) { $0.title }
                        .onChange(of: preset) { applyPreset($0) }
                    WhiteButton(title: "Start", arrow: true, action: start)
                }
                .padding(.horizontal, -8)
                .padding(.top, 22)
            }
        }
        .padding(.horizontal, 24)
        .padding(.top, pinnedBarHeight)
        .blueHero()
    }

    private var setupCard: some View {
        PageSection {
            HStack {
                Text("Exam")
                    .font(.appBodyMedium)
                    .foregroundStyle(Palette.textPrimary)
                Spacer()
                AppMenuPicker("Exam", selection: $config.track,
                              options: examOptions) { $0.shortName }
            }
            .frame(minHeight: 60)

            if preset == .custom {
                RowLine()
                option("Questions") {
                    ForEach([10, 25, 50, 100], id: \.self) { countChip($0) }
                }
                RowLine()
                Toggle("Timed", isOn: $config.timed)
                    .font(.appBodyMedium)
                    .frame(minHeight: 60)
                if config.timed {
                    option("Minutes") {
                        ForEach([15, 30, 60, 70], id: \.self) { timeChip($0) }
                    }
                }
                RowLine()
                Toggle(isOn: $config.weakTopicsOnly) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Weak topics only")
                            .font(.appBodyMedium)
                            .foregroundStyle(Palette.textPrimary)
                        Text("Draws from the indicators you score lowest on.")
                            .font(.appFootnote)
                            .foregroundStyle(Palette.textSecondary)
                    }
                }
                .padding(.vertical, 10)
                .frame(minHeight: 60)
            }
            RowLine()
            Text(store.mocks.blueprintNote(for: config.track))
                .font(.appFootnote)
                .foregroundStyle(Palette.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.vertical, 14)
        }
        .animation(reduceMotion ? nil : Motion.snappy, value: config.timed)
        .animation(reduceMotion ? nil : Motion.snappy, value: preset)
    }

    private func option<Chips: View>(_ title: String, @ViewBuilder chips: () -> Chips) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title)
                .font(.appBodyMedium)
                .foregroundStyle(Palette.textPrimary)
            HStack(spacing: 6) { chips() }
        }
        .padding(.vertical, 14)
    }

    private func countChip(_ value: Int) -> some View {
        let available = min(value, bankCount)
        return Button {
            Haptics.select()
            withAnimation(Motion.quick) {
                config.questionCount = available
                preset = .custom
            }
        } label: {
            Text("\(value)")
                .font(.appFootnote.weight(.semibold))
                .foregroundStyle(config.questionCount == available ? Palette.canvas : Palette.textPrimary)
                .frame(maxWidth: .infinity)
                .relaxedFrame(height: 44)
                .background(
                    Capsule(style: .continuous)
                        .fill(config.questionCount == available ? Palette.textPrimary : Palette.cardSunken)
                )
                .opacity(value > bankCount ? 0.5 : 1)
        }
        .buttonStyle(PressableButtonStyle(haptic: false))
        .accessibilityLabel("\(value) questions")
        // Expose selection state to VoiceOver as well as through fill colour.
        .accessibilityAddTraits(config.questionCount == available
                                ? [.isButton, .isSelected]
                                : .isButton)
    }

    private func timeChip(_ value: Int) -> some View {
        Button {
            Haptics.select()
            withAnimation(Motion.quick) {
                config.timeLimitMinutes = value
                preset = .custom
            }
        } label: {
            Text("\(value)")
                .font(.appFootnote.weight(.semibold))
                .foregroundStyle(config.timeLimitMinutes == value ? Palette.canvas : Palette.textPrimary)
                .frame(maxWidth: .infinity)
                .relaxedFrame(height: 44)
                .background(
                    Capsule(style: .continuous)
                        .fill(config.timeLimitMinutes == value ? Palette.textPrimary : Palette.cardSunken)
                )
        }
        .buttonStyle(PressableButtonStyle(haptic: false))
        .accessibilityLabel("\(value) minute limit")
        .accessibilityAddTraits(config.timeLimitMinutes == value
                                ? [.isButton, .isSelected]
                                : .isButton)
    }

    private func start() {
        let questions = store.mocks.buildExam(config)
        guard !questions.isEmpty else { return }
        var applied = config
        applied.questionCount = questions.count
        open(MockExamPayload(config: applied, questions: questions))
    }

    /// Starts an exam, asking first if one is saved: there is room for one.
    private func open(_ payload: MockExamPayload) {
        guard store.exams.draft() != nil else {
            flow = ExamFlow(stage: .running(payload))
            return
        }
        replacement = payload
        showingReplace = true
    }

    private func resume() {
        guard let draft else { return }
        guard let payload = store.mocks.resume(draft) else {
            store.exams.discardDraft()
            withAnimation(reduceMotion ? nil : Motion.gentle) { self.draft = nil }
            couldNotResume = true
            return
        }
        flow = ExamFlow(stage: .running(payload))
    }

    // MARK: History

    /// Every attempt as one bar, newest first and brightest.
    private var history: some View {
        PageSection(title: "Your scores",
                    note: summaries.isEmpty ? nil : "\(summaries.count) taken") {
            if summaries.isEmpty {
                Text("Your score shows here after your first exam.")
                    .font(.appCallout)
                    .foregroundStyle(Palette.textSecondary)
                    .padding(.bottom, 16)
            } else {
                // Lazy: attempts only ever grow.
                LazyVStack(spacing: 0) {
                    ForEach(Array(summaries.enumerated()), id: \.element.id) { index, summary in
                        if index > 0 { RowLine() }
                        Button {
                            Haptics.tap()
                            flow = ExamFlow(stage: .review(AttemptReview(id: summary.id)))
                        } label: {
                            scoreRow(summary, isLatest: index == 0)
                        }
                        .buttonStyle(PressableButtonStyle(scale: 0.99, haptic: false))
                    }
                }
            }
        }
    }

    private func scoreRow(_ summary: MockExamSummary, isLatest: Bool) -> some View {
        AXGate { isAX in
            HStack(spacing: 14) {
                Text(summary.date.formatted(.dateTime.day().month(.abbreviated)))
                    .font(.appCallout.weight(.medium))
                    .foregroundStyle(Palette.textPrimary)
                    .frame(width: isAX ? nil : 62, alignment: .leading)
                if !isAX {
                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Capsule().fill(Palette.cardSunken)
                            Capsule()
                                .fill(isLatest ? Palette.markAccent : Palette.deckTones[2])
                                .frame(width: max(12, geo.size.width * summary.scorePercent / 100))
                        }
                    }
                    .frame(height: 12)
                    .decorative()
                }
                Spacer(minLength: 0)
                TwoTone(value: "\(Int(summary.scorePercent.rounded()))", unit: "%", size: 22)
                    .fixedSize()
            }
            .frame(minHeight: 58)
            .contentShape(Rectangle())
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(summary.date.formatted(date: .abbreviated, time: .omitted)), \(summary.track.shortName), \(Int(summary.scorePercent.rounded())) percent, \(summary.correctCount) of \(summary.questionCount) correct")
        .accessibilityHint("Opens the results")
        .accessibilityAddTraits(.isButton)
    }

    private func reload() {
        summaries = store.mocks.summaries()
        draft = store.exams.draft()
        bankCount = store.bank.questionCount()
        config.track = store.settings.track
        config.questionCount = min(config.questionCount, max(1, bankCount))
    }

    /// The real exams, plus the all-cluster mix while the student is still
    /// undecided, so the menu can show what the exam will actually draw on.
    private var examOptions: [StudyTrack] {
        store.settings.track == .undecided ? StudyTrack.allTracks + [.undecided] : StudyTrack.allTracks
    }

    private func applyPreset(_ selected: MockExamPreset) {
        guard selected != .custom else { return }
        withAnimation(Motion.quick) {
            config.apply(selected)
            config.questionCount = min(config.questionCount, max(1, bankCount))
        }
    }
}

// MARK: - Payload

struct MockExamPayload: Identifiable {
    let id = UUID()
    let config: MockExamConfig
    let questions: [QuestionData]
    /// Where the student had got to, for an exam being picked up again.
    var draft: ExamDraft? = nil
}

/// Wrapper so a completed attempt can be identified without making `UUID`
/// itself `Identifiable` (§8.2).
struct AttemptReview: Identifiable {
    let id: UUID
}

/// What the exam cover is showing. The id is fixed for the life of the
/// cover: a new one would make SwiftUI close it and open another, which is
/// the handoff this exists to avoid. Moving from the exam to its results
/// changes `stage` only.
struct ExamFlow: Identifiable {
    enum Stage {
        case running(MockExamPayload)
        case review(AttemptReview)
    }

    let id = UUID()
    var stage: Stage
}

// MARK: - Score trend chart

struct ScoreTrendChart: View {
    let summaries: [MockExamSummary]
    /// Off where the card the chart sits in already carries a heading; two
    /// titles ten points apart is the caller's card saying it twice.
    var showsTitle: Bool = true

    private var points: [Double] { summaries.map(\.scorePercent) }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if showsTitle || points.last != nil {
                HStack {
                    if showsTitle {
                        Text("Score trend")
                            .font(.appCaptionBold)
                            .foregroundStyle(Palette.textSecondary)
                    }
                    Spacer()
                    if let last = points.last {
                        // Says which attempt the figure belongs to. It used to
                        // be a bare percentage floating above a line of dots.
                        Text("Latest \(Int(last.rounded()))%")
                            .font(.appCaptionBold)
                            .foregroundStyle(Palette.markAccent)
                            .monospacedDigit()
                    }
                }
            }

            GeometryReader { geo in
                ZStack(alignment: .bottomLeading) {
                    ForEach([0.0, 0.5, 1.0], id: \.self) { level in
                        Rectangle()
                            .fill(Palette.stroke)
                            .frame(height: 0.5)
                            .offset(y: -geo.size.height * level)
                            .frame(maxHeight: .infinity, alignment: .bottom)
                    }

                    if points.count >= 2 {
                        Path { path in
                            for (index, value) in points.enumerated() {
                                let x = geo.size.width * Double(index) / Double(max(1, points.count - 1))
                                let y = geo.size.height * (1 - min(1, value / 100))
                                index == 0 ? path.move(to: CGPoint(x: x, y: y))
                                           : path.addLine(to: CGPoint(x: x, y: y))
                            }
                        }
                        .stroke(Palette.markAccent, style: StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))
                    }

                    ForEach(Array(points.enumerated()), id: \.offset) { index, value in
                        Circle()
                            .fill(Palette.markAccent)
                            .frame(width: 6, height: 6)
                            .position(
                                x: points.count == 1
                                    ? geo.size.width / 2
                                    : geo.size.width * Double(index) / Double(max(1, points.count - 1)),
                                y: geo.size.height * (1 - min(1, value / 100))
                            )
                    }
                }
            }
            .frame(height: 72)

            // The x axis was missing entirely: position is attempt order, so
            // two dots could be a day apart or six months. `MockExamSummary`
            // has carried the date all along and nothing read it.
            HStack(alignment: .firstTextBaseline) {
                axisLabel("0%", Self.dayLabel(summaries.first?.date))
                Spacer(minLength: 8)
                axisLabel("100%", Self.dayLabel(summaries.last?.date), alignment: .trailing)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Cluster exam score trend")
        .accessibilityValue(spokenTrend)
    }

    private func axisLabel(_ scale: String, _ day: String?, alignment: HorizontalAlignment = .leading) -> some View {
        VStack(alignment: alignment, spacing: 1) {
            Text(scale)
                .font(.appCaption)
                .foregroundStyle(Palette.textSecondary)
            if let day {
                Text(day)
                    .font(.appCaption)
                    .foregroundStyle(Palette.textSecondary)
            }
        }
    }

    /// Each score paired with the day it was scored, rather than a run of bare
    /// percentages in an order VoiceOver cannot explain.
    private var spokenTrend: String {
        summaries.map { summary in
            let day = Self.dayLabel(summary.date).map { " on \($0)" } ?? ""
            return "\(Int(summary.scorePercent.rounded())) percent\(day)"
        }
        .joined(separator: ", ")
    }

    private static func dayLabel(_ date: Date?) -> String? {
        guard let date else { return nil }
        return date.formatted(.dateTime.day().month(.abbreviated))
    }
}
