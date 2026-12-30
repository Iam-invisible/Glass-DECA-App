//
//  MockExamService+Shared.swift
//  LCVI DECA Study App
//
//  Two exams that are rebuilt rather than drawn: the one a friend's code
//  names, and the one a student left part way through.
//

import Foundation

enum SharedExamProblem: Error {
    case unreadable, otherVersion, otherQuestions

    var message: String {
        switch self {
        case .unreadable:
            return "That code doesn't work. Check it against your friend's and try again."
        case .otherVersion:
            return "This code was made in a different version of Glass. Update both phones, then make a new code."
        case .otherQuestions:
            return "This phone can't build the same exam, because a built-in question on it was edited or deleted. Ask your friend for another code."
        }
    }
}

extension MockExamService {

    // MARK: By code

    /// The paper a code names, with a digest of it. The same on every phone
    /// that has the same built-in questions, so only those are drawn on.
    func buildExam(_ code: ExamCode) -> (questions: [QuestionData], paper: UInt8)? {
        let pool = bank.questionStubs(in: code.track.selectionCluster).filter(\.isBundled)
        guard pool.count >= code.questionCount else { return nil }
        let chosen = select(code.track, target: code.questionCount, from: pool, preferring: pool) { stubs in
            stubs.map { (stub: $0, rank: code.rank(of: $0.id, round: 1)) }
                .sorted { $0.rank < $1.rank }
                .map(\.stub)
        }
        let questions = bank.questions(for: chosen.map(\.id))
            .map { (question: $0, rank: code.rank(of: $0.id, round: 2)) }
            .sorted { $0.rank < $1.rank }
            .map(\.question)
        guard questions.count == code.questionCount else { return nil }
        return (questions.presented(salt: code.choiceSalt), ExamCode.digest(questions))
    }

    /// A new code with the exam it names.
    func makeSharedExam(track: StudyTrack, questionCount: Int) -> MockExamPayload? {
        let code = ExamCode(track: track, questionCount: questionCount)
        guard let exam = buildExam(code) else { return nil }
        return payload(code, questions: exam.questions, text: code.text(paper: exam.paper))
    }

    /// The exam a friend's code names, or why this phone cannot give it.
    func sharedExam(from text: String) -> Result<MockExamPayload, SharedExamProblem> {
        switch ExamCode.read(text) {
        case .failure(.unreadable):   return .failure(.unreadable)
        case .failure(.otherVersion): return .failure(.otherVersion)
        case .success(let read):
            guard let exam = buildExam(read.code), exam.paper == read.paper else { return .failure(.otherQuestions) }
            return .success(payload(read.code, questions: exam.questions, text: read.code.text(paper: read.paper)))
        }
    }

    private func payload(_ code: ExamCode, questions: [QuestionData], text: String) -> MockExamPayload {
        MockExamPayload(config: MockExamConfig(track: code.track, questionCount: code.questionCount, timed: true,
                                               timeLimitMinutes: code.timeLimitMinutes, code: text),
                        questions: questions)
    }

    // MARK: Part way through

    /// Puts an exam that was left back together. A question that has gone from
    /// the bank is dropped, and one edited since loses its answer. Nil when
    /// too little is left to be the same exam.
    func resume(_ draft: ExamDraft) -> MockExamPayload? {
        let byID = Dictionary(bank.questions(for: draft.items.map(\.id)).map { ($0.id, $0) },
                              uniquingKeysWith: { first, _ in first })
        var questions: [QuestionData] = []
        var kept: [ExamDraft.Item] = []
        for item in draft.items {
            guard let stored = byID[item.id], let question = stored.presented(order: item.order) else { continue }
            var item = item
            if stored.contentDigest != item.content { item.answer = nil }
            questions.append(question)
            kept.append(item)
        }
        guard !questions.isEmpty, questions.count * 2 >= draft.items.count else { return nil }
        let currentID = draft.items.indices.contains(draft.index) ? draft.items[draft.index].id : nil
        var restored = draft
        restored.items = kept
        restored.index = kept.firstIndex { $0.id == currentID } ?? 0
        let config = MockExamConfig(track: StudyTrack.from(draft.track) ?? .undecided,
                                    questionCount: questions.count, timed: draft.timed,
                                    timeLimitMinutes: draft.timeLimitMinutes,
                                    weakTopicsOnly: draft.weakTopicsOnly,
                                    // A paper with a question missing is no
                                    // longer the one the code names.
                                    code: kept.count == draft.items.count ? draft.code : nil)
        return MockExamPayload(config: config, questions: questions, draft: restored)
    }
}
