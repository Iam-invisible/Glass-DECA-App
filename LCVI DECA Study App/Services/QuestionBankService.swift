//
//  QuestionBankService.swift
//  LCVI DECA Study App
//
//  Owns the local question bank: seeding, CRUD, duplicate detection and queries.
//

import CoreData
import Foundation

@MainActor
final class QuestionBankService {
    private let ctx: NSManagedObjectContext
    private let names = AppModel.entityNames

    /// Bump when bundled content changes so existing installs refresh sample rows.
    static let seedVersion = 7

    init(context: NSManagedObjectContext) {
        self.ctx = context
    }

    // MARK: - Seeding

    /// Inserts bundled sample content that isn't present yet. Safe to call on
    /// every launch; stable UUIDs prevent duplicates and user edits survive.
    @discardableResult
    func seedIfNeeded(force: Bool = false) -> Int {
        var inserted = 0
        // Ids only. This runs on every launch, before the first frame, and it
        // needs nothing but the set of ids already present, so it must not
        // materialise the whole bank to find them. `allQuestionEntities()`
        // would also sort, which this has no use for.
        let existingIDs = Set(ctx.values(of: "id", entity: names.question, as: UUID.self))

        for data in SeedQuestions.all where force || !existingIDs.contains(data.id) {
            if existingIDs.contains(data.id) { continue }
            let obj = ctx.insert(CDQuestion.self, entity: names.question)
            obj.apply(data)
            inserted += 1
            // The expanded bank adds 12,000 rows. Periodic saves keep the
            // first launch from holding every pending Core Data change at once.
            if inserted.isMultiple(of: 500) { try? ctx.save() }
        }

        let existingPromptIDs = Set(ctx.values(of: "id", entity: names.roleplayPrompt, as: UUID.self))
        for data in SeedRoleplays.all where !existingPromptIDs.contains(data.id) {
            let obj = ctx.insert(CDRoleplayPrompt.self, entity: names.roleplayPrompt)
            obj.apply(data)
            inserted += 1
        }

        // Make sure every seeded indicator has a mastery row so Progress can
        // show "not started" instead of hiding the indicator entirely.
        let existingCodes = Set(ctx.values(of: "code", entity: names.piMastery, as: String.self))
        for pi in SeedIndicators.all where !existingCodes.contains(pi.code) {
            let obj = ctx.insert(CDPIMastery.self, entity: names.piMastery)
            obj.code = pi.code
            obj.text = pi.text
            obj.cluster = pi.cluster.rawValue
            obj.masteryScore = 0
        }

        if ctx.hasChanges { try? ctx.save() }
        return inserted
    }

    /// Refreshes existing sample rows after a seed-version bump. User content
    /// and bookmarks remain unchanged.
    func refreshSampleContent() {
        let seedsByID = Dictionary(SeedQuestions.all.map { ($0.id, $0) },
                                   uniquingKeysWith: { first, _ in first })
        for entity in allQuestionEntities() {
            guard entity.isSample,
                  let id = entity.id,
                  let seed = seedsByID[id] else { continue }
            // Every bundled question ships with four per-choice lines, and
            // 1.0's editor dropped them when it saved an edit. So a sample row
            // with none is one the student rewrote: it is theirs now, and the
            // bundled version must not overwrite it.
            if entity.rationalesArray.isEmpty {
                entity.isSample = false
                continue
            }
            let bookmarked = entity.isBookmarked
            entity.apply(seed)
            entity.isBookmarked = bookmarked
        }

        let promptsByID = Dictionary(SeedRoleplays.all.map { ($0.id, $0) },
                                     uniquingKeysWith: { first, _ in first })
        for entity in allRoleplayEntities() {
            guard entity.isSample,
                  let id = entity.id,
                  let seed = promptsByID[id] else { continue }
            entity.apply(seed)
        }

        if ctx.hasChanges { try? ctx.save() }
    }

    // MARK: - Queries

    func allQuestionEntities() -> [CDQuestion] {
        ctx.fetchAll(CDQuestion.self, entity: names.question,
                     sort: [NSSortDescriptor(key: "createdAt", ascending: false)])
    }

    func allQuestions() -> [QuestionData] {
        allQuestionEntities().map(\.asData)
    }

    func questionCount() -> Int { ctx.count(entity: names.question) }

    func bookmarkedCount(cluster: DECACluster? = nil) -> Int {
        if let cluster {
            return ctx.count(entity: names.question,
                             predicate: NSCompoundPredicate(andPredicateWithSubpredicates: [
                                NSPredicate(format: "isBookmarked == YES"),
                                NSPredicate(format: "cluster == %@", cluster.rawValue)
                             ]))
        }
        return ctx.count(entity: names.question,
                         predicate: NSPredicate(format: "isBookmarked == YES"))
    }

    func questions(in cluster: DECACluster) -> [QuestionData] {
        ctx.fetchAll(CDQuestion.self, entity: names.question,
                     predicate: NSPredicate(format: "cluster == %@", cluster.rawValue))
            .map(\.asData)
    }

    func bookmarkedQuestions(cluster: DECACluster? = nil) -> [QuestionData] {
        var predicates = [NSPredicate(format: "isBookmarked == YES")]
        if let cluster { predicates.append(NSPredicate(format: "cluster == %@", cluster.rawValue)) }
        return ctx.fetchAll(CDQuestion.self, entity: names.question,
                            predicate: NSCompoundPredicate(andPredicateWithSubpredicates: predicates),
                            sort: [NSSortDescriptor(key: "createdAt", ascending: false)])
            .map(\.asData)
    }

    func entity(for id: UUID) -> CDQuestion? {
        ctx.fetchAll(CDQuestion.self, entity: names.question,
                     predicate: NSPredicate(format: "id == %@", id as CVarArg),
                     limit: 1).first
    }

    func question(for id: UUID) -> QuestionData? { entity(for: id)?.asData }

    func questions(for ids: [UUID]) -> [QuestionData] {
        guard !ids.isEmpty else { return [] }
        let found = ctx.fetchAll(CDQuestion.self, entity: names.question,
                                 predicate: NSPredicate(format: "id IN %@", ids))
        let byID = Dictionary(uniqueKeysWithValues: found.compactMap { q -> (UUID, QuestionData)? in
            guard let id = q.id else { return nil }
            return (id, q.asData)
        })
        return ids.compactMap { byID[$0] }
    }

    /// All distinct tags across the bank, alphabetised.
    func allTags(cluster: DECACluster? = nil) -> [String] {
        tagCounts(cluster: cluster).map(\.tag).sorted()
    }

    /// Every tag with the number of questions carrying it, most common first.
    /// Reads the one column rather than materialising 15,000 rows, so it reads
    /// the saved store (§8.46), which is all a list of tags needs.
    func tagCounts(cluster: DECACluster? = nil) -> [(tag: String, count: Int)] {
        let predicate = cluster.map { NSPredicate(format: "cluster == %@", $0.rawValue) }
        var counts: [String: Int] = [:]
        for raw in ctx.values(of: "tags", entity: names.question, as: String.self, predicate: predicate) {
            for tag in ListCodec.decode(raw) { counts[tag, default: 0] += 1 }
        }
        return counts.map { (tag: $0.key, count: $0.value) }
            .sorted { $0.count != $1.count ? $0.count > $1.count : $0.tag < $1.tag }
    }

    func allIndicatorCodes(cluster: DECACluster? = nil) -> [String] {
        let predicate = cluster.map { NSPredicate(format: "cluster == %@", $0.rawValue) }
        var set = Set<String>()
        for raw in ctx.values(of: "indicators", entity: names.question, as: String.self, predicate: predicate) {
            ListCodec.decode(raw).forEach { set.insert($0) }
        }
        return set.sorted()
    }

    func clusterCounts() -> [DECACluster: Int] {
        var counts: [DECACluster: Int] = [:]
        for raw in ctx.values(of: "cluster", entity: names.question, as: String.self) {
            counts[DECACluster.from(raw) ?? .marketing, default: 0] += 1
        }
        return counts
    }

    // MARK: - Mutations

    @discardableResult
    /// Sanitizes every question at the storage boundary.
    func add(_ data: QuestionData) -> Bool {
        let obj = ctx.insert(CDQuestion.self, entity: names.question)
        obj.apply(data.sanitized())
        obj.createdAt = Date()
        return save()
    }

    @discardableResult
    func update(_ data: QuestionData) -> Bool {
        guard let obj = entity(for: data.id) else { return add(data) }
        obj.apply(data.sanitized())
        return save()
    }

    @discardableResult
    func setBookmarked(_ bookmarked: Bool, questionID: UUID) -> Bool {
        guard let obj = entity(for: questionID) else { return false }
        obj.isBookmarked = bookmarked
        return save()
    }

    @discardableResult
    func toggleBookmark(questionID: UUID) -> Bool? {
        guard let obj = entity(for: questionID) else { return nil }
        obj.isBookmarked.toggle()
        return save() ? obj.isBookmarked : nil
    }

    @discardableResult
    func delete(id: UUID) -> Bool {
        guard let obj = entity(for: id) else { return false }
        ctx.delete(obj)
        // Clean up dependent rows so stats don't reference a missing question.
        for r in ctx.fetchAll(CDSRRecord.self, entity: names.srRecord,
                              predicate: NSPredicate(format: "questionID == %@", id as CVarArg)) {
            ctx.delete(r)
        }
        for m in ctx.fetchAll(CDMistake.self, entity: names.mistake,
                              predicate: NSPredicate(format: "questionID == %@", id as CVarArg)) {
            ctx.delete(m)
        }
        return save()
    }

    func deleteAllQuestions() {
        for q in allQuestionEntities() { ctx.delete(q) }
        save()
    }

    // MARK: - Duplicate detection

    /// Returns the existing question whose normalised text matches, if any.
    func duplicate(of data: QuestionData, excluding id: UUID? = nil) -> QuestionData? {
        let fp = data.fingerprint
        guard !fp.isEmpty else { return nil }
        let matches = ctx.fetchAll(CDQuestion.self, entity: names.question,
                                   predicate: NSPredicate(format: "fingerprint == %@", fp))
        return matches.first { $0.id != id }?.asData
    }

    // MARK: - Roleplays

    func allRoleplayEntities() -> [CDRoleplayPrompt] {
        ctx.fetchAll(CDRoleplayPrompt.self, entity: names.roleplayPrompt,
                     sort: [NSSortDescriptor(key: "title", ascending: true)])
    }

    func roleplays(for cluster: DECACluster? = nil) -> [RoleplayPromptData] {
        allRoleplayEntities()
            .map(\.asData)
            .filter { cluster == nil || $0.cluster == cluster }
    }

    func roleplay(for id: UUID) -> RoleplayPromptData? {
        allRoleplayEntities().first { $0.id == id }?.asData
    }

    @discardableResult
    private func save() -> Bool {
        guard ctx.hasChanges else { return true }
        do { try ctx.save(); return true }
        catch {
            NSLog("QuestionBankService save failed: \(error.localizedDescription)")
            ctx.rollback()
            return false
        }
    }
}
