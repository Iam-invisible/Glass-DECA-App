//
//  PracticeSessionService.swift
//  LCVI DECA Study App
//
//  Builds targeted practice sessions and persists the results.
//  A daily session is never purely random: it blends due review, unresolved
//  mistakes, weak performance indicators and fresh questions.
//

import CoreData
import Foundation

struct SessionOptions {
    var mode: PracticeMode = .custom
    var cluster: DECACluster? = nil
    var count: Int = 10
    var difficulties: Set<Difficulty> = Set(Difficulty.allCases)
    var tags: Set<String> = []
    var indicators: Set<String> = []
    var includeMissed: Bool = true
    var includeNew: Bool = true
    var includeDue: Bool = true
    /// The exam to weigh new questions by. Nil deals them evenly.
    var track: StudyTrack? = nil
    /// Only questions from one area of an exam.
    var area: ExamArea? = nil

    /// `cluster` is optional for the same reason the stored property is: nil
    /// draws on every cluster, which is what a combined-exam student needs.
    static func daily(cluster: DECACluster?, count: Int, track: StudyTrack? = nil) -> SessionOptions {
        SessionOptions(mode: .daily, cluster: cluster, count: count, track: track)
    }
}

/// A built session ready to run.
struct BuiltSession {
    var mode: PracticeMode
    var cluster: DECACluster?
    var questions: [QuestionData]
    /// Human-readable description of how the session was assembled.
    var composition: [String]
}

@MainActor
final class PracticeSessionService {
    // Read by the exam-area figures in `ExamAreas.swift` as well.
    let ctx: NSManagedObjectContext
    let names = AppModel.entityNames
    let bank: QuestionBankService
    private let sr: SpacedRepetitionService
    private let mistakes: MistakeNotebookService
    private let indicators: PerformanceIndicatorService

    init(context: NSManagedObjectContext,
         bank: QuestionBankService,
         sr: SpacedRepetitionService,
         mistakes: MistakeNotebookService,
         indicators: PerformanceIndicatorService) {
        self.ctx = context
        self.bank = bank
        self.sr = sr
        self.mistakes = mistakes
        self.indicators = indicators
    }

    // MARK: - Recency

    /// How long a question stays out of the running after it has been answered.
    ///
    /// **Not a number picked for feel — it is the scheduler's own.**
    /// `SpacedRepetitionService` puts a wrong answer's `nextReviewAt` 15 minutes
    /// out, which is what "wrong answers come back the same study day" means in
    /// practice. The daily mix then overrode that: it pulled a quarter of every
    /// session straight from the Mistake Notebook, which is sorted **most
    /// recently missed first** and has no clock in it at all. So the questions a
    /// student had just got wrong were the *first* ones the next session served,
    /// which is what pressing Practise twice looked like.
    ///
    /// Matching the window means one rule decides when something returns, and
    /// the two halves agree by construction: a wrong answer becomes due at the
    /// same moment it stops resting.
    private static let reuseCooldown: TimeInterval = 15 * 60

    /// Questions answered so recently that serving them again would be the same
    /// session twice.
    private func restingIDs(_ records: [UUID: CDSRRecord], now: Date = Date()) -> Set<UUID> {
        var out: Set<UUID> = []
        for (id, record) in records {
            guard let last = record.lastAnsweredAt else { continue }
            if now.timeIntervalSince(last) < Self.reuseCooldown { out.insert(id) }
        }
        return out
    }

    // MARK: - Building

    func build(_ options: SessionOptions) -> BuiltSession {
        switch options.mode {
        case .daily:     return buildDaily(options)
        case .examCram:  return buildExamCram(options)
        case .reviewDue: return buildFromIDs(sr.dueQuestionIDs(), options, label: "Due for review")
        case .mistakes:  return buildFromIDs(mistakes.openQuestionIDs(cluster: options.cluster),
                                             options, label: "From your Mistake Notebook")
        case .bookmarked:
            let ids = bank.bookmarkedQuestions(cluster: options.cluster).map(\.id)
            return buildFromIDs(ids, options, label: "bookmarked")
        default:         return buildCustom(options)
        }
    }

    /// The signature "intelligent" daily mix.
    private func buildDaily(_ options: SessionOptions) -> BuiltSession {
        let pool = filteredPool(options)
        guard !pool.isEmpty else {
            return BuiltSession(mode: .daily, cluster: options.cluster, questions: [], composition: [])
        }

        let target = max(1, options.count)
        let factByID = Dictionary(pool.map { ($0.id, $0.factKey) }, uniquingKeysWith: { first, _ in first })
        let records = sr.recordsByQuestion()
        let resting = restingIDs(records)

        var picked: [UUID] = []
        var used = Set<UUID>()
        var usedFacts = Set<String>()
        var composition: [String] = []

        func take(_ ids: [UUID], limit: Int, label: String,
                  honourCooldown: Bool = true, oneWordingPerFact: Bool = true) {
            guard limit > 0 else { return }
            var added = 0
            for id in ids {
                guard added < limit, picked.count < target else { break }
                // `continue`, not `break`. This was a `break`, so **one id
                // outside this session's pool ended the whole step** — and
                // `dueQuestionIDs()` is not cluster-filtered, so on any
                // cluster-bound session the review step usually died at its
                // first out-of-cluster id and its share fell through to the
                // mistake step below. That is the other half of why a session
                // came back looking like the one before it.
                guard !used.contains(id), let factKey = factByID[id] else { continue }
                if honourCooldown && resting.contains(id) { continue }
                // A generated fact is worded 25 ways, and the explanation
                // shown after the first wording answers the rest. Skipped
                // here, not dropped: the final steps take it if nothing else
                // can fill the session.
                if oneWordingPerFact, let key = factKey, usedFacts.contains(key) { continue }
                picked.append(id)
                used.insert(id)
                if let key = factKey { usedFacts.insert(key) }
                added += 1
            }
            if added > 0 { composition.append("\(added) \(label)") }
        }

        /// Whatever is left, least recently practised first. Never-answered
        /// questions sort first because `.distantPast` is older than any date.
        func leastRecent(includingResting: Bool) -> [UUID] {
            pool
                .filter { !used.contains($0.id) && (includingResting || !resting.contains($0.id)) }
                .sorted {
                    (records[$0.id]?.lastAnsweredAt ?? .distantPast)
                        < (records[$1.id]?.lastAnsweredAt ?? .distantPast)
                }
                .map(\.id)
        }

        // 1. Questions that are due for spaced review.
        take(sr.dueQuestionIDs(), limit: Int(ceil(Double(target) * 0.40)), label: "due for review")

        // 2. Questions still open in the Mistake Notebook, **oldest missed
        //    first**. `openQuestionIDs` is sorted most-recently-missed first,
        //    which is right for the notebook's own session — "show me what I
        //    just got wrong" — and wrong here, where it front-loads today's
        //    errors every time and the rest of the notebook never comes round.
        take(mistakes.openQuestionIDs(cluster: options.cluster).reversed(),
             limit: Int(ceil(Double(target) * 0.25)), label: "previously missed")

        // 3. Questions tied to weak performance indicators.
        let weakCodes = indicators.weakIndicatorCodes(cluster: options.cluster)
        if !weakCodes.isEmpty {
            let weakIDs = pool
                .filter { !$0.performanceIndicators.filter(weakCodes.contains).isEmpty }
                .map(\.id)
            take(weakIDs.shuffled(), limit: Int(ceil(Double(target) * 0.20)),
                 label: "on weak indicators")
        }

        // 4. Fresh questions the student has never seen, more of them from the
        //    areas that cost the most marks on their exam.
        let unseen = Set(sr.unseenQuestionIDs(from: pool.map(\.id)))
        take(orderedByNeed(pool.filter { unseen.contains($0.id) }, track: options.track),
             limit: target, label: "new")

        // 5. Backfill with the questions left alone longest.
        if picked.count < target {
            take(leastRecent(includingResting: false),
                 limit: target - picked.count, label: "for reinforcement")
        }

        // 6. Only when the bank cannot fill a session any other way — a narrow
        //    filter, a thin cluster, or a student running sessions back to
        //    back. **A short session is worse than a repeat**, so the cooldown
        //    gives way rather than the count; ordering by least-recent means the
        //    repeat is the one seen longest ago, not the one just finished.
        if picked.count < target {
            take(leastRecent(includingResting: true),
                 limit: target - picked.count,
                 label: "seen recently", honourCooldown: false)
        }

        // 7. Last, and for the same reason: a second wording of a fact already
        //    in this session. Only a thin pool gets here, since the smallest
        //    cluster holds hundreds of distinct facts.
        if picked.count < target {
            take(leastRecent(includingResting: false),
                 limit: target - picked.count,
                 label: "for reinforcement", oneWordingPerFact: false)
        }
        if picked.count < target {
            take(leastRecent(includingResting: true),
                 limit: target - picked.count,
                 label: "seen recently", honourCooldown: false, oneWordingPerFact: false)
        }

        // Interleave so the session doesn't front-load every hard review item.
        return BuiltSession(mode: .daily,
                            cluster: options.cluster,
                            questions: interleave(bank.questions(for: picked)),
                            composition: composition)
    }

    /// Exam Cram prioritises whatever is weakest, hardest and most overdue.
    private func buildExamCram(_ options: SessionOptions) -> BuiltSession {
        let pool = filteredPool(options)
        guard !pool.isEmpty else {
            return BuiltSession(mode: .examCram, cluster: options.cluster, questions: [], composition: [])
        }

        let dueSet = Set(sr.dueQuestionIDs())
        let missedSet = Set(mistakes.openQuestionIDs(cluster: options.cluster))
        let weakCodes = indicators.weakIndicatorCodes(cluster: options.cluster)
        let records = sr.recordsByQuestion()
        let resting = restingIDs(records)

        func priority(_ q: QuestionStub) -> Double {
            var score = 0.0
            // Expressed as a penalty rather than a filter, because cram ranks
            // rather than selects and must never come up short. -6 is chosen
            // against the +5 below it: a question answered minutes ago sinks
            // beneath anything still worth asking, without being removed.
            if resting.contains(q.id) { score -= 6 }
            if missedSet.contains(q.id) { score += 5 }
            if dueSet.contains(q.id) { score += 4 }
            // Checked first so a student with nothing weak yet does not pay to
            // decode every question's indicators for a bonus none can earn.
            if !weakCodes.isEmpty && !q.performanceIndicators.filter(weakCodes.contains).isEmpty { score += 3 }
            if let record = records[q.id] {
                score += (1 - record.accuracy) * 3
                score -= Double(record.masteryLevel) * 0.8
            } else {
                score += 1.5   // unseen material is high-yield before a competition
            }
            score += Double(q.difficulty.rawValue) * 0.4
            return score
        }

        let ranked = onePerFact(pool
                                    .map { ($0, priority($0)) }
                                    .sorted { $0.1 > $1.1 }
                                    .map(\.0),
                                count: max(1, options.count))

        var composition: [String] = []
        let missedCount = ranked.filter { missedSet.contains($0.id) }.count
        let dueCount = ranked.filter { dueSet.contains($0.id) }.count
        if missedCount > 0 { composition.append("\(missedCount) previously missed") }
        if dueCount > 0 { composition.append("\(dueCount) due for review") }
        composition.append("prioritised by weakest topics")

        return BuiltSession(mode: .examCram,
                            cluster: options.cluster,
                            questions: bank.questions(for: ranked.map(\.id)),
                            composition: composition)
    }

    private func buildCustom(_ options: SessionOptions) -> BuiltSession {
        var pool = filteredPool(options)

        let dueSet = Set(sr.dueQuestionIDs())
        let missedSet = Set(mistakes.openQuestionIDs(cluster: options.cluster))
        let seenIDs = Set(sr.recordsByQuestion().keys)

        // Narrowing the sources filters the pool. Turning every source off is
        // read as "no preference" rather than "no questions".
        let anySourceOn = options.includeDue || options.includeMissed || options.includeNew
        let allSourcesOn = options.includeDue && options.includeMissed && options.includeNew
        if anySourceOn && !allSourcesOn {
            let narrowed = pool.filter { q in
                (options.includeDue && dueSet.contains(q.id))
                    || (options.includeMissed && missedSet.contains(q.id))
                    || (options.includeNew && !seenIDs.contains(q.id))
            }
            if !narrowed.isEmpty { pool = narrowed }
        }

        // Prefer what the student has not just answered, without ever refusing
        // to fill the session: a run narrowed to "previously missed" may have
        // nothing else to offer, and that is the student's own choice.
        let resting = restingIDs(sr.recordsByQuestion())
        let rested = pool.filter { !resting.contains($0.id) }
        let source = rested.count >= max(1, options.count) ? rested : pool

        // One wording per fact first. An indicator drill is where this bites:
        // some indicators are mostly one generated family, so a plain shuffle
        // asked the same few facts three or four times in twelve questions.
        let chosen = onePerFact(source.shuffled(), count: max(1, options.count))
        let questions = bank.questions(for: chosen.map(\.id))
        return BuiltSession(mode: options.mode,
                            cluster: options.cluster,
                            questions: questions,
                            composition: ["\(questions.count) questions"])
    }

    private func buildFromIDs(_ ids: [UUID], _ options: SessionOptions, label: String) -> BuiltSession {
        var questions = bank.questions(for: ids)
        if let cluster = options.cluster, options.mode == .reviewDue || options.mode == .mistakes {
            let filtered = questions.filter { $0.cluster == cluster }
            // Never leave the student with an empty screen just because of the
            // cluster filter; fall back to every item currently due.
            if !filtered.isEmpty { questions = filtered }
        }
        questions = Array(questions.prefix(max(1, options.count)))
        return BuiltSession(mode: options.mode,
                            cluster: options.cluster,
                            questions: questions,
                            composition: questions.isEmpty ? [] : ["\(questions.count) \(label)"])
    }

    #if DEBUG
    /// Uses the same targeted builder as review and bookmarked sessions.
    func buildPreviewQuestion(key: String) -> BuiltSession {
        buildFromIDs([UUID.stable("question-\(key)")],
                     SessionOptions(mode: .custom, count: 1),
                     label: "for preview")
    }
    #endif

    /// Applies cluster / difficulty / tag / indicator filters.
    ///
    /// Stubs, not questions: every builder above ranks or picks on these few
    /// columns and reads only its 10 to 20 winners in full. A combined track
    /// has no cluster to narrow by, so this used to materialise all 7,500
    /// questions on every Practise tap, and every cluster track paid 1,250.
    private func filteredPool(_ options: SessionOptions) -> [QuestionStub] {
        if let area = options.area { return areaPool(area) }
        var pool = bank.questionStubs(in: options.cluster)
        if pool.isEmpty && options.cluster != nil {
            pool = bank.questionStubs()   // graceful fallback for a thin bank
        }
        if options.difficulties.count != Difficulty.allCases.count {
            pool = pool.filter { options.difficulties.contains($0.difficulty) }
        }
        if !options.tags.isEmpty {
            pool = pool.filter { !Set($0.tags).isDisjoint(with: options.tags) }
        }
        if !options.indicators.isEmpty {
            pool = pool.filter { !Set($0.performanceIndicators).isDisjoint(with: options.indicators) }
        }
        return pool
    }

    /// The first `count` of `ordered`, taking one question per fact while the
    /// list has one to give, then the other wordings in their original order.
    /// A short session is worse than a repeat, so the repeats are the fallback
    /// rather than a filter.
    private func onePerFact(_ ordered: [QuestionStub], count: Int) -> [QuestionStub] {
        var chosen: [QuestionStub] = []
        var repeats: [QuestionStub] = []
        var facts = Set<String>()
        for question in ordered {
            guard chosen.count < count else { break }
            if let fact = question.factKey, !facts.insert(fact).inserted {
                repeats.append(question)
                continue
            }
            chosen.append(question)
        }
        if chosen.count < count {
            chosen += repeats.prefix(count - chosen.count)
        }
        return chosen
    }

    /// Light shuffle that keeps a mix of sources spread through the session.
    private func interleave(_ questions: [QuestionData]) -> [QuestionData] {
        guard questions.count > 3 else { return questions }
        var result = questions
        // Rotate every other item to break up long runs from the same source.
        let half = result.count / 2
        var interleaved: [QuestionData] = []
        for i in 0..<half {
            interleaved.append(result[i])
            interleaved.append(result[half + i])
        }
        if result.count % 2 == 1, let last = result.last {
            interleaved.append(last)
        }
        result = interleaved
        return result
    }

    // MARK: - Persisting

    @discardableResult
    func createSession(mode: PracticeMode, cluster: DECACluster?) -> UUID {
        let id = UUID()
        let row = ctx.insert(CDPracticeSession.self, entity: names.practiceSession)
        row.id = id
        row.mode = mode.rawValue
        row.cluster = cluster?.rawValue
        row.startedAt = Date()
        try? ctx.save()
        return id
    }

    func recordAnswer(sessionID: UUID,
                      question: QuestionData,
                      selectedIndex: Int,
                      isCorrect: Bool,
                      seconds: Double) {
        let row = ctx.insert(CDPracticeAnswer.self, entity: names.practiceAnswer)
        row.id = UUID()
        row.sessionID = sessionID
        row.questionID = question.id
        row.selectedIndex = Int32(selectedIndex)
        row.isCorrect = isCorrect
        row.answeredAt = Date()
        row.secondsSpent = seconds
        row.cluster = question.cluster.rawValue
        row.indicators = ListCodec.encode(question.performanceIndicators)
        row.tags = ListCodec.encode(question.tags)
        try? ctx.save()
    }

    func finishSession(sessionID: UUID, questionCount: Int, correctCount: Int, seconds: Double) {
        guard let row = ctx.fetchAll(CDPracticeSession.self, entity: names.practiceSession,
                                     predicate: NSPredicate(format: "id == %@", sessionID as CVarArg),
                                     limit: 1).first else { return }
        row.endedAt = Date()
        row.questionCount = Int32(questionCount)
        row.correctCount = Int32(correctCount)
        row.durationSeconds = seconds
        try? ctx.save()
    }

    // MARK: - Stats

    func completedSessionCount(mode: PracticeMode? = nil) -> Int {
        var predicates = [NSPredicate(format: "endedAt != nil")]
        if let mode { predicates.append(NSPredicate(format: "mode == %@", mode.rawValue)) }
        return ctx.count(entity: names.practiceSession,
                         predicate: NSCompoundPredicate(andPredicateWithSubpredicates: predicates))
    }

    func answers(cluster: DECACluster? = nil) -> [CDPracticeAnswer] {
        let predicate = cluster.map { NSPredicate(format: "cluster == %@", $0.rawValue) }
        return ctx.fetchAll(CDPracticeAnswer.self, entity: names.practiceAnswer, predicate: predicate)
    }

    /// Each answer's cluster, tags and mark, read as columns. Progress asks for
    /// both breakdowns below on every appear, and a year of study is thousands
    /// of answers that do not need to become managed objects to be counted.
    /// Reads the saved store (§8.46); `recordAnswer` saves as it writes.
    private func answerMarks(cluster: DECACluster?) -> [(cluster: String?, tags: String?, isCorrect: Bool)] {
        let request = NSFetchRequest<NSDictionary>(entityName: names.practiceAnswer)
        request.resultType = .dictionaryResultType
        request.propertiesToFetch = ["cluster", "tags", "isCorrect"]
        request.predicate = cluster.map { NSPredicate(format: "cluster == %@", $0.rawValue) }
        guard let rows = try? ctx.fetch(request) else { return [] }
        return rows.map { row in
            (cluster: row["cluster"] as? String,
             tags: row["tags"] as? String,
             isCorrect: (row["isCorrect"] as? Bool) ?? false)
        }
    }

    /// Accuracy grouped by tag, for the Progress dashboard.
    func accuracyByTag(cluster: DECACluster?) -> [(tag: String, correct: Int, total: Int)] {
        var totals: [String: (correct: Int, total: Int)] = [:]
        for answer in answerMarks(cluster: cluster) {
            for tag in ListCodec.decode(answer.tags) {
                var entry = totals[tag] ?? (0, 0)
                entry.total += 1
                if answer.isCorrect { entry.correct += 1 }
                totals[tag] = entry
            }
        }
        return totals
            .map { (tag: $0.key, correct: $0.value.correct, total: $0.value.total) }
            .sorted { $0.total > $1.total }
    }

    func accuracyByCluster() -> [DECACluster: (correct: Int, total: Int)] {
        var totals: [DECACluster: (correct: Int, total: Int)] = [:]
        for answer in answerMarks(cluster: nil) {
            guard let cluster = DECACluster.from(answer.cluster) else { continue }
            var entry = totals[cluster] ?? (0, 0)
            entry.total += 1
            if answer.isCorrect { entry.correct += 1 }
            totals[cluster] = entry
        }
        return totals
    }

    func totalAnswered() -> Int { ctx.count(entity: names.practiceAnswer) }
}
