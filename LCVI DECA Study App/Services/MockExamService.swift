//
//  MockExamService.swift
//  LCVI DECA Study App
//
//  Full-length exam simulation with flagging, navigation and a detailed
//  breakdown afterwards.
//

import CoreData
import Foundation

enum MockExamPreset: String, CaseIterable, Identifiable {
    case official
    case quick
    case custom

    var id: String { rawValue }

    /// `official` keeps its case name and raw value so nothing stored moves,
    /// but it is never shown as "Official": on a screen wearing DECA's colours
    /// and vocabulary, a preselected control with that word on it reads as an
    /// official DECA exam, which the sample bank is not (§2.5). It is the
    /// length of the real paper, so that is what it says.
    var title: String {
        switch self {
        case .official: return "Full length"
        case .quick:    return "Quick"
        case .custom:   return "Custom"
        }
    }
}

struct MockExamConfig {
    /// What the exam is drawn from. Cross-cluster tracks draw on all six.
    var track: StudyTrack
    var questionCount: Int = 100
    var timed: Bool = true
    var timeLimitMinutes: Int = 70
    var weakTopicsOnly: Bool = false
    /// The code this paper was built from, when it is shared with a friend.
    var code: String? = nil

    mutating func apply(_ preset: MockExamPreset) {
        switch preset {
        case .official:
            questionCount = 100
            timed = true
            timeLimitMinutes = 70
            weakTopicsOnly = false
        case .quick:
            questionCount = 25
            timed = true
            timeLimitMinutes = 30
            weakTopicsOnly = false
        case .custom:
            break
        }
    }
}

// MARK: - 2026-27 regional blueprints

/// District counts from page 39 of the official DECA 2026-27 Guide. Ontario
/// regionals use the district-level 100-question blueprint. Shorter exams use
/// the same proportions, rounded with the largest-remainder method.
enum RegionalExamBlueprint {
    typealias Entry = (area: String, count: Int)

    static func entries(for track: StudyTrack) -> [Entry]? {
        switch track {
        case .businessAdministrationCore:
            return businessAdministrationCore
        case .cluster(.businessManagement):
            return businessManagement
        case .cluster(.entrepreneurship):
            return entrepreneurship
        case .cluster(.finance):
            return finance
        case .cluster(.hospitality):
            return hospitality
        case .cluster(.marketing):
            return marketing
        case .cluster(.personalFinancialLiteracy):
            return personalFinancialLiteracy
        case .ontarioPrepared:
            // Ontario identifies this as its own exam but does not publish an
            // instructional-area table alongside DECA's seven blueprints.
            return nil
        case .undecided:
            // Not an exam anyone writes; balanced across the six instead.
            return nil
        }
    }

    static let businessAdministrationCore: [Entry] = [
        ("Business Law", 1), ("Communications", 15), ("Customer Relations", 5),
        ("Economics", 7), ("Emotional Intelligence", 22), ("Financial Analysis", 16),
        ("Human Resources Management", 1), ("Information Management", 10),
        ("Marketing", 1), ("Operations", 11), ("Professional Development", 11)
    ]

    static let businessManagement: [Entry] = [
        ("Business Law", 5), ("Communications", 7), ("Customer Relations", 2),
        ("Economics", 6), ("Emotional Intelligence", 9), ("Entrepreneurship", 1),
        ("Financial Analysis", 7), ("Human Resources Management", 1),
        ("Information Management", 7), ("Knowledge Management", 6), ("Marketing", 1),
        ("Operations", 21), ("Professional Development", 6), ("Project Management", 6),
        ("Quality Management", 3), ("Risk Management", 4), ("Strategic Management", 8)
    ]

    static let entrepreneurship: [Entry] = [
        ("Business Law", 4), ("Channel Management", 3), ("Communications", 1),
        ("Customer Relations", 1), ("Economics", 3), ("Emotional Intelligence", 6),
        ("Entrepreneurship", 14), ("Financial Analysis", 10),
        ("Human Resources Management", 5), ("Information Management", 4),
        ("Market Planning", 5), ("Marketing", 1), ("Marketing-Information Management", 2),
        ("Operations", 13), ("Pricing", 2), ("Product/Service Management", 4),
        ("Professional Development", 5), ("Promotion", 6), ("Quality Management", 1),
        ("Risk Management", 2), ("Selling", 1), ("Strategic Management", 7)
    ]

    static let finance: [Entry] = [
        ("Business Law", 7), ("Communications", 5), ("Customer Relations", 5),
        ("Economics", 6), ("Emotional Intelligence", 9), ("Entrepreneurship", 1),
        ("Financial Analysis", 24), ("Financial-Information Management", 9),
        ("Human Resources Management", 1), ("Information Management", 6),
        ("Marketing", 1), ("Operations", 6), ("Professional Development", 13),
        ("Risk Management", 6), ("Strategic Management", 1)
    ]

    static let hospitality: [Entry] = [
        ("Business Law", 3), ("Communications", 5), ("Customer Relations", 8),
        ("Economics", 6), ("Emotional Intelligence", 9), ("Entrepreneurship", 1),
        ("Financial Analysis", 8), ("Human Resources Management", 2),
        ("Information Management", 14), ("Market Planning", 1), ("Marketing", 1),
        ("Operations", 13), ("Pricing", 1), ("Product/Service Management", 6),
        ("Professional Development", 8), ("Promotion", 2), ("Quality Management", 1),
        ("Risk Management", 1), ("Selling", 7), ("Strategic Management", 3)
    ]

    static let marketing: [Entry] = [
        ("Business Law", 2), ("Channel Management", 5), ("Communications", 5),
        ("Customer Relations", 2), ("Economics", 6), ("Emotional Intelligence", 9),
        ("Entrepreneurship", 1), ("Financial Analysis", 6),
        ("Human Resources Management", 1), ("Information Management", 5),
        ("Market Planning", 4), ("Marketing", 1),
        ("Marketing-Information Management", 11), ("Operations", 6), ("Pricing", 3),
        ("Product/Service Management", 11), ("Professional Development", 6),
        ("Promotion", 9), ("Selling", 6), ("Strategic Management", 1)
    ]

    static let personalFinancialLiteracy: [Entry] = [
        ("Earning Income", 25), ("Spending", 14), ("Saving", 15),
        ("Investing", 15), ("Managing Credit", 16), ("Managing Risk", 15)
    ]

    static func scaledEntries(for track: StudyTrack, total: Int) -> [Entry]? {
        guard let source = entries(for: track), !source.isEmpty, total > 0 else { return nil }
        let sourceTotal = source.reduce(0) { $0 + $1.count }
        guard sourceTotal > 0 else { return nil }

        var result = source.map { entry -> Entry in
            let scaled = Double(entry.count * total) / Double(sourceTotal)
            return (entry.area, Int(scaled.rounded(.down)))
        }
        var remaining = total - result.reduce(0) { $0 + $1.count }
        let ranked = source.indices.sorted { left, right in
            let leftExact = Double(source[left].count * total) / Double(sourceTotal)
            let rightExact = Double(source[right].count * total) / Double(sourceTotal)
            let leftFraction = leftExact - leftExact.rounded(.down)
            let rightFraction = rightExact - rightExact.rounded(.down)
            return leftFraction == rightFraction ? left < right : leftFraction > rightFraction
        }
        var rank = 0
        while remaining > 0 {
            let index = ranked[rank % ranked.count]
            result[index].count += 1
            remaining -= 1
            rank += 1
        }
        return result.filter { $0.count > 0 }
    }

    /// Each indicator's own area, keyed by code. `SeedIndicators` looks a code
    /// up by walking its whole list, and an exam asks this for every question
    /// in its pool. First entry wins, as it does there.
    private static let rawAreaByCode: [String: String] = Dictionary(
        SeedIndicators.all.map { ($0.code, $0.instructionalArea) },
        uniquingKeysWith: { first, _ in first })

    /// Adapts the app's original indicator labels to DECA's published
    /// instructional-area headings. Exact matches pass through unchanged;
    /// obvious legacy labels are folded into their official parent area.
    static func area(for question: QuestionStub, validAreas: Set<String>) -> String? {
        area(cluster: question.cluster, codes: question.performanceIndicators, validAreas: validAreas)
    }

    static func area(cluster: DECACluster, codes: [String], validAreas: Set<String>) -> String? {
        for code in codes {
            guard let raw = rawAreaByCode[code] else { continue }
            let mapped: String
            switch (cluster, raw) {
            case (.finance, "Accounting"), (.finance, "Financing"):
                mapped = "Financial Analysis"
            case (.finance, "Banking Services"):
                mapped = "Operations"
            case (.hospitality, "Tourism"):
                mapped = "Marketing"
            case (.hospitality, "Lodging"), (.hospitality, "Food Service"),
                 (.hospitality, "Event Management"):
                mapped = "Operations"
            case (.entrepreneurship, "Business Planning"):
                mapped = "Entrepreneurship"
            case (.entrepreneurship, "Financing"):
                mapped = "Financial Analysis"
            case (.entrepreneurship, "Product Development"):
                mapped = "Product/Service Management"
            case (.entrepreneurship, "Growth Management"):
                mapped = "Strategic Management"
            case (.personalFinancialLiteracy, "Credit and Debt"):
                mapped = "Managing Credit"
            case (.personalFinancialLiteracy, "Insuring"):
                mapped = "Managing Risk"
            case (.personalFinancialLiteracy, "Money Management"):
                mapped = code == "PF:014" || code == "PF:015" ? "Managing Risk" : "Spending"
            default:
                mapped = raw
            }
            if validAreas.contains(mapped) { return mapped }
        }
        return nil
    }
}

struct MockTopicAccuracy: Identifiable, Hashable {
    var id: String { name }
    let name: String
    let correct: Int
    let total: Int
    var accuracy: Double { total == 0 ? 0 : Double(correct) / Double(total) }
}

struct MockExamSummary: Identifiable {
    let id: UUID
    let date: Date
    let track: StudyTrack
    let questionCount: Int
    let correctCount: Int
    let durationSeconds: Double
    let timed: Bool

    var incorrectCount: Int { questionCount - correctCount }
    var scorePercent: Double {
        questionCount == 0 ? 0 : Double(correctCount) / Double(questionCount) * 100
    }
}

/// One question's outcome inside a completed attempt.
struct MockQuestionOutcome: Identifiable {
    var id: UUID { question.id }
    let question: QuestionData
    let selectedIndex: Int      // -1 = unanswered
    let flagged: Bool
    var isCorrect: Bool { selectedIndex == question.correctIndex }
}

@MainActor
final class MockExamService {
    private let ctx: NSManagedObjectContext
    private let names = AppModel.entityNames
    let bank: QuestionBankService
    private let indicators: PerformanceIndicatorService
    private let sessions: PracticeSessionService

    init(context: NSManagedObjectContext,
         bank: QuestionBankService,
         indicators: PerformanceIndicatorService,
         sessions: PracticeSessionService) {
        self.ctx = context
        self.bank = bank
        self.indicators = indicators
        self.sessions = sessions
    }

    // MARK: - Building

    func buildExam(_ config: MockExamConfig) -> [QuestionData] {
        // Chosen on stubs and read in full only for the questions that make
        // the paper. A combined track's pool is the whole bank, and this ran
        // synchronously on the Start tap.
        var fullPool = bank.questionStubs(in: config.track.selectionCluster)
        if fullPool.isEmpty { fullPool = bank.questionStubs() }
        guard !fullPool.isEmpty else { return [] }

        let target = min(max(1, config.questionCount), fullPool.count)
        var preferredPool = fullPool

        if config.weakTopicsOnly {
            let weak = indicators.weakIndicatorCodes(cluster: config.track.selectionCluster)
            // Nothing practised yet means nothing weak, and the exam is drawn
            // from the whole track as it would be with the switch off.
            if !weak.isEmpty {
                let filtered = fullPool.filter { !Set($0.performanceIndicators).isDisjoint(with: weak) }
                if filtered.count >= min(5, target) { preferredPool = filtered }
            }
        }

        let chosen = select(config.track, target: target, from: fullPool, preferring: preferredPool) { $0.shuffled() }

        // The selected set follows the blueprint; these two shuffles only set
        // question order and each question's presented choice order.
        return bank.questions(for: chosen.map(\.id)).shuffled().presented()
    }

    /// Chooses a paper. `order` decides which questions come first: at random
    /// for an ordinary exam, by the code's seed for a shared one.
    func select(_ track: StudyTrack, target: Int, from fullPool: [QuestionStub], preferring preferredPool: [QuestionStub],
                order: ([QuestionStub]) -> [QuestionStub]) -> [QuestionStub] {
        let preferred = order(preferredPool)
        let fallback = order(fullPool)
        if let quotas = RegionalExamBlueprint.scaledEntries(for: track, total: target) {
            return blueprintSelection(quotas: quotas, preferred: preferred, fallback: fallback, target: target)
        }
        return balancedClusterSelection(preferred: preferred, fallback: fallback, target: target)
    }

    func blueprintNote(for track: StudyTrack) -> String {
        if RegionalExamBlueprint.entries(for: track) != nil {
            return "Follows the instructional-area weights in DECA's published 2026-27 exam blueprint. If your bank is short in one area, Glass fills the remaining places from the same exam track."
        }
        if track == .undecided {
            return "You haven't chosen a cluster yet, so Glass balances this exam across all six clusters."
        }
        return "Ontario has not published instructional-area weights for its prepared-events exam. Glass balances this track across all six study areas."
    }

    private func blueprintSelection(quotas: [RegionalExamBlueprint.Entry],
                                    preferred: [QuestionStub],
                                    fallback: [QuestionStub],
                                    target: Int) -> [QuestionStub] {
        let validAreas = Set(quotas.map(\.area))
        var selected: [QuestionStub] = []
        var selectedIDs = Set<UUID>()
        var usedFacts = Set<String>()

        // Each question's area, worked out once and grouped. It was worked out
        // inside both filters of every quota and again for every candidate,
        // which over the combined exam's 7,500 questions was hundreds of
        // thousands of lookups on the Start tap. Grouping keeps each list in
        // its shuffled order, so the same questions win as before.
        var areaByID: [UUID: String] = [:]
        for question in fallback {
            if let area = RegionalExamBlueprint.area(for: question, validAreas: validAreas) {
                areaByID[question.id] = area
            }
        }
        func byArea(_ questions: [QuestionStub]) -> [String: [QuestionStub]] {
            var groups: [String: [QuestionStub]] = [:]
            for question in questions {
                guard let area = areaByID[question.id] else { continue }
                groups[area, default: []].append(question)
            }
            return groups
        }
        let preferredByArea = byArea(preferred)
        let fallbackByArea = byArea(fallback)

        for quota in quotas {
            let preferredMatches = (preferredByArea[quota.area] ?? []).filter { !selectedIDs.contains($0.id) }
            let fullMatches = (fallbackByArea[quota.area] ?? []).filter { !selectedIDs.contains($0.id) }
            // Every question a quota takes is in its own area, and no two
            // quotas share an area, so a count of this quota's takes is the
            // count of `selected` in this area that the old filter re-ran.
            var taken = 0
            for question in (preferredMatches + fullMatches) where selected.count < target {
                guard taken < quota.count else { break }
                // One wording per fact. An area short of distinct facts is
                // short, and the backfill below fills it as it fills any
                // other shortfall.
                if let fact = question.factKey, usedFacts.contains(fact) { continue }
                guard selectedIDs.insert(question.id).inserted else { continue }
                if let fact = question.factKey { usedFacts.insert(fact) }
                selected.append(question)
                taken += 1
            }
        }

        appendBackfill(from: preferred + fallback,
                       to: &selected,
                       selectedIDs: &selectedIDs,
                       usedFacts: &usedFacts,
                       target: target)
        return Array(selected.prefix(target))
    }

    private func balancedClusterSelection(preferred: [QuestionStub],
                                          fallback: [QuestionStub],
                                          target: Int) -> [QuestionStub] {
        let clusters = DECACluster.allCases
        let base = target / clusters.count
        let remainder = target % clusters.count
        var selected: [QuestionStub] = []
        var selectedIDs = Set<UUID>()
        var usedFacts = Set<String>()

        for (index, cluster) in clusters.enumerated() {
            let quota = base + (index < remainder ? 1 : 0)
            let candidates = preferred.filter { $0.cluster == cluster }
                + fallback.filter { $0.cluster == cluster }
            var taken = 0
            for question in candidates where taken < quota {
                if let fact = question.factKey, usedFacts.contains(fact) { continue }
                guard selectedIDs.insert(question.id).inserted else { continue }
                if let fact = question.factKey { usedFacts.insert(fact) }
                selected.append(question)
                taken += 1
            }
        }

        appendBackfill(from: preferred + fallback,
                       to: &selected,
                       selectedIDs: &selectedIDs,
                       usedFacts: &usedFacts,
                       target: target)
        return Array(selected.prefix(target))
    }

    /// Fills the paper to `target` from `candidates`, in their order. The first
    /// pass takes one wording per fact; the generated bank words each fact 25
    /// ways, and without this about 28 of a 100-question paper re-asked a fact
    /// already on it. A second pass takes the other wordings only if the first
    /// could not fill the paper, because a short exam is worse than a repeat.
    private func appendBackfill(from candidates: [QuestionStub],
                                to selected: inout [QuestionStub],
                                selectedIDs: inout Set<UUID>,
                                usedFacts: inout Set<String>,
                                target: Int) {
        for oneWordingPerFact in [true, false] {
            for question in candidates {
                guard selected.count < target else { return }
                if selectedIDs.contains(question.id) { continue }
                if oneWordingPerFact, let fact = question.factKey, usedFacts.contains(fact) { continue }
                selectedIDs.insert(question.id)
                if let fact = question.factKey { usedFacts.insert(fact) }
                selected.append(question)
            }
        }
    }

    var maxQuestions: Int { max(5, bank.questionCount()) }

    // MARK: - Saving an attempt

    @discardableResult
    func saveAttempt(config: MockExamConfig,
                     questions: [QuestionData],
                     selections: [UUID: Int],
                     flags: Set<UUID>,
                     elapsedSeconds: Double) -> UUID {
        let attemptID = UUID()
        let attempt = ctx.insert(CDMockAttempt.self, entity: names.mockAttempt)
        attempt.id = attemptID
        attempt.date = Date()
        attempt.cluster = config.track.storageID
        attempt.questionCount = Int32(questions.count)
        attempt.durationSeconds = elapsedSeconds
        attempt.timed = config.timed
        attempt.timeLimitSeconds = Double(config.timeLimitMinutes * 60)
        attempt.weakTopicsOnly = config.weakTopicsOnly

        var correct = 0
        for (index, presented) in questions.enumerated() {
            // `questions` are the shuffled copies the exam displayed and
            // `selections` are keyed to those slots. The attempt is stored in
            // the bank's ordering so the review screen, which re-fetches from
            // the bank, highlights the choice the student actually picked.
            // An unanswered question's -1 falls straight through.
            let question = presented.canonical()
            let selected = presented.canonicalIndex(for: selections[presented.id] ?? -1)
            let isCorrect = selected == question.correctIndex
            if isCorrect { correct += 1 }

            let result = ctx.insert(CDMockResult.self, entity: names.mockResult)
            result.id = UUID()
            result.attemptID = attemptID
            result.questionID = question.id
            result.selectedIndex = Int32(selected)
            result.correctIndex = Int32(question.correctIndex)
            result.isCorrect = isCorrect
            result.flagged = flags.contains(question.id)
            result.order = Int32(index)
        }
        attempt.correctCount = Int32(correct)
        try? ctx.save()
        return attemptID
    }

    // MARK: - Queries

    func attempt(id: UUID) -> CDMockAttempt? {
        ctx.fetchAll(CDMockAttempt.self, entity: names.mockAttempt,
                     predicate: NSPredicate(format: "id == %@", id as CVarArg),
                     limit: 1).first
    }

    func summaries(limit: Int? = nil) -> [MockExamSummary] {
        let rows = ctx.fetchAll(CDMockAttempt.self, entity: names.mockAttempt,
                                sort: [NSSortDescriptor(key: "date", ascending: false)],
                                limit: limit)
        return rows.compactMap { row in
            guard let id = row.id else { return nil }
            return MockExamSummary(
                id: id,
                date: row.date ?? Date(),
                track: row.trackValue,
                questionCount: Int(row.questionCount),
                correctCount: Int(row.correctCount),
                durationSeconds: row.durationSeconds,
                timed: row.timed
            )
        }
    }

    func attemptCount() -> Int { ctx.count(entity: names.mockAttempt) }

    func bestScorePercent() -> Double {
        summaries().map(\.scorePercent).max() ?? 0
    }

    /// Score of the previous attempt on the same track, for improvement checks.
    func previousScore(track: StudyTrack, before id: UUID) -> Double? {
        let all = summaries().filter { $0.track == track }
        guard let index = all.firstIndex(where: { $0.id == id }), index + 1 < all.count else { return nil }
        return all[index + 1].scorePercent
    }

    func outcomes(for attemptID: UUID) -> [MockQuestionOutcome] {
        let results = ctx.fetchAll(CDMockResult.self, entity: names.mockResult,
                                   predicate: NSPredicate(format: "attemptID == %@", attemptID as CVarArg),
                                   sort: [NSSortDescriptor(key: "order", ascending: true)])
        let ids = results.compactMap { $0.questionID }
        let questions = Dictionary(bank.questions(for: ids).map { ($0.id, $0) },
                                   uniquingKeysWith: { first, _ in first })
        return results.compactMap { result in
            guard let qid = result.questionID, let question = questions[qid] else { return nil }
            return MockQuestionOutcome(question: question,
                                       selectedIndex: Int(result.selectedIndex),
                                       flagged: result.flagged)
        }
    }

    func topicAccuracy(for outcomes: [MockQuestionOutcome]) -> [MockTopicAccuracy] {
        var totals: [String: (correct: Int, total: Int)] = [:]
        for outcome in outcomes {
            for tag in outcome.question.tags {
                var entry = totals[tag] ?? (0, 0)
                entry.total += 1
                if outcome.isCorrect { entry.correct += 1 }
                totals[tag] = entry
            }
        }
        return totals.map { MockTopicAccuracy(name: $0.key, correct: $0.value.correct, total: $0.value.total) }
            .sorted { $0.accuracy < $1.accuracy }
    }

    func indicatorAccuracy(for outcomes: [MockQuestionOutcome]) -> [MockTopicAccuracy] {
        var totals: [String: (correct: Int, total: Int)] = [:]
        for outcome in outcomes {
            for code in outcome.question.performanceIndicators {
                var entry = totals[code] ?? (0, 0)
                entry.total += 1
                if outcome.isCorrect { entry.correct += 1 }
                totals[code] = entry
            }
        }
        return totals.map { MockTopicAccuracy(name: $0.key, correct: $0.value.correct, total: $0.value.total) }
            .sorted { $0.accuracy < $1.accuracy }
    }

    /// A short, concrete study plan derived from the attempt.
    func suggestedPlan(for outcomes: [MockQuestionOutcome], track: StudyTrack) -> [String] {
        var plan: [String] = []
        let missed = outcomes.filter { !$0.isCorrect }
        guard !missed.isEmpty else {
            return ["Strong result. Keep your daily practice routine, then try a timed exam."]
        }

        let weakTopics = topicAccuracy(for: outcomes).filter { $0.accuracy < 0.7 && $0.total >= 2 }
        if let first = weakTopics.first {
            plan.append("Run a topic session on \(first.name). You scored \(Int(first.accuracy * 100))% in that topic.")
        }
        if weakTopics.count > 1 {
            plan.append("Review \(weakTopics.dropFirst().prefix(2).map(\.name).joined(separator: " and ")) next.")
        }

        let weakIndicators = indicatorAccuracy(for: outcomes).filter { $0.accuracy < 0.7 }
        if let code = weakIndicators.first?.name {
            let text = SeedIndicators.text(forCode: code) ?? code
            plan.append("Practise the indicator \(code): \(text).")
        }

        plan.append("Retry the \(missed.count) missed question\(missed.count == 1 ? "" : "s") in your Mistake Notebook.")
        plan.append("Finish with a short Exam Cram session in \(track.shortName) before your next full exam.")
        return plan
    }

    func deleteAllAttempts() {
        for row in ctx.fetchAll(CDMockAttempt.self, entity: names.mockAttempt) { ctx.delete(row) }
        for row in ctx.fetchAll(CDMockResult.self, entity: names.mockResult) { ctx.delete(row) }
        try? ctx.save()
    }
}
