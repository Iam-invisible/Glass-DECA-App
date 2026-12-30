//
//  RecordingStore.swift
//  LCVI DECA Study App
//
//  A student's own voice, practising a roleplay or a presentation. Sound files
//  and one small index beside the database, kept out of iCloud and computer
//  backups and out of Glass's own export, so a recording is only ever on the
//  phone that made it. One is turned into words only when the student asks, on the
//  phone, and the words are deleted with it.
//

import Combine
import Foundation

struct Recording: Codable, Identifiable, Equatable {
    let id: UUID
    /// What was being practised: `Recording.roleplay(_:)` or `.prepared(_:)`.
    let subject: String
    let title: String
    let date: Date
    let seconds: Double
    /// How loud it was from start to end, 0...1, to draw it with.
    let peaks: [Float]
    /// How it was spoken, once the student has asked.
    var report: SpeechReport? = nil

    static func roleplay(_ id: UUID) -> String { "roleplay-\(id.uuidString)" }
    static func prepared(_ kind: PreparedEvent.Kind) -> String { "prepared-\(kind.rawValue)" }

    var length: String {
        let whole = Int(seconds.rounded())
        return String(format: "%d:%02d", whole / 60, whole % 60)
    }
}

@MainActor
final class RecordingStore: ObservableObject {
    /// The newest are kept, and an older one is deleted when a new one needs
    /// its place. Ten at the longest length come to about 48 MB.
    static let limit = 10
    static let longestMinutes = 20

    /// Newest first.
    @Published private(set) var all: [Recording] = []

    private let folder: URL

    init(folder: URL) {
        self.folder = folder
        load()
    }

    static var defaultFolder: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        return base.appendingPathComponent("Recordings", isDirectory: true)
    }

    private var indexURL: URL { folder.appendingPathComponent("recordings.json") }

    func url(for id: UUID) -> URL { folder.appendingPathComponent("\(id.uuidString).m4a") }

    func recordings(of subject: String) -> [Recording] { all.filter { $0.subject == subject } }

    /// Makes the folder and says where a new recording goes. Nil if the phone
    /// will not allow it.
    func newFile() -> (id: UUID, url: URL)? {
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            var values = URLResourceValues()
            values.isExcludedFromBackup = true
            var folder = folder
            try folder.setResourceValues(values)
        } catch {
            return nil
        }
        let id = UUID()
        return (id, url(for: id))
    }

    func add(_ recording: Recording) {
        all.insert(recording, at: 0)
        all.sort { $0.date > $1.date }
        for old in all.dropFirst(Self.limit) { removeFile(old.id) }
        all = Array(all.prefix(Self.limit))
        write()
    }

    func attach(_ report: SpeechReport, to id: UUID) {
        guard let index = all.firstIndex(where: { $0.id == id }) else { return }
        all[index].report = report
        write()
    }

    func delete(_ id: UUID) {
        removeFile(id)
        all.removeAll { $0.id == id }
        write()
    }

    func deleteAll() {
        try? FileManager.default.removeItem(at: folder)
        all = []
    }

    func removeFile(_ id: UUID) { try? FileManager.default.removeItem(at: url(for: id)) }

    // MARK: - Files

    private func load() {
        guard let names = try? FileManager.default.contentsOfDirectory(atPath: folder.path) else { return }
        let saved = (try? Data(contentsOf: indexURL)).flatMap { try? JSONDecoder().decode([Recording].self, from: $0) } ?? []
        let files = Set(names.filter { $0.hasSuffix(".m4a") })
        all = saved.filter { files.contains("\($0.id.uuidString).m4a") }.sorted { $0.date > $1.date }
        // A recording cut off when the app was closed has no entry, so nobody
        // could play it or delete it.
        let known = Set(all.map { "\($0.id.uuidString).m4a" })
        for name in files.subtracting(known) {
            try? FileManager.default.removeItem(at: folder.appendingPathComponent(name))
        }
    }

    private func write() {
        guard let data = try? JSONEncoder().encode(all) else { return }
        try? data.write(to: indexURL, options: [.atomic, .completeFileProtectionUnlessOpen])
    }
}
