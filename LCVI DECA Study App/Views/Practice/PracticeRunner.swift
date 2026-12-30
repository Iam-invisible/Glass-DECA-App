//
//  PracticeRunner.swift
//  LCVI DECA Study App
//
//  Drives a single practice session: selection, reveal, scoring and timing.
//

import Combine
import Foundation
import SwiftUI

@MainActor
final class PracticeRunner: ObservableObject {
    struct AnswerLog {
        let question: QuestionData
        let selectedIndex: Int
        let isCorrect: Bool
        /// The student said so before checking.
        var guessed = false
    }

    let questions: [QuestionData]
    let mode: PracticeMode
    let cluster: DECACluster?
    let composition: [String]
    let timeLimit: TimeInterval?

    /// Everything that belongs to the question on screen. It is one value so
    /// that moving on is one change: the page can redraw between two, and it
    /// showed the next question's reason in the panel that was leaving.
    private struct Turn {
        var index = 0
        var selected: Int?
        var revealed = false
        var isGuess = false
        var crossedOut: Set<Int> = []
        var aiExplanation: String?
        var isLoadingAI = false
        var aiFailed = false
    }

    @Published private var turn = Turn()

    var index: Int { turn.index }
    private(set) var selected: Int? {
        get { turn.selected } set { turn.selected = newValue }
    }
    private(set) var revealed: Bool {
        get { turn.revealed } set { turn.revealed = newValue }
    }
    /// The student has marked the answer they are about to check as a guess.
    private(set) var isGuess: Bool {
        get { turn.isGuess } set { turn.isGuess = newValue }
    }
    /// Answers the student has ruled out on this question.
    private(set) var crossedOut: Set<Int> {
        get { turn.crossedOut } set { turn.crossedOut = newValue }
    }
    private(set) var aiExplanation: String? {
        get { turn.aiExplanation } set { turn.aiExplanation = newValue }
    }
    private(set) var isLoadingAI: Bool {
        get { turn.isLoadingAI } set { turn.isLoadingAI = newValue }
    }
    private(set) var aiFailed: Bool {
        get { turn.aiFailed } set { turn.aiFailed = newValue }
    }

    @Published private(set) var correctCount = 0
    @Published private(set) var finished = false
    @Published private(set) var log: [AnswerLog] = []

    @Published private(set) var secondsRemaining: TimeInterval = 0

    /// Session earnings measured from the balance delta so all bonuses are included.
    @Published private(set) var coinsEarned = 0
    private var coinsAtStart: Int?

    private(set) var sessionID: UUID?
    private var questionStart = Date()
    private var sessionStart = Date()
    private var ticker: AnyCancellable?
    private var aiTask: Task<Void, Never>?
    private var draft: Draft?
    private var draftCount = 0
    /// Held so the clock can finish the session when a timed run ends.
    private weak var store: AppStore?

    init(session: BuiltSession, timeLimit: TimeInterval? = nil) {
        // Shuffle once so view updates do not reorder the session.
        self.questions = session.questions.presented()
        self.mode = session.mode
        self.cluster = session.cluster
        self.composition = session.composition
        self.timeLimit = timeLimit
        self.secondsRemaining = timeLimit ?? 0
    }

    // MARK: Derived

    var current: QuestionData? {
        questions.indices.contains(index) ? questions[index] : nil
    }

    var progress: Double {
        questions.isEmpty ? 0 : Double(index) / Double(questions.count)
    }

    /// Coins earned from answers before goal, streak, and achievement bonuses.
    var coinsFromAnswers: Int {
        correctCount * CoinRate.correctAnswer
            + max(0, log.count - correctCount) * CoinRate.answer
    }

    var coinsFromBonuses: Int { max(0, coinsEarned - coinsFromAnswers) }

    var isLastQuestion: Bool { index >= questions.count - 1 }

    var elapsed: TimeInterval { Date().timeIntervalSince(sessionStart) }

    var accuracy: Double {
        log.isEmpty ? 0 : Double(correctCount) / Double(log.count)
    }

    var timeDisplay: String {
        let value = max(0, Int(secondsRemaining.rounded()))
        return String(format: "%d:%02d", value / 60, value % 60)
    }

    var isTimeCritical: Bool { timeLimit != nil && secondsRemaining <= 30 }

    // MARK: Lifecycle

    func start(store: AppStore) {
        self.store = store
        coinsAtStart = store.settings.coins
        sessionID = store.sessions.createSession(mode: mode, cluster: cluster)
        sessionStart = Date()
        questionStart = Date()
        Haptics.prepare()
        SoundEffects.prepare()
        store.ai.prewarm(loadingCoach: store.settings.aiAutoExplain)

        if timeLimit != nil {
            ticker = Timer.publish(every: 0.5, on: .main, in: .common)
                .autoconnect()
                .sink { [weak self] _ in self?.tickClock() }
        }
    }

    private func tickClock() {
        guard let limit = timeLimit else { return }
        let remaining = limit - Date().timeIntervalSince(sessionStart)
        secondsRemaining = max(0, remaining)
        if remaining <= 0 {
            ticker?.cancel()
            ticker = nil
            guard !finished else { return }
            // Running out of time finishes the session like the last answer
            // does, so it is recorded and counts towards achievements.
            if let store, !log.isEmpty {
                complete(store: store)
            } else {
                Haptics.sessionComplete()
                withAnimation(Motion.gentle) { finished = true }
            }
        }
    }

    // MARK: Answering

    func select(_ choice: Int) {
        guard !revealed else { return }
        Haptics.tap()
        withAnimation(Motion.quick) {
            selected = choice
            crossedOut.remove(choice)
        }
        // Started now and kept out of sight until the answer is checked, so
        // most of the writing is done by the time it is asked for. The pause
        // lets a student settle on a choice first.
        if let store, let question = current, store.settings.aiAutoExplain, store.ai.isUsable,
           draft?.choice != choice {
            draftExplanation(store: store, question: question, choice: choice, after: 0.4)
        }
    }

    /// Rules an answer out, or brings it back.
    func toggleCrossOut(_ choice: Int) {
        guard !revealed else { return }
        Haptics.impact(.medium, intensity: 0.7)
        withAnimation(Motion.quick) {
            if crossedOut.remove(choice) == nil {
                crossedOut.insert(choice)
                if selected == choice {
                    selected = nil
                    dropDraft()
                }
            }
        }
    }

    /// Right answers in a row, up to the last one given.
    var rightInARow: Int { log.reversed().prefix(while: \.isCorrect).count }

    func toggleGuess() {
        guard !revealed else { return }
        Haptics.select()
        withAnimation(Motion.quick) { isGuess.toggle() }
    }

    /// Right answers the student marked as guesses.
    var luckyGuesses: Int { log.filter { $0.guessed && $0.isCorrect }.count }

    /// Commits the current selection. Returns the question that was answered.
    @discardableResult
    func submit(store: AppStore) -> QuestionData? {
        guard let question = current, let choice = selected, !revealed else { return nil }

        let isCorrect = choice == question.correctIndex
        let seconds = Date().timeIntervalSince(questionStart)

        withAnimation(Motion.reveal) { revealed = true }

        if isCorrect {
            correctCount += 1
            Haptics.success()
            SoundEffects.correct()
        } else {
            Haptics.error()
            SoundEffects.wrong()
        }

        log.append(AnswerLog(question: question, selectedIndex: choice, isCorrect: isCorrect, guessed: isGuess))

        store.recordAnswer(question: question,
                           selectedIndex: choice,
                           seconds: seconds,
                           sessionID: sessionID,
                           mode: mode,
                           guessed: isGuess)

        if let opening = coinsAtStart {
            coinsEarned = max(0, store.settings.coins - opening)
        }

        if store.settings.aiAutoExplain && store.ai.isUsable {
            requestAIExplanation(store: store, question: question, selectedIndex: choice)
        }
        return question
    }

    // MARK: AI explanation

    /// An explanation being written, for one answer to one question. It exists
    /// before the student checks, so nothing here reaches the page until
    /// `isWanted`.
    private struct Draft {
        let number: Int
        let choice: Int
        var hasStarted = false
        var text: String?
        var isDone = false
        var isWanted = false
    }

    func requestAIExplanation(store: AppStore, question: QuestionData, selectedIndex: Int) {
        guard store.ai.isUsable, !isLoadingAI, aiExplanation == nil else { return }
        isLoadingAI = true
        aiFailed = false

        guard let draft, draft.choice == selectedIndex, draft.hasStarted,
              !(draft.isDone && draft.text == nil) else {
            draftExplanation(store: store, question: question, choice: selectedIndex)
            self.draft?.isWanted = true
            return
        }
        // A beat for the marking to land first, so the light that brings the
        // answer in has a button to come out of.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { [weak self] in
            guard let self, self.draft?.number == draft.number else { return }
            self.draft?.isWanted = true
            self.showDraft()
        }
    }

    private func draftExplanation(store: AppStore, question: QuestionData, choice: Int, after pause: Double = 0) {
        aiTask?.cancel()
        draftCount += 1
        let number = draftCount
        draft = Draft(number: number, choice: choice, hasStarted: pause == 0)
        aiTask = Task { @MainActor [weak self] in
            if pause > 0 {
                try? await Task.sleep(nanoseconds: UInt64(pause * 1_000_000_000))
                guard !Task.isCancelled, self?.draft?.number == number else { return }
                self?.draft?.hasStarted = true
            }
            let text = await store.ai.explainAnswer(question: question, selectedIndex: choice) { partial in
                self?.received(partial, for: number, isDone: false)
            }
            guard !Task.isCancelled else { return }
            self?.received(text, for: number, isDone: true)
        }
    }

    /// The student may have moved on while the model worked. An explanation
    /// belongs to the answer it was written for, never to whichever question is
    /// on screen when it lands.
    private func received(_ text: String?, for number: Int, isDone: Bool) {
        guard draft?.number == number else { return }
        draft?.text = text
        draft?.isDone = isDone
        showDraft()
    }

    private func showDraft() {
        guard let draft, draft.isWanted, revealed else { return }
        if let text = draft.text, aiExplanation == nil {
            withAnimation(Motion.reveal) { aiExplanation = text }
            Haptics.tap()
        } else if aiExplanation != draft.text {
            aiExplanation = draft.text
        }
        if draft.isDone {
            isLoadingAI = false
            aiFailed = draft.text == nil
        }
    }

    private func dropDraft() {
        aiTask?.cancel()
        aiTask = nil
        draft = nil
    }

    func advance(store: AppStore) {
        guard revealed, !finished else { return }
        if isLastQuestion {
            complete(store: store)
            return
        }
        dropDraft()
        withAnimation(Motion.snappy) { turn = Turn(index: index + 1) }
        questionStart = Date()
    }

    func complete(store: AppStore) {
        guard !finished else { return }
        ticker?.cancel()
        ticker = nil
        dropDraft()
        Haptics.sessionComplete()
        store.finishPracticeSession(sessionID: sessionID,
                                    mode: mode,
                                    questionCount: log.count,
                                    correctCount: correctCount,
                                    seconds: elapsed)
        // Achievements are paid as the session finishes, so measure again.
        if let opening = coinsAtStart {
            coinsEarned = max(0, store.settings.coins - opening)
        }
        withAnimation(Motion.gentle) { finished = true }
    }

    /// Ends early (the user tapped close) but still saves what was answered.
    func abandon(store: AppStore) {
        ticker?.cancel()
        ticker = nil
        dropDraft()
        guard !log.isEmpty, !finished else { return }
        store.finishPracticeSession(sessionID: sessionID,
                                    mode: mode,
                                    questionCount: log.count,
                                    correctCount: correctCount,
                                    seconds: elapsed)
    }

    // MARK: Summary helpers

    var missedQuestions: [QuestionData] { log.filter { !$0.isCorrect }.map(\.question) }

    var improvedTags: [String] {
        var tags = Set<String>()
        for entry in log where entry.isCorrect { entry.question.tags.forEach { tags.insert($0) } }
        for entry in log where !entry.isCorrect { entry.question.tags.forEach { tags.remove($0) } }
        return tags.sorted()
    }

    var weakTags: [String] {
        var tags = Set<String>()
        for entry in log where !entry.isCorrect { entry.question.tags.forEach { tags.insert($0) } }
        return tags.sorted()
    }
}
