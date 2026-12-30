//
//  ExamStore.swift
//  LCVI DECA Study App
//
//  Two small files beside the database: the exam a student has left part way
//  through, and what each finished one has beyond its answers (its code and
//  the seconds spent on every question). Files rather than Core Data, so an
//  update has nothing to migrate.
//

import Foundation

/// An exam left part way through. Questions are kept by id and read back from
/// the bank, with the order their choices were dealt in.
struct ExamDraft: Codable {
    struct Item: Codable {
        let id: UUID
        let order: [Int]
        /// A digest of the question as it was, so an answer is not carried
        /// onto one that has been edited since.
        let content: UInt64
        /// In the order the choices were shown. Nil while blank.
        var answer: Int?
        var flagged: Bool
        var seconds: Double
    }

    var track: String
    var timed: Bool
    var timeLimitMinutes: Int
    var weakTopicsOnly: Bool
    var code: String?
    var items: [Item]
    var index: Int
    var elapsed: Double
    var savedAt: Date

    var answeredCount: Int { items.filter { $0.answer != nil }.count }

    var secondsLeft: Double? {
        timed ? max(0, Double(timeLimitMinutes * 60) - elapsed) : nil
    }
}

/// What a finished exam has beyond its stored answers.
struct ExamDetails: Codable {
    var code: String?
    /// Whole seconds on each question, in the exam's order.
    var seconds: [Int]
}

@MainActor
final class ExamStore {
    private let folder: URL?

    /// `folder` nil keeps nothing, for previews and an in-memory store.
    init(folder: URL?) { self.folder = folder }

    static var defaultFolder: URL? {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first?
            .appendingPathComponent("Exams", isDirectory: true)
    }

    private var draftURL: URL? { folder?.appendingPathComponent("in-progress.json") }
    private var detailsURL: URL? { folder?.appendingPathComponent("details.json") }

    // MARK: In progress

    func draft() -> ExamDraft? {
        guard let draft: ExamDraft = read(draftURL), !draft.items.isEmpty else { return nil }
        return draft
    }

    func save(_ draft: ExamDraft) { write(draft, to: draftURL) }

    func discardDraft() { draftURL.map { try? FileManager.default.removeItem(at: $0) } }

    // MARK: Finished

    func details(for attemptID: UUID) -> ExamDetails? { allDetails()[attemptID.uuidString] }

    func save(_ details: ExamDetails, for attemptID: UUID) {
        var all = allDetails()
        all[attemptID.uuidString] = details
        write(all, to: detailsURL)
    }

    private func allDetails() -> [String: ExamDetails] { read(detailsURL) ?? [:] }

    func removeAll() {
        discardDraft()
        detailsURL.map { try? FileManager.default.removeItem(at: $0) }
    }

    // MARK: Files

    private func read<Value: Decodable>(_ url: URL?) -> Value? {
        guard let url, let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(Value.self, from: data)
    }

    private func write<Value: Encodable>(_ value: Value, to url: URL?) {
        guard let url, let folder, let data = try? JSONEncoder().encode(value) else { return }
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try? data.write(to: url, options: .atomic)
    }
}

extension QuestionData {
    /// A digest of what the student reads, in the bank's order. FNV-1a, since
    /// `Hasher` gives a different answer every launch.
    var contentDigest: UInt64 {
        let base = canonical()
        var hash: UInt64 = 0xCBF2_9CE4_8422_2325
        for byte in ([base.text] + base.choices + ["\(base.correctIndex)"]).joined(separator: "\u{1F}").utf8 {
            hash = (hash ^ UInt64(byte)) &* 0x0000_0100_0000_01B3
        }
        return hash
    }
}
