//
//  ConceptFeed.swift
//  LCVI DECA Study App
//
//  What the concept feed shows, and in what order. A set is 20 concept cards
//  with a quick check after every fifth, then an end card. The order is the
//  student's own: concepts they asked to see again, then the ones behind the
//  questions in their Mistake Notebook, then ones they have never seen (their
//  cluster and the shared ideas first), then the longest since they last saw.
//
//  A set ends on purpose. A feed that never stops is the opposite of the calm
//  this app is built to be, so going again is one tap but the stop is there.
//

import Foundation

struct ConceptFeedItem: Identifiable {
    enum Kind {
        case concept(Concept)
        /// A real bank question that links to a concept just shown. Its
        /// correct answer is the bank's (§2.4), never worked out here.
        case check(QuestionData, conceptID: String)
        case end
    }

    let id: Int
    let kind: Kind

    var concept: Concept? {
        if case .concept(let concept) = kind { return concept }
        return nil
    }
}

@MainActor
enum ConceptFeedBuilder {
    // A card is a picture and one line, so it takes seconds rather than a
    // minute, and a set has room for more of them.
    static let setSize = 20
    static let checkEvery = 5

    static func build(store: AppStore) -> [ConceptFeedItem] {
        var order = conceptOrder(store: store)
        #if DEBUG
        // For checking the playgrounds in the simulator: launched with
        // GLASS_SCENES_FIRST set, every concept with a playground leads, or,
        // given a comma-separated list of ids, those concepts in that order.
        if let first = ProcessInfo.processInfo.environment["GLASS_SCENES_FIRST"] {
            let named = first.split(separator: ",").map(String.init)
            if named.count > 1 || ConceptLibrary.concept(first) != nil {
                let picked = named.compactMap { id in order.first { $0.id == id } }
                order = picked + order.filter { !named.contains($0.id) }
            } else {
                order = order.filter { ConceptPlaygrounds.has($0.id) }
                    + order.filter { !ConceptPlaygrounds.has($0.id) }
            }
        }
        #endif
        var items: [ConceptFeedItem] = []
        var sinceCheck: [Concept] = []
        var usedQuestions = Set<UUID>()

        for concept in order.prefix(setSize) {
            items.append(ConceptFeedItem(id: items.count, kind: .concept(concept)))
            sinceCheck.append(concept)
            if sinceCheck.count == checkEvery {
                if let check = quickCheck(for: sinceCheck, store: store, excluding: usedQuestions) {
                    usedQuestions.insert(check.question.id)
                    items.append(ConceptFeedItem(id: items.count,
                                                 kind: .check(check.question, conceptID: check.conceptID)))
                }
                sinceCheck = []
            }
        }
        items.append(ConceptFeedItem(id: items.count, kind: .end))
        return items
    }

    // MARK: Order

    static func conceptOrder(store: AppStore) -> [Concept] {
        let settings = store.settings
        let all = ConceptLibrary.all
        guard !all.isEmpty else { return [] }

        // The student's own cluster and the shared ideas come before the rest.
        // A combined-exam or undecided student has no cluster of their own,
        // so every area is theirs (selection reads `selectionCluster`, §4).
        let own: Set<ConceptArea> = {
            guard let cluster = settings.selectionCluster,
                  let area = ConceptArea(rawValue: cluster.rawValue) else {
                return Set(ConceptArea.allCases)
            }
            return [area, .shared]
        }()
        func preferOwn(_ list: [Concept]) -> [Concept] {
            list.filter { own.contains($0.area) } + list.filter { !own.contains($0.area) }
        }

        var order: [Concept] = []
        var taken = Set<String>()
        func take(_ list: [Concept]) {
            for concept in list where !taken.contains(concept.id) {
                taken.insert(concept.id)
                order.append(concept)
            }
        }

        // 1. Asked to see again.
        take(all.filter { settings.againConceptIDs.contains($0.id) }.shuffled())

        // 2. The ideas behind open mistakes, most-missed first.
        var weight: [String: Int] = [:]
        for questionID in store.mistakes.openQuestionIDs(cluster: settings.selectionCluster) {
            for link in ConceptLibrary.links(for: questionID) {
                weight[link.conceptID, default: 0] += 1
            }
        }
        let weak = all.filter { weight[$0.id] != nil }
            .sorted { weight[$0.id]! > weight[$1.id]! }
        // Only a few, so a long notebook cannot turn every set into revision.
        take(Array(weak.prefix(5)))

        // 3. Never seen.
        take(preferOwn(all.filter { settings.conceptSeenAt[$0.id] == nil }.shuffled()))

        // 4. Longest since last seen.
        take(preferOwn(all.sorted {
            (settings.conceptSeenAt[$0.id] ?? 0) < (settings.conceptSeenAt[$1.id] ?? 0)
        }))
        return order
    }

    // MARK: Quick checks

    /// A bank question linked to one of the cards just shown. Questions the
    /// page helps answer come first, then ones in the student's own cluster.
    /// At most 40 bank fetches, because one concept can link a hundred
    /// questions and a set builds four checks before its first card shows.
    static func quickCheck(for concepts: [Concept], store: AppStore,
                           excluding used: Set<UUID>) -> (question: QuestionData, conceptID: String)? {
        let cluster = store.settings.selectionCluster
        let pool = concepts
            .flatMap { concept in
                ConceptLibrary.questions(linkedTo: concept.id)
                    .filter { !used.contains($0.id) }
                    .map { (id: $0.id, tested: $0.tested, conceptID: concept.id) }
            }
            .shuffled()
        let ordered = pool.filter(\.tested) + pool.filter { !$0.tested }
        var fallback: (question: QuestionData, conceptID: String)?
        for link in ordered.prefix(40) {
            // A chart does not fit a card that cannot scroll.
            guard QuestionFigure.forQuestion(link.id) == nil,
                  let question = store.bank.question(for: link.id) else { continue }
            if cluster == nil || question.cluster == cluster {
                return (question.presented(salt: .random(in: .min ... .max)), link.conceptID)
            }
            if fallback == nil { fallback = (question, link.conceptID) }
        }
        guard let fallback else { return nil }
        return (fallback.question.presented(salt: .random(in: .min ... .max)), fallback.conceptID)
    }
}

/// A note a student writes to themselves on a concept, from the feed's notes
/// sheet. Stored in `UserSettings.conceptNotes`, on this phone only.
struct ConceptNote: Codable, Identifiable, Hashable {
    var id = UUID()
    let text: String
    let createdAt: Date

    /// Long enough for a worked line or two, short enough that a note stays a
    /// note rather than a second page.
    static let maxLength = 500
}
