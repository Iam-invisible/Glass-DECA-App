//
//  QuestionBankService.swift
//  LCVI DECA Study App
//
//  Owns the local question bank: seeding, CRUD, duplicate detection and queries.
//

import CoreData
import Foundation

/// What selection needs to know about a question, without the question.
/// The field names match `QuestionData` so selection code reads the same over
/// either. Tags and indicators stay encoded until read, because most builds
/// never look at the tags of fifteen thousand questions.
struct QuestionStub {
    let id: UUID
    let cluster: DECACluster
    let difficulty: Difficulty
    let rawTags: String?
    let rawIndicators: String?
    /// What the question tests, so one session does not ask it twice. The
    /// explanation is the key when multiple questions share one. Nil means
    /// there is no explanation to group by.
    let factKey: String?
    /// False for anything the student added, imported or edited.
    let isBundled: Bool

    var tags: [String] { ListCodec.decode(rawTags) }
    var performanceIndicators: [String] { ListCodec.decode(rawIndicators) }
}

@MainActor
final class QuestionBankService {
    private let ctx: NSManagedObjectContext
    private let names = AppModel.entityNames

    /// Bump when bundled content changes so existing installs refresh sample rows.
    /// 10: remove retired template questions from existing sample stores while
    /// retaining bookmarked rows, and load the completed scenario bank.
    nonisolated static let seedVersion = 10
    /// Bookmarked questions kept after they left the bundle. Another phone will
    /// not have them, so a shared exam must not draw on them.
    private static let retiredKey = "retiredQuestionIDs"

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
            // Periodic saves keep the first launch from holding every pending
            // Core Data change at once.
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
        var retired: [String] = []
        defer { UserDefaults.standard.set(retired, forKey: Self.retiredKey) }
        for entity in allQuestionEntities() {
            guard entity.isSample, let id = entity.id else { continue }
            // Every bundled question ships with four per-choice lines, and
            // 1.0's editor dropped them when it saved an edit. So a sample row
            // with none is one the student rewrote: it is theirs now, and the
            // bundled version must not overwrite it.
            if entity.rationalesArray.isEmpty {
                entity.isSample = false
                continue
            }
            guard let seed = seedsByID[id] else {
                // Retired from the bundle (the template questions the scenario
                // bank replaces). A bookmarked one stays, because the student
                // chose to keep it; history pointing at a removed question is
                // skipped wherever it is read.
                if entity.isBookmarked { retired.append(id.uuidString) } else { ctx.delete(entity) }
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

    /// How many of these questions a review session would draw on: the ones in
    /// `cluster`, or all of them when none are, which is the fallback
    /// `PracticeSessionService.buildFromIDs` makes.
    func reviewableCount(of ids: [UUID], cluster: DECACluster?) -> Int {
        guard !ids.isEmpty else { return 0 }
        let inBank = NSPredicate(format: "id IN %@", ids)
        if let cluster {
            let own = ctx.count(entity: names.question,
                                predicate: NSCompoundPredicate(andPredicateWithSubpredicates: [
                                    inBank, NSPredicate(format: "cluster == %@", cluster.rawValue)
                                ]))
            if own > 0 { return own }
        }
        return ctx.count(entity: names.question, predicate: inBank)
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
        let byID = Dictionary(found.compactMap { q -> (UUID, QuestionData)? in
            guard let id = q.id else { return nil }
            return (id, q.asData)
        }, uniquingKeysWith: { first, _ in first })
        return ids.compactMap { byID[$0] }
    }

    /// All distinct tags across the bank, alphabetised.
    func allTags(cluster: DECACluster? = nil) -> [String] {
        tagCounts(cluster: cluster).map(\.tag).sorted()
    }

    /// Every tag with the number of questions carrying it, most common first.
    /// Reads the one column rather than materialising 7,500 rows, so it reads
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

    /// Every question id, read as one column. For a caller that needs to know
    /// what is stored and nothing else. Reads the saved store (§8.46).
    func questionIDs() -> [UUID] {
        ctx.values(of: "id", entity: names.question, as: UUID.self)
    }

    /// The columns session and exam building choose on, one stub per question
    /// in `cluster` (every question when nil), in no particular order.
    ///
    /// A dictionary fetch, so choosing from 7,500 questions never turns them
    /// into managed objects or decodes their rationales: a combined-exam
    /// student's Practise tap was materialising the whole bank to keep ten.
    /// Callers pick from these and read only the winners in full with
    /// `questions(for:)`. Like `values(of:)` it reads the saved store (§8.46),
    /// which every bank write has reached by the time it returns.
    func questionStubs(in cluster: DECACluster? = nil) -> [QuestionStub] {
        let request = NSFetchRequest<NSDictionary>(entityName: names.question)
        request.resultType = .dictionaryResultType
        request.propertiesToFetch = ["id", "cluster", "difficulty", "tags", "indicators", "explanation", "isSample"]
        request.predicate = cluster.map { NSPredicate(format: "cluster == %@", $0.rawValue) }
        guard let rows = try? ctx.fetch(request) else { return [] }
        let retired = Set(UserDefaults.standard.stringArray(forKey: Self.retiredKey) ?? [])
        return rows.compactMap { row -> QuestionStub? in
            // A row with no id cannot be fetched back by id, so it cannot be
            // served. `asData` would have handed it a fresh random one.
            guard let id = row["id"] as? UUID else { return nil }
            let explanation = row["explanation"] as? String
            return QuestionStub(id: id,
                                cluster: DECACluster.from(row["cluster"] as? String) ?? .marketing,
                                difficulty: Difficulty(rawValue: (row["difficulty"] as? Int) ?? 2) ?? .medium,
                                rawTags: row["tags"] as? String,
                                rawIndicators: row["indicators"] as? String,
                                factKey: explanation?.isEmpty == false ? explanation : nil,
                                isBundled: (row["isSample"] as? Bool ?? false) && !retired.contains(id.uuidString))
        }
    }

    /// Every indicator code any question carries. The distinct values of the
    /// encoded column, so the store collapses 7,500 rows to the few hundred
    /// combinations that exist before anything is decoded. Progress asks on
    /// every appear. Reads the saved store (§8.46).
    func indicatorCodesInUse() -> Set<String> {
        let request = NSFetchRequest<NSDictionary>(entityName: names.question)
        request.resultType = .dictionaryResultType
        request.propertiesToFetch = ["indicators"]
        request.returnsDistinctResults = true
        guard let rows = try? ctx.fetch(request) else { return Set(allIndicatorCodes()) }
        var codes = Set<String>()
        for row in rows {
            ListCodec.decode(row["indicators"] as? String).forEach { codes.insert($0) }
        }
        return codes
    }

    /// How many questions one cluster holds, counted by the store rather than
    /// by reading every question's cluster the way `clusterCounts()` does.
    func questionCount(in cluster: DECACluster) -> Int {
        ctx.count(entity: names.question,
                  predicate: NSPredicate(format: "cluster == %@", cluster.rawValue))
    }

    /// One page of the bank as the question bank manager lists it: newest
    /// first, narrowed by cluster, bookmarks and a case-insensitive search of
    /// the text, tags and indicators, plus how many questions match in all.
    /// The store does the filtering and the counting, so a screen showing a
    /// hundred rows never reads all 7,500 to find them.
    func questionPage(search: String,
                      cluster: DECACluster?,
                      bookmarkedOnly: Bool,
                      limit: Int) -> (questions: [QuestionData], matching: Int) {
        var predicates: [NSPredicate] = []
        if let cluster { predicates.append(NSPredicate(format: "cluster == %@", cluster.rawValue)) }
        if bookmarkedOnly { predicates.append(NSPredicate(format: "isBookmarked == YES")) }
        if !search.isEmpty {
            // Tags and indicators are stored joined, so a contains over the
            // column finds a match in any one of them.
            predicates.append(NSPredicate(format: "text CONTAINS[cd] %@ OR tags CONTAINS[cd] %@ OR indicators CONTAINS[cd] %@",
                                          search, search, search))
        }
        let predicate = predicates.isEmpty ? nil : NSCompoundPredicate(andPredicateWithSubpredicates: predicates)
        // Text breaks a tie in `createdAt`, so a longer page starts with
        // exactly the rows the shorter one showed.
        let rows = ctx.fetchAll(CDQuestion.self, entity: names.question,
                                predicate: predicate,
                                sort: [NSSortDescriptor(key: "createdAt", ascending: false),
                                       NSSortDescriptor(key: "text", ascending: true)],
                                limit: max(1, limit))
        return (rows.map(\.asData), ctx.count(entity: names.question, predicate: predicate))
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
