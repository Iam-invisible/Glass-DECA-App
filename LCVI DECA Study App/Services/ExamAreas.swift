//
//  ExamAreas.swift
//  LCVI DECA Study App
//
//  Where a student's exam marks go: how many questions each area has on their
//  exam, beside how they have been answering it lately.
//
//  This ranks areas. It never adds them up into a predicted score, because
//  nothing here has been checked against a real one.
//

import CoreData
import Foundation

/// One area of one exam.
struct ExamArea: Hashable {
    let track: StudyTrack
    /// DECA's heading for it, or a cluster's name where there is no blueprint.
    let name: String
}

struct ExamAreaStat: Identifiable, Hashable {
    let area: ExamArea
    /// Questions out of 100 on the exam. Nil where DECA Ontario has not
    /// published a blueprint.
    let weight: Int?
    /// Of the student's latest answers in this area.
    let correct: Int
    let total: Int

    /// The latest answers counted, so an area they have fixed stops counting
    /// against them.
    static let recent = 30
    /// Fewer than this says nothing yet.
    static let enough = 5

    var id: String { area.name }
    var isJudged: Bool { total >= Self.enough }
    var accuracy: Double { total == 0 ? 0 : Double(correct) / Double(total) }

    /// What ranks one area above another: its size on the exam times the share
    /// answered wrong. The wrong share is drawn toward a half while there are
    /// few answers, so an area nobody has tried still counts for something.
    var need: Double {
        Double(weight ?? 1) * (1 - Double(correct + 1) / Double(total + 2))
    }
}

extension PracticeSessionService {

    /// Every area of the exam, the one costing the most first.
    func examAreas(track: StudyTrack) -> [ExamAreaStat] {
        let entries = RegionalExamBlueprint.entries(for: track)
        let names = Set(entries?.map(\.area) ?? DECACluster.allCases.map(\.displayName))

        var tallies: [String: (correct: Int, total: Int)] = [:]
        for answer in latestAnswers() {
            let name = entries == nil
                ? answer.cluster.displayName
                : RegionalExamBlueprint.area(cluster: answer.cluster, codes: answer.codes, validAreas: names)
            guard let name else { continue }
            var tally = tallies[name] ?? (0, 0)
            guard tally.total < ExamAreaStat.recent else { continue }
            tally.total += 1
            if answer.isCorrect { tally.correct += 1 }
            tallies[name] = tally
        }

        let areas: [(name: String, weight: Int?)] = entries?.map { ($0.area, $0.count) }
            ?? DECACluster.allCases.map { ($0.displayName, nil) }
        return areas
            .map { item in
                let tally = tallies[item.name] ?? (0, 0)
                return ExamAreaStat(area: ExamArea(track: track, name: item.name), weight: item.weight,
                                    correct: tally.correct, total: tally.total)
            }
            .sorted { ($0.need, $1.id) > ($1.need, $0.id) }
    }

    private struct Answer {
        let date: Date
        let cluster: DECACluster
        let codes: [String]
        let isCorrect: Bool
    }

    /// Practice and exam answers together, newest first. Read as columns, not
    /// objects, and from the saved store (§8.46).
    private func latestAnswers() -> [Answer] {
        func rows(_ entity: String, _ columns: [String], _ predicate: NSPredicate? = nil) -> [NSDictionary] {
            let request = NSFetchRequest<NSDictionary>(entityName: entity)
            request.resultType = .dictionaryResultType
            request.propertiesToFetch = columns
            request.predicate = predicate
            return (try? ctx.fetch(request)) ?? []
        }

        var answers = rows(names.practiceAnswer, ["answeredAt", "cluster", "indicators", "isCorrect"])
            .compactMap { row -> Answer? in
                guard let cluster = DECACluster.from(row["cluster"] as? String) else { return nil }
                return Answer(date: row["answeredAt"] as? Date ?? .distantPast, cluster: cluster,
                              codes: ListCodec.decode(row["indicators"] as? String),
                              isCorrect: row["isCorrect"] as? Bool ?? false)
            }

        // An exam keeps the question, not its indicators. A question left
        // blank says nothing about what the student knows.
        let results = rows(names.mockResult, ["attemptID", "questionID", "isCorrect"],
                           NSPredicate(format: "selectedIndex >= 0"))
        if !results.isEmpty {
            let dates = Dictionary(rows(names.mockAttempt, ["id", "date"]).compactMap { row -> (UUID, Date)? in
                guard let id = row["id"] as? UUID, let date = row["date"] as? Date else { return nil }
                return (id, date)
            }, uniquingKeysWith: { first, _ in first })
            let ids = Set(results.compactMap { $0["questionID"] as? UUID })
            let questions = Dictionary(rows(names.question, ["id", "cluster", "indicators"],
                                            NSPredicate(format: "id IN %@", ids))
                .compactMap { row -> (UUID, (DECACluster, [String]))? in
                    guard let id = row["id"] as? UUID,
                          let cluster = DECACluster.from(row["cluster"] as? String) else { return nil }
                    return (id, (cluster, ListCodec.decode(row["indicators"] as? String)))
                }, uniquingKeysWith: { first, _ in first })
            answers += results.compactMap { row in
                guard let id = row["questionID"] as? UUID, let question = questions[id] else { return nil }
                return Answer(date: (row["attemptID"] as? UUID).flatMap { dates[$0] } ?? .distantPast,
                              cluster: question.0, codes: question.1,
                              isCorrect: row["isCorrect"] as? Bool ?? false)
            }
        }
        return answers.sorted { $0.date > $1.date }
    }

    /// The questions of one area. A cluster's own bank has nothing on some of
    /// its exam, such as business law in finance, so a thin area is filled from
    /// the other clusters, where the same heading is covered.
    func areaPool(_ area: ExamArea) -> [QuestionStub] {
        guard let entries = RegionalExamBlueprint.entries(for: area.track) else {
            return bank.questionStubs(in: DECACluster.allCases.first { $0.displayName == area.name })
        }
        let names = Set(entries.map(\.area))
        func matching(_ stubs: [QuestionStub]) -> [QuestionStub] {
            stubs.filter { RegionalExamBlueprint.area(for: $0, validAreas: names) == area.name }
        }
        let own = matching(bank.questionStubs(in: area.track.selectionCluster))
        guard own.count < 40, area.track.selectionCluster != nil else { return own }
        return matching(bank.questionStubs())
    }

    /// New questions in a random order that favours the areas costing the most.
    /// Each area's share follows its `need`, whatever its size in the bank.
    /// Evenly shuffled where there is no blueprint to weigh by.
    func orderedByNeed(_ stubs: [QuestionStub], track: StudyTrack?) -> [UUID] {
        guard let track, let entries = RegionalExamBlueprint.entries(for: track) else {
            return stubs.map(\.id).shuffled()
        }
        let names = Set(entries.map(\.area))
        let areas = stubs.map { RegionalExamBlueprint.area(for: $0, validAreas: names) }
        var sizes: [String: Int] = [:]
        for case let name? in areas { sizes[name, default: 0] += 1 }
        let needs = Dictionary(examAreas(track: track).map { ($0.area.name, $0.need) },
                               uniquingKeysWith: { first, _ in first })
        // Weighted sampling without replacement (Efraimidis and Spirakis): the
        // smallest of -ln(u)/w comes first. A question on no exam heading is
        // left at a low weight, so it is rare and never lost.
        return zip(stubs, areas)
            .map { stub, area -> (id: UUID, key: Double) in
                let weight = area.map { (needs[$0] ?? 0.1) / Double(sizes[$0] ?? 1) } ?? 0.001
                return (stub.id, -log(Double.random(in: 1e-12..<1)) / max(weight, 1e-6))
            }
            .sorted { $0.key < $1.key }
            .map(\.id)
    }
}
