//
//  MockExamRunView.swift
//  LCVI DECA Study App
//
//  Distraction-free exam mode: free navigation, flagging, optional timer.
//

import Combine
import SwiftUI

@MainActor
final class MockExamRunner: ObservableObject {
    let config: MockExamConfig
    let questions: [QuestionData]

    @Published var index = 0
    @Published var selections: [UUID: Int] = [:]
    @Published var flags: Set<UUID> = []
    /// Answers ruled out, for this sitting only. A saved exam forgets them.
    @Published private(set) var crossedOut: [UUID: Set<Int>] = [:]
    @Published private(set) var secondsRemaining: TimeInterval = 0
    @Published private(set) var elapsed: TimeInterval = 0
    @Published private(set) var timeExpired = false
    /// Time with each question on screen, for the pace shown afterwards.
    private var seconds: [UUID: Double] = [:]

    /// The clock runs only while this is set, which is only while the exam is
    /// on screen. Leaving, or a call coming in, costs no time.
    private var lastTick: Date?
    private var ticker: AnyCancellable?

    init(config: MockExamConfig, questions: [QuestionData], draft: ExamDraft? = nil) {
        self.config = config
        self.questions = questions
        if let draft {
            index = draft.index
            elapsed = draft.elapsed
            for item in draft.items {
                selections[item.id] = item.answer
                if item.flagged { flags.insert(item.id) }
                seconds[item.id] = item.seconds
            }
        }
        self.secondsRemaining = max(0, Double(config.timeLimitMinutes * 60) - elapsed)
    }

    var current: QuestionData? { questions.indices.contains(index) ? questions[index] : nil }
    var answeredCount: Int { selections.count }
    var progress: Double {
        questions.isEmpty ? 0 : Double(answeredCount) / Double(questions.count)
    }
    var isLast: Bool { index >= questions.count - 1 }
    var isFirst: Bool { index <= 0 }

    var timeDisplay: String {
        let value = max(0, Int(secondsRemaining.rounded()))
        return String(format: "%d:%02d", value / 60, value % 60)
    }

    var elapsedDisplay: String {
        let value = max(0, Int(elapsed.rounded()))
        return String(format: "%d:%02d", value / 60, value % 60)
    }

    var isTimeCritical: Bool { config.timed && secondsRemaining <= 60 }

    func begin() {
        guard ticker == nil, !timeExpired else { return }
        lastTick = Date()
        Haptics.prepare()
        ticker = Timer.publish(every: 0.5, on: .main, in: .common)
            .autoconnect()
            .sink { [weak self] _ in self?.tick() }
    }

    private func tick() {
        let now = Date()
        let step = max(0, now.timeIntervalSince(lastTick ?? now))
        lastTick = now
        let before = secondsRemaining
        elapsed += step
        if let current { seconds[current.id, default: 0] += step }
        guard config.timed else { return }
        let limit = Double(config.timeLimitMinutes * 60)
        secondsRemaining = max(0, limit - elapsed)

        if secondsRemaining <= 0 && !timeExpired {
            timeExpired = true
            Haptics.warning()
            stop()
        } else if [300, 60].contains(where: { before > $0 && secondsRemaining <= $0 }) {
            Haptics.warning()
        }
    }

    func stop() {
        if ticker != nil, !timeExpired { tick() }
        ticker?.cancel()
        ticker = nil
        lastTick = nil
    }

    /// Whole seconds on each question, in the exam's order.
    var secondsInOrder: [Int] { questions.map { Int((seconds[$0.id] ?? 0).rounded()) } }

    /// Everything needed to pick this exam up again.
    var draft: ExamDraft {
        ExamDraft(track: config.track.storageID, timed: config.timed,
                  timeLimitMinutes: config.timeLimitMinutes, weakTopicsOnly: config.weakTopicsOnly,
                  code: config.code,
                  items: questions.map {
                      ExamDraft.Item(id: $0.id, order: $0.canonicalOrder, content: contents[$0.id] ?? 0,
                                     answer: selections[$0.id], flagged: flags.contains($0.id),
                                     seconds: seconds[$0.id] ?? 0)
                  },
                  index: index, elapsed: elapsed, savedAt: Date())
    }

    /// Worked out once: a save follows every answer.
    private lazy var contents: [UUID: UInt64] = Dictionary(questions.map { ($0.id, $0.contentDigest) },
                                                           uniquingKeysWith: { first, _ in first })

    func select(_ choice: Int) {
        guard let question = current else { return }
        Haptics.tap()
        selections[question.id] = choice
        crossedOut[question.id]?.remove(choice)
    }

    /// Rules an answer out, or brings it back.
    func toggleCrossOut(_ choice: Int) {
        guard let question = current else { return }
        Haptics.impact(.medium, intensity: 0.7)
        if crossedOut[question.id]?.remove(choice) == nil {
            crossedOut[question.id, default: []].insert(choice)
            if selections[question.id] == choice { selections[question.id] = nil }
        }
    }

    func toggleFlag() {
        guard let question = current else { return }
        Haptics.select()
        if flags.contains(question.id) {
            flags.remove(question.id)
        } else {
            flags.insert(question.id)
        }
    }

    func go(to newIndex: Int) {
        guard questions.indices.contains(newIndex) else { return }
        index = newIndex
    }

    func next() { if !isLast { index += 1 } }
    func previous() { if !isFirst { index -= 1 } }

    var isFlagged: Bool {
        guard let question = current else { return false }
        return flags.contains(question.id)
    }

    var unansweredCount: Int { questions.count - selections.count }

    deinit { ticker?.cancel() }
}

struct MockExamRunView: View {
    let payload: MockExamPayload
    var onFinish: (UUID) -> Void

    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.glassReduceMotion) private var reduceMotion
    @Environment(\.glassDifferentiateWithoutColor) private var differentiateWithoutColor

    @StateObject private var runner: MockExamRunner
    @State private var showingSubmitConfirm = false
    @State private var showingExitConfirm = false
    @State private var showingNavigator = false
    @State private var submitted = false
    /// DECA Ontario allows a scientific calculator on cluster exams, so the
    /// practice exam has one. One model for the whole exam.
    @StateObject private var calculator = CalculatorModel()
    @State private var showingCalculator = false
    @StateObject private var dealer = CardDealer()
    @State private var flowHeight: CGFloat = 0

    init(payload: MockExamPayload, onFinish: @escaping (UUID) -> Void) {
        self.payload = payload
        self.onFinish = onFinish
        _runner = StateObject(wrappedValue: MockExamRunner(config: payload.config,
                                                           questions: payload.questions,
                                                           draft: payload.draft))
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            questionBody
            if showingCalculator {
                CalculatorPanel(model: calculator,
                                keyHeight: CalculatorLayout.keyHeight(for: flowHeight)) {
                    toggleCalculator()
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 8)
                .transition(reduceMotion ? .opacity
                            : .move(edge: .bottom).combined(with: .opacity))
            }
            // The calculator takes the footer's place while it is open, so
            // the question keeps room above it. Closing it brings it back.
            if !showingCalculator {
                footer
            }
        }
        .background(
            GeometryReader { geo in
                Color.clear
                    .onAppear { flowHeight = geo.size.height }
                    .onChange(of: geo.size.height) { flowHeight = $0 }
            }
        )
        .background(Palette.canvas.ignoresSafeArea())
        .statusInk(overBlue: true)
        .onDisappear {
            if store.settings.crossOutHintsLeft > 0 { store.settings.crossOutHintsLeft -= 1 }
        }
        .onAppear {
            runner.begin()
            save()
        }
        // After every answer, flag and move, so a dead battery costs nothing
        // but the question on screen.
        .onChange(of: runner.selections) { _ in save() }
        .onChange(of: runner.flags) { _ in save() }
        .onChange(of: runner.index) { _ in save() }
        .onChange(of: scenePhase) { phase in
            guard !submitted else { return }
            switch phase {
            case .background:
                runner.stop()
                save()
            case .active:
                runner.begin()
            default:
                break
            }
        }
        // The celebration and bunny layers are on the cover in
        // `MockExamsView`, which carries them on into the results.
        .interactiveDismissDisabled(true)
        .sheet(isPresented: $showingNavigator) { navigator }
        .confirmationDialog("Submit this exam?",
                            isPresented: $showingSubmitConfirm,
                            titleVisibility: .visible) {
            Button("Submit", role: .destructive) { submit() }
            Button("Keep working", role: .cancel) { }
        } message: {
            Text(runner.unansweredCount == 0
                 ? "All \(runner.questions.count) questions are answered."
                 : "\(runner.unansweredCount) question\(runner.unansweredCount == 1 ? " is" : "s are") still unanswered. They'll be marked incorrect.")
        }
        .confirmationDialog("Leave the exam?",
                            isPresented: $showingExitConfirm,
                            titleVisibility: .visible) {
            Button("Save and leave") {
                runner.stop()
                save()
                dismiss()
            }
            Button("Discard exam", role: .destructive) {
                runner.stop()
                submitted = true
                store.exams.discardDraft()
                dismiss()
            }
            Button("Keep working", role: .cancel) { }
        } message: {
            Text("A saved exam keeps your answers and stops the clock until you come back.")
        }
        .onChange(of: runner.timeExpired) { expired in
            guard expired else { return }
            // Nothing left open to submit a second time from.
            showingSubmitConfirm = false
            showingNavigator = false
            submit()
        }
    }

    private func save() {
        guard !submitted else { return }
        store.exams.save(runner.draft)
    }

    private func toggleCalculator() {
        withAnimation(reduceMotion ? nil : Motion.snappy) {
            showingCalculator.toggle()
        }
    }

    // MARK: Header

    private var header: some View {
        VStack(spacing: 12) {
            HStack(spacing: 8) {
                RoundButton(symbol: "xmark", label: "Exit exam",
                            ink: .white, fill: .white.opacity(0.16)) { showingExitConfirm = true }
                Text(payload.config.timed ? runner.timeDisplay : runner.elapsedDisplay)
                    .font(.numeric(30, weight: .medium))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .frame(maxWidth: .infinity)
                    .accessibilityLabel(payload.config.timed ? "Time left \(runner.timeDisplay)"
                                                             : "Time taken \(runner.elapsedDisplay)")
                RoundButton(symbol: "x.squareroot",
                            label: showingCalculator ? "Hide calculator" : "Calculator",
                            ink: showingCalculator ? Palette.heroInk : .white,
                            fill: showingCalculator ? .white : .white.opacity(0.16)) { toggleCalculator() }
                RoundButton(symbol: "square.grid.3x3.fill", label: "Question navigator",
                            ink: .white, fill: .white.opacity(0.16)) { showingNavigator = true }
            }

            VStack(spacing: 8) {
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule().fill(.white.opacity(0.26))
                        Capsule()
                            .fill(.white)
                            .frame(width: max(8, geo.size.width * runner.progress))
                            .animation(reduceMotion ? nil : Motion.snappy, value: runner.progress)
                        if payload.config.timed {
                            // Where an even pace would be by now.
                            Capsule()
                                .fill(Color(lightHex: 0xFFC061, darkHex: 0xFFC061))
                                .frame(width: 4, height: 18)
                                .offset(x: min(geo.size.width - 4, geo.size.width * pace))
                        }
                    }
                    .frame(height: geo.size.height)
                }
                .frame(height: 8)
                .decorative()

                HStack {
                    Text("Question \(runner.index + 1) of \(runner.questions.count)")
                    Spacer(minLength: 8)
                    Text(paceNote)
                }
                .font(.appFootnote.weight(.medium))
                .monospacedDigit()
                .foregroundStyle(.white)
                .axLineLimit(1)
                .axScale(0.7)
            }
            .padding(.horizontal, 6)
        }
        .padding(.horizontal, 18)
        .padding(.top, 6)
        .padding(.bottom, 12)
        .questionBar()
        .zIndex(1)
    }

    /// The share of the time gone, 0...1.
    private var pace: Double {
        min(1, runner.elapsed / Double(max(1, payload.config.timeLimitMinutes * 60)))
    }

    /// Says how far behind an even pace the answers are, once it is enough to
    /// act on. Otherwise how many are done.
    private var paceNote: String {
        let behind = Int(pace * Double(runner.questions.count)) - runner.answeredCount
        if payload.config.timed, behind >= 3 { return "\(behind) behind the clock" }
        return "\(runner.answeredCount) answered"
    }

    // MARK: Body

    /// Deals the next question's card in, or brings the last one back.
    private func turn(forward: Bool) {
        let animated = !reduceMotion && !UIAccessibility.isVoiceOverRunning
        dealer.turn(forward: forward, animated: animated) {
            if forward { runner.next() } else { runner.previous() }
        }
    }

    private var questionBody: some View {
        ScrollViewReader { proxy in
        ScrollView {
            VStack(alignment: .leading, spacing: 8) {
                if let question = runner.current {
                    // No concept links here: the real exam has no glossary.
                    StemCard {
                        Text(question.text)
                            .font(.appStem)
                            .foregroundStyle(Palette.textPrimary)
                            .lineSpacing(4)
                    }
                    .dealt(by: dealer)

                    if let figure = QuestionFigure.forQuestion(question.id) {
                        QuestionFigureView(figure: figure)
                            .frame(maxWidth: .infinity)
                            .appCard()
                            .dealtRow(0, by: dealer)
                    }

                    VStack(spacing: 8) {
                        ForEach(Array(question.choices.enumerated()), id: \.offset) { index, text in
                            AnswerChoiceButton(letter: AnswerLetter(rawValue: index)?.label ?? "?",
                                               text: text,
                                               state: runner.selections[question.id] == index ? .selected : .neutral,
                                               isCrossedOut: runner.crossedOut[question.id]?.contains(index) ?? false,
                                               onCrossOut: { crossOut(index) }) {
                                runner.select(index)
                            }
                            .dealtRow(index, by: dealer)
                        }
                    }
                    if runner.index == 0 { CrossOutHint() }
                }
            }
            .padding(.horizontal, 12)
            .padding(.bottom, 14)
            .questionBlue()
            .id(runner.index)
        }
        .onChange(of: runner.index) { proxy.scrollTo($0, anchor: .top) }
        }
    }

    private func crossOut(_ index: Int) {
        withAnimation(Motion.quick) {
            runner.toggleCrossOut(index)
            store.settings.crossOutHintsLeft = 0
        }
    }

    // MARK: Footer

    private var footer: some View {
        FootBar {
            HStack(spacing: 8) {
                Button {
                    Haptics.tap()
                    turn(forward: false)
                } label: {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 18, weight: .medium))
                        .foregroundStyle(runner.isFirst ? Palette.textTertiary : Palette.textPrimary)
                        .frame(width: 58, height: 58)
                        .background(Circle().fill(Palette.card))
                }
                .buttonStyle(PressableButtonStyle(haptic: false))
                .disabled(runner.isFirst)
                .accessibilityLabel("Previous question")

                Button { runner.toggleFlag() } label: {
                    HStack(spacing: 7) {
                        Image(systemName: runner.isFlagged ? "flag.fill" : "flag")
                            .font(.system(size: 16, weight: .medium))
                            .bump(on: runner.isFlagged, peak: 1.4) { _, on in on }
                        AXGate { isAX in
                            if !isAX { Text(runner.isFlagged ? "Flagged" : "Flag").font(.appHeadline).lineLimit(1) }
                        }
                    }
                    .foregroundStyle(runner.isFlagged ? Palette.practiseInk : Palette.textPrimary)
                    .frame(maxWidth: .infinity, minHeight: 58)
                    .background(Capsule(style: .continuous)
                        .fill(runner.isFlagged ? Palette.practiseSoft : Palette.card))
                }
                .buttonStyle(PressableButtonStyle(haptic: false))
                .accessibilityLabel(runner.isFlagged ? "Remove flag" : "Flag for review")

                PrimaryButton(title: runner.isLast ? "Submit" : "Next") {
                    if runner.isLast { showingSubmitConfirm = true } else { turn(forward: true) }
                }
            }
        }
    }

    // MARK: Navigator

    private var navigator: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Metrics.tileGap) {
                    VStack(alignment: .leading, spacing: 16) {
                    legend
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 5),
                              spacing: 8) {
                        ForEach(Array(runner.questions.enumerated()), id: \.offset) { index, question in
                            Button {
                                Haptics.tap()
                                runner.go(to: index)
                                showingNavigator = false
                            } label: {
                                Text("\(index + 1)")
                                    .font(.appFootnote.weight(.semibold))
                                    .monospacedDigit()
                                    .foregroundStyle(navigatorForeground(question))
                                    .frame(maxWidth: .infinity)
                                    .frame(height: 52)
                                    .background(
                                        RoundedRectangle(cornerRadius: Metrics.controlRadius, style: .continuous)
                                            .fill(navigatorFill(question))
                                    )
                                    .overlay(
                                        RoundedRectangle(cornerRadius: Metrics.controlRadius, style: .continuous)
                                            .strokeBorder(index == runner.index ? Palette.textPrimary : .clear,
                                                          lineWidth: 2.5)
                                    )
                                    .overlay(alignment: .topTrailing) {
                                        navigatorMark(question)
                                    }
                            }
                            .buttonStyle(PressableButtonStyle(haptic: false))
                            .accessibilityLabel("Question \(index + 1)")
                            .accessibilityValue(navigatorValue(question))
                            // Current question rides the trait rather than the
                            // value string: VoiceOver announces selection in
                            // the student's own language, and it keeps the
                            // value to two clauses.
                            .accessibilityAddTraits(index == runner.index
                                                    ? [.isButton, .isSelected]
                                                    : .isButton)
                        }
                    }
                    }
                    .appCard()

                    PrimaryButton(title: "Submit exam", systemImage: "checkmark") {
                        showingNavigator = false
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                            // The clock may have run out in the meantime.
                            if !submitted { showingSubmitConfirm = true }
                        }
                    }
                    .padding(.horizontal, 10)
                    .padding(.top, 10)
                }
                .padding(Metrics.tileGap)
                .padding(.bottom, 20)
            }
            .appCanvas()
            .bluePage("Questions", symbol: "xmark", label: "Close") { showingNavigator = false }
        }
    }

    /// Adds flag and answer marks when Differentiate Without Color is enabled.
    @ViewBuilder
    private func navigatorMark(_ question: QuestionData) -> some View {
        if differentiateWithoutColor {
            if runner.flags.contains(question.id) {
                navigatorGlyph("flag.fill")
            } else if runner.selections[question.id] != nil {
                navigatorGlyph("checkmark", ink: Palette.markFillInk)
            }
        }
    }

    private func navigatorGlyph(_ name: String, ink: Color = Palette.textPrimary) -> some View {
        Image(systemName: name)
            .font(.system(size: 8, weight: .bold))
            .foregroundStyle(ink)
            .padding(3)
            .decorative()
    }

    private var legend: some View {
        HStack(spacing: 14) {
            legendItem(color: Palette.markFill, glyph: "checkmark", label: "Answered")
            legendItem(color: Palette.practiseSoft, glyph: "flag.fill", label: "Flagged")
            legendItem(color: Palette.cardSunken, glyph: nil, label: "Blank")
            Spacer(minLength: 0)
        }
        .font(.appFootnote)
    }

    private func legendItem(color: Color, glyph: String?, label: String) -> some View {
        HStack(spacing: 5) {
            Circle().fill(color).frame(width: 16, height: 16)
                .overlay {
                    if differentiateWithoutColor, let glyph {
                        Image(systemName: glyph)
                            .font(.system(size: 7, weight: .bold))
                            .foregroundStyle(glyph == "checkmark" ? Palette.markFillInk : Palette.textPrimary)
                    }
                }
            Text(label).foregroundStyle(Palette.textSecondary)
        }
    }

    /// VoiceOver value for a question's answered and flagged states.
    private func navigatorValue(_ question: QuestionData) -> String {
        let answered = runner.selections[question.id] != nil ? "Answered" : "Not answered"
        return runner.flags.contains(question.id) ? "Flagged. \(answered)" : answered
    }

    private func navigatorFill(_ question: QuestionData) -> Color {
        if runner.flags.contains(question.id) { return Palette.practiseSoft }
        if runner.selections[question.id] != nil { return Palette.markFill }
        return Palette.cardSunken
    }

    private func navigatorForeground(_ question: QuestionData) -> Color {
        if runner.flags.contains(question.id) { return Palette.practiseInk }
        if runner.selections[question.id] != nil { return Palette.markFillInk }
        return Palette.textSecondary
    }

    // MARK: Submit

    /// Reached from the Submit dialog and from the clock running out, and both
    /// can land before the results replace this screen. A second pass would
    /// save the attempt twice, record every mistake twice and count the exam
    /// twice toward achievements.
    private func submit() {
        guard !submitted else { return }
        submitted = true
        runner.stop()
        Haptics.sessionComplete()
        let attemptID = store.finishMockExam(config: payload.config,
                                             questions: runner.questions,
                                             selections: runner.selections,
                                             flags: runner.flags,
                                             elapsedSeconds: runner.elapsed,
                                             seconds: runner.secondsInOrder)
        onFinish(attemptID)
    }
}
