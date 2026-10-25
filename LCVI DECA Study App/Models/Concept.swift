//
//  Concept.swift
//  LCVI DECA Study App
//
//  A concept page: a short, plain explanation of one idea, opened by tapping a
//  word in a question stem or from the Library. Original study notes, written
//  for this app, not DECA material.
//
//  The pages and the links are built offline by Scripts/build_concepts.py into
//  Data/Generated/Concepts.json and ConceptLinks.json, and read straight from
//  the bundle. Nothing is stored in Core Data, so they need no seed version and
//  no migration, and they never travel in a backup.
//

import Foundation

struct Concept: Decodable, Identifiable, Hashable {
    let id: String
    let term: String
    let area: ConceptArea
    let definition: String
    let explanation: String
    let example: String
    /// The idea in one everyday line, for the feed card
    /// (Scripts/concepts/gists.py). The page itself never shows it.
    var gist: String?
    let related: [String]
    let aliases: [String]
    var formula: String?
    var diagram: ConceptDiagram?

    /// What a feed card says under the picture.
    var feedLine: String { gist ?? definition }

    static func == (lhs: Concept, rhs: Concept) -> Bool { lhs.id == rhs.id }
    func hash(into hasher: inout Hasher) { hasher.combine(id) }
}

/// The cluster a concept belongs to, or `shared` for the ideas every cluster
/// examines (economics, communication, human resources).
enum ConceptArea: String, Decodable, CaseIterable, Identifiable {
    case marketing, finance, hospitality, businessManagement
    case entrepreneurship, personalFinancialLiteracy, shared

    var id: String { rawValue }

    var cluster: DECACluster? { DECACluster(rawValue: rawValue) }

    var title: String { cluster?.displayName ?? "Every cluster" }
    var shortTitle: String { cluster?.shortName ?? "Every cluster" }
    var symbol: String { cluster?.symbol ?? "square.grid.2x2.fill" }
}

/// A picture a page carries when one explains the idea better than words.
/// Every kind has a title and a summary, which is VoiceOver's whole reading.
struct ConceptDiagram: Decodable, Hashable {
    enum Kind: String, Decodable { case chart, matrix, stages, pyramid, split, equation, timeline }
    enum Shape: String, Decodable { case curve, flow, cycle }

    struct Item: Decodable, Hashable {
        let title: String
        var note: String?
    }

    struct Side: Decodable, Hashable {
        let title: String
        let items: [String]
    }

    /// One block of an equation diagram: what it is, and its figure in the
    /// page's own example where there is one.
    struct Part: Decodable, Hashable {
        let label: String
        var value: String?
    }

    /// One mark on a timeline: when, and what happens then.
    struct Point: Decodable, Hashable {
        let at: String
        let title: String
        var note: String?
    }

    let kind: Kind
    let title: String
    let summary: String
    var caption: String?
    var figure: QuestionFigure?
    var xLabel: String?
    var yLabel: String?
    var cells: [Item]?
    var shape: Shape?
    var stages: [Item]?
    var levels: [Item]?
    var left: Side?
    var right: Side?
    /// `equation`: the blocks, and the operators between them (one fewer).
    var parts: [Part]?
    var ops: [String]?
    /// `timeline`: the marks in order.
    var points: [Point]?
}

/// A word in a question stem that opens a concept page.
struct ConceptLink: Hashable {
    let conceptID: String
    /// The text exactly as the stem has it.
    let surface: String
    /// The page would give the answer away, so it opens only once the
    /// question is answered. See `Scripts/build_concepts.py`.
    let tested: Bool
}

enum ConceptLibrary {
    static let all: [Concept] = load()

    static let byID: [String: Concept] =
        Dictionary(all.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })

    static func concept(_ id: String) -> Concept? { byID[id] }

    /// The links for a bundled question, by its stable id. A question a
    /// student wrote or imported has none.
    static func links(for questionID: UUID) -> [ConceptLink] {
        linksByQuestion[questionID] ?? []
    }

    /// The bundled questions that link to a concept, and whether the link was
    /// held (the page helps answer it). The concept feed's quick checks come
    /// from here, held ones first: a question the page explains is the right
    /// test of whether the page was understood.
    static func questions(linkedTo conceptID: String) -> [(id: UUID, tested: Bool)] {
        questionsByConcept[conceptID] ?? []
    }

    private static let questionsByConcept: [String: [(id: UUID, tested: Bool)]] = {
        var out: [String: [(id: UUID, tested: Bool)]] = [:]
        for (questionID, links) in linksByQuestion {
            for link in links {
                out[link.conceptID, default: []].append((questionID, link.tested))
            }
        }
        return out
    }()

    private static let linksByQuestion: [UUID: [ConceptLink]] = {
        guard let url = Bundle.main.url(forResource: "ConceptLinks", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let raw = try? JSONSerialization.jsonObject(with: data) as? [String: [[Any]]]
        else { return [:] }
        var out: [UUID: [ConceptLink]] = [:]
        for (key, rows) in raw {
            let links = rows.compactMap { row -> ConceptLink? in
                guard row.count == 3,
                      let id = row[0] as? String,
                      let surface = row[1] as? String,
                      let tested = row[2] as? Int,
                      byID[id] != nil else { return nil }
                return ConceptLink(conceptID: id, surface: surface, tested: tested == 1)
            }
            if !links.isEmpty { out[UUID.stable("question-\(key)")] = links }
        }
        return out
    }()

    private struct File: Decodable {
        let version: Int
        let concepts: [LenientConcept]
    }

    /// A page this build cannot read is dropped, rather than failing the file.
    private struct LenientConcept: Decodable {
        let value: Concept?
        init(from decoder: Decoder) throws { value = try? Concept(from: decoder) }
    }

    private static func load() -> [Concept] {
        guard let url = Bundle.main.url(forResource: "Concepts", withExtension: "json") else {
            return []
        }
        do {
            let file = try JSONDecoder().decode(File.self, from: Data(contentsOf: url))
            return file.concepts.compactMap(\.value)
        } catch {
            assertionFailure("Could not decode Concepts.json: \(error.localizedDescription)")
            return []
        }
    }
}
