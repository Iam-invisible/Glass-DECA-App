//
//  ImportExportService.swift
//  LCVI DECA Study App
//
//  Local-only import and backup. Bulk text, CSV and JSON are all parsed
//  on-device; nothing is uploaded anywhere.
//

import CoreData
import Foundation
import UniformTypeIdentifiers

// MARK: - Import results

struct ImportCandidate: Identifiable {
    let id = UUID()
    var question: QuestionData?
    var errors: [String] = []
    /// The text of the stored question this one matches, if any. Only the
    /// text, because the preview shows nothing else and reading whole rows
    /// for a file of 15,000 duplicates is what froze the import.
    var duplicateText: String? = nil
    var sourceLabel: String = ""

    var isImportable: Bool { question != nil && errors.isEmpty }
    var isDuplicate: Bool { duplicateText != nil }
}

struct ImportReport {
    var candidates: [ImportCandidate] = []

    var importable: [ImportCandidate] { candidates.filter { $0.isImportable && !$0.isDuplicate } }
    var duplicates: [ImportCandidate] { candidates.filter { $0.isDuplicate } }
    var invalid: [ImportCandidate] { candidates.filter { !$0.isImportable } }
    var isEmpty: Bool { candidates.isEmpty }
}

// MARK: - Export bundle

struct ExportBundle: Codable {
    /// 2 added exam results, practice, roleplay and Quick Think history,
    /// badge dates and bookmarks on bundled questions, and stopped carrying
    /// the bundled bank. Every field it added is optional, so a 1.0 file
    /// still decodes, and 1.0 ignores what it does not know.
    nonisolated static let currentFormatVersion = 2

    var formatVersion: Int = ExportBundle.currentFormatVersion
    var exportedAt: Date = Date()
    var appVersion: String = "1.0"

    var questions: [QuestionData] = []
    var roleplays: [RoleplayPromptData] = []
    /// Bundled questions the student bookmarked. A backup leaves the bundled
    /// bank out, since the app ships it, so their bookmarks travel as ids.
    var bookmarkedSampleIDs: [UUID]? = nil
    var progress: ProgressExport? = nil
    var settings: SettingsExport? = nil
    /// Nil in a file from before backups held these, which leaves this phone's.
    var concepts: ConceptsExport? = nil

    /// What a student has marked and written outside practice.
    struct ConceptsExport: Codable {
        // Their own, so a restore adds these and takes nothing away.
        var saved: [String]? = nil
        var liked: [String]? = nil
        var notes: [String: [ConceptNote]]? = nil
        /// Ticked boxes on a prepared event's checklist.
        var preparedDone: [String]? = nil
        // Study history, so a restore replaces these.
        var seenAt: [String: Double]? = nil
        var again: [String]? = nil
        var missedFormulas: [String]? = nil
    }

    struct ProgressExport: Codable {
        struct SRExport: Codable {
            var questionID: UUID
            var timesAnswered: Int
            var timesCorrect: Int
            var timesIncorrect: Int
            var consecutiveCorrect: Int
            var lastAnsweredAt: Date?
            var nextReviewAt: Date?
            var intervalDays: Double
            var ease: Double
            var masteryLevel: Int
        }
        struct MistakeExport: Codable {
            var questionID: UUID
            var selectedIndex: Int
            var timesMissed: Int
            var consecutiveCorrect: Int
            var mastered: Bool
            var firstMissedAt: Date?
            var lastMissedAt: Date?
            var cluster: String?
            var correctIndex: Int?
            var masteredAt: Date?
        }
        struct DayExport: Codable {
            var dayKey: String
            var questionsAnswered: Int
            var correctCount: Int
            var goal: Int
            var goalMet: Bool
            var secondsStudied: Double
        }
        struct IndicatorExport: Codable {
            var code: String
            var cluster: String
            var timesAnswered: Int
            var timesCorrect: Int
            var roleplayCount: Int
            var masteryScore: Double
        }
        struct MockExport: Codable {
            var id: UUID
            var date: Date
            var cluster: String
            var questionCount: Int
            var correctCount: Int
            var durationSeconds: Double
            var timed: Bool?
            var timeLimitSeconds: Double?
            var weakTopicsOnly: Bool?
        }
        struct MockResultExport: Codable {
            var id: UUID
            var attemptID: UUID
            var questionID: UUID
            var selectedIndex: Int
            var correctIndex: Int
            var isCorrect: Bool
            var flagged: Bool
            var order: Int
        }
        struct PracticeSessionExport: Codable {
            var id: UUID
            var mode: String?
            var cluster: String?
            var startedAt: Date?
            var endedAt: Date?
            var questionCount: Int
            var correctCount: Int
            var durationSeconds: Double
        }
        struct PracticeAnswerExport: Codable {
            var id: UUID
            var sessionID: UUID?
            var questionID: UUID
            var selectedIndex: Int
            var isCorrect: Bool
            var answeredAt: Date?
            var secondsSpent: Double
            var cluster: String?
            var indicators: String?
            var tags: String?
        }
        struct RoleplayResponseExport: Codable {
            var id: UUID
            var promptID: UUID?
            var date: Date?
            var notes: String?
            var transcript: String?
            var scoresJSON: String?
            var aiFeedback: String?
            var cluster: String?
            var indicators: String?
            var prepSeconds: Double
            var presentSeconds: Double
        }
        struct QuickThinkExport: Codable {
            var id: UUID
            var date: Date?
            var scenarioID: String?
            var scenarioText: String?
            var response: String?
            var feedback: String?
            var cluster: String?
            var secondsSpent: Double
            var usedAI: Bool
        }

        var spacedRepetition: [SRExport] = []
        var mistakes: [MistakeExport] = []
        var days: [DayExport] = []
        var indicators: [IndicatorExport] = []
        var mockExams: [MockExport] = []
        var achievements: [String] = []
        var streak: StreakState = StreakState()

        // Format 2. Nil in a 1.0 file, which is how a restore knows to leave
        // this phone's own copy of each alone rather than erase it.
        var mockResults: [MockResultExport]? = nil
        var practiceSessions: [PracticeSessionExport]? = nil
        var practiceAnswers: [PracticeAnswerExport]? = nil
        var roleplayResponses: [RoleplayResponseExport]? = nil
        var quickThinkSessions: [QuickThinkExport]? = nil
        /// When each badge was earned, so a restored wallet card keeps its
        /// month rather than taking the restore's.
        var achievementDates: [String: Date]? = nil
    }

    struct SettingsExport: Codable {
        var cluster: String
        var dailyGoal: Int
        var remindersEnabled: Bool
        var reminderHour: Int
        var reminderMinute: Int
        var reminderStyle: String
        var appearance: String
        var hapticsEnabled: Bool
        /// Optional so backups from before the strength setting still decode.
        var hapticStrength: String?
        /// Legacy flag retained so backups from the old combined-exam model
        /// remain readable.
        var studiesBusinessCore: Bool?
        /// The exact modern exam track. Optional so older backups decode.
        var studyTrack: String?
        // Format 2, so that "your settings" in the backup's description is
        // every setting outside the Shop.
        var eventCode: String?
        var quickThinkGoal: Int?
        var soundEnabled: Bool?
        var aiEnabled: Bool?
        var aiAutoExplain: Bool?
        var prefersReducedMotion: Bool?
        var prefersSymbolMarks: Bool?
        var prefersPlainBackground: Bool?
        var prefersLargerTapTargets: Bool?
        var appTextSize: String?
        var competitionDate: Date?
        var competitionStage: String?
        var competitionExamDate: Date?
        var entryDueDate: Date?
    }
}

// MARK: - Service

@MainActor
final class ImportExportService {
    private let ctx: NSManagedObjectContext
    private let names = AppModel.entityNames
    private let bank: QuestionBankService

    init(context: NSManagedObjectContext, bank: QuestionBankService) {
        self.ctx = context
        self.bank = bank
    }

    // MARK: - Duplicate lookup

    /// Every stored question's fingerprint, mapped to its text, in one
    /// dictionary fetch. Asking the store once per imported question scanned
    /// the unindexed table each time, and a file holding the bundled bank did
    /// that 15,000 times on the main thread. Reads the saved store (§8.46).
    private func storedFingerprints() -> [String: String] {
        let request = NSFetchRequest<NSDictionary>(entityName: names.question)
        request.resultType = .dictionaryResultType
        request.propertiesToFetch = ["fingerprint", "text"]
        guard let rows = try? ctx.fetch(request) else { return [:] }
        var texts: [String: String] = [:]
        texts.reserveCapacity(rows.count)
        for row in rows {
            guard let fingerprint = row["fingerprint"] as? String,
                  !fingerprint.isEmpty,
                  texts[fingerprint] == nil else { continue }
            texts[fingerprint] = row["text"] as? String ?? ""
        }
        return texts
    }

    /// The stored text this question duplicates, if any.
    private static func duplicateText(of question: QuestionData, in stored: [String: String]) -> String? {
        let fingerprint = question.fingerprint
        return fingerprint.isEmpty ? nil : stored[fingerprint]
    }

    // MARK: - Bulk text format

    /// Parses the app's simple paste format. Blocks are separated by a blank
    /// line or a line of dashes.
    func parseBulkText(_ text: String, defaultCluster: DECACluster) -> ImportReport {
        var report = ImportReport()
        let normalized = text.replacingOccurrences(of: "\r\n", with: "\n")
        let blocks = normalized
            .components(separatedBy: "\n---")
            .flatMap { $0.components(separatedBy: "\n\n") }
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }

        let stored = storedFingerprints()
        for block in blocks {
            report.candidates.append(parseBlock(block, defaultCluster: defaultCluster, stored: stored))
        }
        return report
    }

    private func parseBlock(_ block: String,
                            defaultCluster: DECACluster,
                            stored: [String: String]) -> ImportCandidate {
        var candidate = ImportCandidate()
        candidate.sourceLabel = String(block.prefix(60)).replacingOccurrences(of: "\n", with: " ")

        var questionLines: [String] = []
        var choices: [Int: String] = [:]
        var correctRaw: String?
        var explanation = ""
        var clusterRaw: String?
        var examType: String?
        var difficultyRaw: String?
        var tags: [String] = []
        var indicators: [String] = []

        func value(_ line: String, after prefix: String) -> String {
            String(line.dropFirst(prefix.count)).trimmingCharacters(in: .whitespaces)
        }

        for rawLine in block.components(separatedBy: "\n") {
            let line = rawLine.trimmingCharacters(in: .whitespaces)
            guard !line.isEmpty else { continue }
            let lower = line.lowercased()

            // Answer lines: "A) text", "A. text", "A: text"
            if line.count > 2, let first = line.first,
               "ABCDabcd".contains(first),
               [") ", ". ", ": ", ")", ".", ":"].contains(where: { line.dropFirst().hasPrefix($0) }) {
                let letter = AnswerLetter.from(String(first))
                let body = line.dropFirst()
                    .drop(while: { ").:".contains($0) })
                    .trimmingCharacters(in: .whitespaces)
                if let letter, !body.isEmpty, choices[letter.rawValue] == nil {
                    choices[letter.rawValue] = body
                    continue
                }
            }

            if lower.hasPrefix("correct:")      { correctRaw = value(line, after: "correct:"); continue }
            if lower.hasPrefix("answer:")       { correctRaw = value(line, after: "answer:"); continue }
            if lower.hasPrefix("explanation:")  { explanation = value(line, after: "explanation:"); continue }
            if lower.hasPrefix("cluster:")      { clusterRaw = value(line, after: "cluster:"); continue }
            if lower.hasPrefix("exam:")         { examType = value(line, after: "exam:"); continue }
            if lower.hasPrefix("exam type:")    { examType = value(line, after: "exam type:"); continue }
            if lower.hasPrefix("difficulty:")   { difficultyRaw = value(line, after: "difficulty:"); continue }
            if lower.hasPrefix("tags:") {
                tags = value(line, after: "tags:").components(separatedBy: ",")
                    .map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
                continue
            }
            if lower.hasPrefix("performance indicator:") || lower.hasPrefix("performance indicators:") {
                let prefix = lower.hasPrefix("performance indicators:") ? "performance indicators:" : "performance indicator:"
                indicators = value(line, after: prefix).components(separatedBy: ";")
                    .flatMap { $0.components(separatedBy: ",") }
                    .map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
                continue
            }
            if lower.hasPrefix("pi:") {
                indicators = value(line, after: "pi:").components(separatedBy: ",")
                    .map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
                continue
            }

            questionLines.append(line)
        }

        let questionText = questionLines.joined(separator: " ").trimmingCharacters(in: .whitespaces)

        // Validation
        if questionText.isEmpty { candidate.errors.append("Missing question text") }
        let orderedChoices = (0..<4).map { choices[$0] ?? "" }
        if orderedChoices.contains(where: { $0.isEmpty }) {
            candidate.errors.append("Needs four answer choices (A–D)")
        }
        guard let correctRaw, let letter = AnswerLetter.from(correctRaw) else {
            candidate.errors.append("Missing or unreadable \"Correct:\" line")
            return candidate
        }
        let cluster = DECACluster.from(clusterRaw) ?? defaultCluster
        if clusterRaw != nil && DECACluster.from(clusterRaw) == nil {
            candidate.errors.append("Unknown cluster \"\(clusterRaw ?? "")\"")
        }

        guard candidate.errors.isEmpty else { return candidate }

        let question = QuestionData(
            id: UUID(),
            text: questionText,
            choices: orderedChoices,
            correctIndex: letter.rawValue,
            explanation: explanation,
            cluster: cluster,
            examType: examType ?? cluster.examName,
            difficulty: Difficulty.from(difficultyRaw),
            tags: tags,
            performanceIndicators: indicators,
            isSample: false
        )
        candidate.question = question
        candidate.duplicateText = Self.duplicateText(of: question, in: stored)
        return candidate
    }

    // MARK: - CSV

    /// Expects a header row. Recognised columns: question, a, b, c, d, correct,
    /// explanation, cluster, difficulty, tags, indicators, bookmarked.
    func parseCSV(_ text: String, defaultCluster: DECACluster) -> ImportReport {
        var report = ImportReport()
        let rows = CSVParser.parse(text)
        guard let header = rows.first, rows.count > 1 else {
            var candidate = ImportCandidate()
            candidate.errors = ["The file needs a header row and at least one question row."]
            report.candidates = [candidate]
            return report
        }

        let keys = header.map { $0.lowercased().trimmingCharacters(in: .whitespaces) }
        func index(_ options: [String]) -> Int? {
            for option in options {
                if let i = keys.firstIndex(of: option) { return i }
            }
            return nil
        }

        let qIdx = index(["question", "question text", "text", "prompt"])
        let aIdx = index(["a", "answer a", "choice a", "option a"])
        let bIdx = index(["b", "answer b", "choice b", "option b"])
        let cIdx = index(["c", "answer c", "choice c", "option c"])
        let dIdx = index(["d", "answer d", "choice d", "option d"])
        let correctIdx = index(["correct", "correct answer", "answer", "key"])
        let expIdx = index(["explanation", "rationale"])
        let clusterIdx = index(["cluster", "event", "exam"])
        let diffIdx = index(["difficulty", "level"])
        let tagsIdx = index(["tags", "topic", "topics"])
        let piIdx = index(["indicators", "performance indicator", "performance indicators", "pi"])
        let bookmarkIdx = index(["bookmarked", "bookmark", "saved"])

        let stored = storedFingerprints()
        for (rowNumber, row) in rows.dropFirst().enumerated() {
            guard row.contains(where: { !$0.trimmingCharacters(in: .whitespaces).isEmpty }) else { continue }
            var candidate = ImportCandidate()
            candidate.sourceLabel = "Row \(rowNumber + 2)"

            func field(_ index: Int?) -> String {
                guard let index, row.indices.contains(index) else { return "" }
                return row[index].trimmingCharacters(in: .whitespaces)
            }

            let text = field(qIdx)
            let choices = [field(aIdx), field(bIdx), field(cIdx), field(dIdx)]
            if text.isEmpty { candidate.errors.append("Missing question text") }
            if choices.contains(where: { $0.isEmpty }) { candidate.errors.append("Needs four answer choices") }
            guard let letter = AnswerLetter.from(field(correctIdx)) else {
                candidate.errors.append("Missing or unreadable correct answer")
                report.candidates.append(candidate)
                continue
            }
            let cluster = DECACluster.from(field(clusterIdx)) ?? defaultCluster

            guard candidate.errors.isEmpty else {
                report.candidates.append(candidate)
                continue
            }

            let question = QuestionData(
                id: UUID(),
                text: text,
                choices: choices,
                correctIndex: letter.rawValue,
                explanation: field(expIdx),
                cluster: cluster,
                examType: cluster.examName,
                difficulty: Difficulty.from(field(diffIdx)),
                tags: splitList(field(tagsIdx)),
                performanceIndicators: splitList(field(piIdx)),
                isSample: false,
                isBookmarked: Self.truthy(field(bookmarkIdx))
            )
            candidate.question = question
            candidate.duplicateText = Self.duplicateText(of: question, in: stored)
            report.candidates.append(candidate)
        }
        return report
    }

    private func splitList(_ raw: String) -> [String] {
        raw.components(separatedBy: CharacterSet(charactersIn: ",;|"))
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
    }

    private static func truthy(_ raw: String) -> Bool {
        let value = raw.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
        return ["1", "true", "yes", "y", "saved", "bookmarked"].contains(value)
    }

    // MARK: - JSON

    func parseJSON(_ data: Data, defaultCluster: DECACluster) -> ImportReport {
        var report = ImportReport()
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601

        var questions: [QuestionData] = []
        if let bundle = try? decoder.decode(ExportBundle.self, from: data) {
            questions = bundle.questions
        } else if let plain = try? decoder.decode([QuestionData].self, from: data) {
            questions = plain
        } else {
            var candidate = ImportCandidate()
            candidate.errors = ["This file isn't a recognised question bank export."]
            report.candidates = [candidate]
            return report
        }

        let stored = storedFingerprints()
        for var question in questions {
            var candidate = ImportCandidate()
            candidate.sourceLabel = String(question.text.prefix(60))
            if question.text.isEmpty { candidate.errors.append("Missing question text") }
            if question.choices.count != 4 || question.choices.contains(where: { $0.isEmpty }) {
                candidate.errors.append("Needs four answer choices")
            }
            if !(0...3).contains(question.correctIndex) {
                candidate.errors.append("Correct answer must be A–D")
            }
            question.isSample = false
            guard candidate.errors.isEmpty else {
                report.candidates.append(candidate)
                continue
            }
            candidate.question = question
            candidate.duplicateText = Self.duplicateText(of: question, in: stored)
            report.candidates.append(candidate)
        }
        return report
    }

    // MARK: - Commit

    @discardableResult
    func commit(_ candidates: [ImportCandidate], includeDuplicates: Bool = false) -> Int {
        var inserted = 0
        for candidate in candidates {
            guard var question = candidate.question, candidate.errors.isEmpty else { continue }
            if candidate.isDuplicate && !includeDuplicates { continue }
            question.id = UUID()
            if bank.add(question) { inserted += 1 }
        }
        return inserted
    }

    // MARK: - Export

    /// `includeBundledQuestions` is for the question bank's own export. A
    /// backup passes false: the bundled bank ships with the app and was about
    /// 19 MB of the file, so a backup carries the questions the student added
    /// or edited, and the ids of the bundled ones they bookmarked.
    func makeExport(includeProgress: Bool,
                    includeSettings: Bool,
                    includeBundledQuestions: Bool = true,
                    settings: UserSettings,
                    streak: StreakState) -> ExportBundle {
        var bundle = ExportBundle()
        bundle.appVersion = AppMetadata.shortVersion
        if includeBundledQuestions {
            bundle.questions = bank.allQuestions()
        } else {
            // Oldest first, so a restore adds them in the order they were
            // written and the question bank lists them as it did here.
            bundle.questions = ctx.fetchAll(CDQuestion.self, entity: names.question,
                                            predicate: NSPredicate(format: "isSample == NO"),
                                            sort: [NSSortDescriptor(key: "createdAt", ascending: true)])
                .map(\.asData)
            bundle.bookmarkedSampleIDs = ctx.values(of: "id", entity: names.question, as: UUID.self,
                                                    predicate: NSPredicate(format: "isSample == YES AND isBookmarked == YES"))
        }
        // Every roleplay is bundled; nothing in the app writes one of its own.
        bundle.roleplays = bank.roleplays().filter { !$0.isSample }

        if includeProgress {
            var progress = ExportBundle.ProgressExport()
            progress.spacedRepetition = ctx.fetchAll(CDSRRecord.self, entity: names.srRecord)
                .compactMap { row in
                    guard let id = row.questionID else { return nil }
                    return .init(questionID: id,
                                 timesAnswered: Int(row.timesAnswered),
                                 timesCorrect: Int(row.timesCorrect),
                                 timesIncorrect: Int(row.timesIncorrect),
                                 consecutiveCorrect: Int(row.consecutiveCorrect),
                                 lastAnsweredAt: row.lastAnsweredAt,
                                 nextReviewAt: row.nextReviewAt,
                                 intervalDays: row.intervalDays,
                                 ease: row.ease,
                                 masteryLevel: Int(row.masteryLevel))
                }
            progress.mistakes = ctx.fetchAll(CDMistake.self, entity: names.mistake)
                .compactMap { row in
                    guard let id = row.questionID else { return nil }
                    return .init(questionID: id,
                                 selectedIndex: Int(row.selectedIndex),
                                 timesMissed: Int(row.timesMissed),
                                 consecutiveCorrect: Int(row.consecutiveCorrect),
                                 mastered: row.mastered,
                                 firstMissedAt: row.firstMissedAt,
                                 lastMissedAt: row.lastMissedAt,
                                 cluster: row.cluster,
                                 correctIndex: Int(row.correctIndex),
                                 masteredAt: row.masteredAt)
                }
            progress.days = ctx.fetchAll(CDDailyProgress.self, entity: names.dailyProgress)
                .compactMap { row in
                    guard let key = row.dayKey else { return nil }
                    return .init(dayKey: key,
                                 questionsAnswered: Int(row.questionsAnswered),
                                 correctCount: Int(row.correctCount),
                                 goal: Int(row.goal),
                                 goalMet: row.goalMet,
                                 secondsStudied: row.secondsStudied)
                }
            progress.indicators = ctx.fetchAll(CDPIMastery.self, entity: names.piMastery)
                .compactMap { row in
                    guard let code = row.code else { return nil }
                    return .init(code: code,
                                 cluster: row.cluster ?? "",
                                 timesAnswered: Int(row.timesAnswered),
                                 timesCorrect: Int(row.timesCorrect),
                                 roleplayCount: Int(row.roleplayCount),
                                 masteryScore: row.masteryScore)
                }
            progress.mockExams = ctx.fetchAll(CDMockAttempt.self, entity: names.mockAttempt)
                .compactMap { row in
                    guard let id = row.id else { return nil }
                    return .init(id: id,
                                 date: row.date ?? Date(),
                                 cluster: row.cluster ?? "",
                                 questionCount: Int(row.questionCount),
                                 correctCount: Int(row.correctCount),
                                 durationSeconds: row.durationSeconds,
                                 timed: row.timed,
                                 timeLimitSeconds: row.timeLimitSeconds,
                                 weakTopicsOnly: row.weakTopicsOnly)
                }
            progress.mockResults = ctx.fetchAll(CDMockResult.self, entity: names.mockResult)
                .compactMap { row -> ExportBundle.ProgressExport.MockResultExport? in
                    guard let attemptID = row.attemptID, let questionID = row.questionID else { return nil }
                    return .init(id: row.id ?? UUID(),
                                 attemptID: attemptID,
                                 questionID: questionID,
                                 selectedIndex: Int(row.selectedIndex),
                                 correctIndex: Int(row.correctIndex),
                                 isCorrect: row.isCorrect,
                                 flagged: row.flagged,
                                 order: Int(row.order))
                }
            progress.practiceSessions = ctx.fetchAll(CDPracticeSession.self, entity: names.practiceSession)
                .compactMap { row -> ExportBundle.ProgressExport.PracticeSessionExport? in
                    guard let id = row.id else { return nil }
                    return .init(id: id,
                                 mode: row.mode,
                                 cluster: row.cluster,
                                 startedAt: row.startedAt,
                                 endedAt: row.endedAt,
                                 questionCount: Int(row.questionCount),
                                 correctCount: Int(row.correctCount),
                                 durationSeconds: row.durationSeconds)
                }
            progress.practiceAnswers = ctx.fetchAll(CDPracticeAnswer.self, entity: names.practiceAnswer)
                .compactMap { row -> ExportBundle.ProgressExport.PracticeAnswerExport? in
                    guard let questionID = row.questionID else { return nil }
                    return .init(id: row.id ?? UUID(),
                                 sessionID: row.sessionID,
                                 questionID: questionID,
                                 selectedIndex: Int(row.selectedIndex),
                                 isCorrect: row.isCorrect,
                                 answeredAt: row.answeredAt,
                                 secondsSpent: row.secondsSpent,
                                 cluster: row.cluster,
                                 indicators: row.indicators,
                                 tags: row.tags)
                }
            progress.roleplayResponses = ctx.fetchAll(CDRoleplayResponse.self, entity: names.roleplayResponse)
                .compactMap { row -> ExportBundle.ProgressExport.RoleplayResponseExport? in
                    guard let id = row.id else { return nil }
                    return .init(id: id,
                                 promptID: row.promptID,
                                 date: row.date,
                                 notes: row.notes,
                                 transcript: row.transcript,
                                 scoresJSON: row.scoresJSON,
                                 aiFeedback: row.aiFeedback,
                                 cluster: row.cluster,
                                 indicators: row.indicators,
                                 prepSeconds: row.prepSeconds,
                                 presentSeconds: row.presentSeconds)
                }
            progress.quickThinkSessions = ctx.fetchAll(CDQuickThinkSession.self, entity: names.quickThink)
                .compactMap { row -> ExportBundle.ProgressExport.QuickThinkExport? in
                    guard let id = row.id else { return nil }
                    return .init(id: id,
                                 date: row.date,
                                 scenarioID: row.scenarioID,
                                 scenarioText: row.scenarioText,
                                 response: row.response,
                                 feedback: row.feedback,
                                 cluster: row.cluster,
                                 secondsSpent: row.secondsSpent,
                                 usedAI: row.usedAI)
                }
            // Badges the unlock code granted stay out. The code can grant
            // them again, and a restore on this phone must leave them where
            // GLASSRESET can still find them.
            let granted = Set(settings.promoAchievementCodes)
            var earnedDates: [String: Date] = [:]
            for row in ctx.fetchAll(CDAchievementRecord.self, entity: names.achievement) {
                guard let code = row.code, let date = row.unlockedAt, !granted.contains(code) else { continue }
                earnedDates[code] = min(date, earnedDates[code] ?? date)
            }
            progress.achievements = earnedDates.keys.sorted()
            progress.achievementDates = earnedDates
            progress.streak = streak
            bundle.progress = progress
            bundle.concepts = .init(saved: settings.savedConceptIDs.sorted(),
                                    liked: settings.likedConceptIDs.sorted(),
                                    notes: settings.conceptNotes,
                                    preparedDone: settings.preparedDoneIDs.sorted(),
                                    seenAt: settings.conceptSeenAt,
                                    again: settings.againConceptIDs.sorted(),
                                    missedFormulas: settings.missedFormulaIDs.sorted())
        }

        if includeSettings {
            bundle.settings = .init(cluster: settings.cluster.rawValue,
                                    dailyGoal: settings.dailyGoal,
                                    remindersEnabled: settings.remindersEnabled,
                                    reminderHour: settings.reminderHour,
                                    reminderMinute: settings.reminderMinute,
                                    reminderStyle: settings.reminderStyleRaw,
                                    appearance: settings.appearanceRaw,
                                    hapticsEnabled: settings.hapticsEnabled,
                                    hapticStrength: settings.hapticStrengthRaw,
                                    studiesBusinessCore: settings.studiesBusinessCore,
                                    studyTrack: settings.track.storageID,
                                    eventCode: settings.eventCode,
                                    quickThinkGoal: settings.quickThinkGoal,
                                    soundEnabled: settings.soundEnabled,
                                    aiEnabled: settings.aiEnabled,
                                    aiAutoExplain: settings.aiAutoExplain,
                                    prefersReducedMotion: settings.prefersReducedMotion,
                                    prefersSymbolMarks: settings.prefersSymbolMarks,
                                    prefersPlainBackground: settings.prefersPlainBackground,
                                    prefersLargerTapTargets: settings.prefersLargerTapTargets,
                                    appTextSize: settings.appTextSizeRaw,
                                    competitionDate: settings.competitionDate,
                                    competitionStage: settings.competitionStage.rawValue,
                                    competitionExamDate: settings.competitionExamDate,
                                    entryDueDate: settings.entryDueDate)
        }
        return bundle
    }

    /// Writes the export to a temporary file and returns its URL for sharing.
    func writeExportFile(_ bundle: ExportBundle) -> URL? {
        let encoder = JSONEncoder()
        // Not pretty-printed: nobody reads a backup by eye, and the
        // indentation was a large share of the file.
        encoder.outputFormatting = [.sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        guard let data = try? encoder.encode(bundle) else { return nil }

        // A file with no study history in it is the question bank's export,
        // named for what it holds so it is not mistaken for a backup.
        let prefix = bundle.progress == nil ? "Glass-Questions" : "Glass-Backup"
        let name = "\(prefix)-\(Date().dayKey).json"
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(name)
        do {
            try data.write(to: url, options: .atomic)
            return url
        } catch {
            NSLog("Export write failed: \(error.localizedDescription)")
            return nil
        }
    }

    /// Exports just the question bank as CSV.
    func writeCSVFile() -> URL? {
        var lines = ["question,a,b,c,d,correct,explanation,cluster,difficulty,tags,indicators,bookmarked"]
        for q in bank.allQuestions() {
            let fields = [
                q.text,
                q.choices.indices.contains(0) ? q.choices[0] : "",
                q.choices.indices.contains(1) ? q.choices[1] : "",
                q.choices.indices.contains(2) ? q.choices[2] : "",
                q.choices.indices.contains(3) ? q.choices[3] : "",
                q.correctLetter,
                q.explanation,
                q.cluster.displayName,
                q.difficulty.title,
                q.tags.joined(separator: ";"),
                q.performanceIndicators.joined(separator: ";"),
                q.isBookmarked ? "yes" : "no"
            ]
            lines.append(fields.map(CSVParser.escape).joined(separator: ","))
        }
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("Glass-Questions-\(Date().dayKey).csv")
        do {
            try lines.joined(separator: "\n").write(to: url, atomically: true, encoding: .utf8)
            return url
        } catch {
            return nil
        }
    }

    // MARK: - Reading picked files

    enum FileReadError: Error {
        case unreadable
        case tooLarge
    }

    /// A backup is a few megabytes, and a 1.0 backup carrying the whole
    /// bundled bank was about 19. A file far past that is not a Glass file,
    /// and reading it would hold all of it in memory on a 2 GB phone.
    static let backupSizeLimit = 60 * 1_024 * 1_024
    /// The whole bank exported as JSON is about 19 MB.
    static let questionFileSizeLimit = 40 * 1_024 * 1_024

    /// Reads a file the student picked, refusing one over `limit` before any
    /// of it is loaded where the size is known, and after mapping it where
    /// it is not, which some file providers do not report.
    static func readPickedFile(_ url: URL, limit: Int) -> Result<Data, FileReadError> {
        if let size = try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize, size > limit {
            return .failure(.tooLarge)
        }
        guard let data = try? Data(contentsOf: url, options: .mappedIfSafe) else {
            return .failure(.unreadable)
        }
        guard data.count <= limit else { return .failure(.tooLarge) }
        return .success(data)
    }

    /// Deletes the files the exports left in the temporary folder, for Erase
    /// everything. iOS empties that folder on its own schedule, and a backup
    /// holds the student's whole history.
    static func removeExportFiles() {
        let fm = FileManager.default
        guard let files = try? fm.contentsOfDirectory(at: fm.temporaryDirectory,
                                                      includingPropertiesForKeys: nil) else { return }
        for file in files {
            let name = file.lastPathComponent
            guard name.hasPrefix("Glass-Backup-") || name.hasPrefix("Glass-Questions-") else { continue }
            try? fm.removeItem(at: file)
        }
    }

    // MARK: - Restore

    /// What a restore did, so the message after it can say exactly that.
    struct RestoreSummary {
        var restoredProgress = false
        var restoredSettings = false
        var questionsAdded = 0
        /// Bundled questions the student had edited, put back in their words.
        var questionsUpdated = 0
        var bookmarksAdded = 0
        var notesAdded = 0
    }

    enum RestoreFailure: Error {
        /// A file from a later format, which this build would half-read.
        case newerFormat
        /// The replacement could not be saved; nothing was changed.
        case saveFailed
    }

    /// Restores a backup. Study history in the file replaces this phone's, in
    /// one save, so a file that cannot be saved changes nothing. Questions and
    /// bookmarks are added to what is here, and badges are added to rather
    /// than replaced.
    ///
    /// Every number is clamped and every key de-duplicated on the way in. A
    /// genuine export never needs it, but a hand-edited or damaged file could
    /// otherwise trap in `Int32(_:)`, give Progress a mastery score it crashes
    /// on, hand the calendar a streak of two billion days to walk, or give the
    /// store two rows for one day, which traps the dictionaries built from
    /// them every time Progress opens.
    func restore(_ bundle: ExportBundle,
                 settings: UserSettings,
                 streakStore: StreakStore) -> Result<RestoreSummary, RestoreFailure> {
        guard bundle.formatVersion <= ExportBundle.currentFormatVersion else {
            return .failure(.newerFormat)
        }
        // So a failed save below rolls back the restore and nothing else.
        if ctx.hasChanges { try? ctx.save() }

        var summary = RestoreSummary()
        if let progress = bundle.progress {
            let restoredCodes = replaceProgress(with: progress)
            do {
                try ctx.save()
            } catch {
                NSLog("Restore save failed: \(error.localizedDescription)")
                ctx.rollback()
                return .failure(.saveFailed)
            }
            streakStore.replace(with: Self.sanitized(progress.streak))
            // The file vouches for these, so GLASSRESET must not take them back.
            settings.promoAchievementCodes.removeAll { restoredCodes.contains($0) }
            summary.restoredProgress = true
        }
        if let concepts = bundle.concepts {
            summary.notesAdded = Self.apply(concepts, to: settings)
        }
        if let exported = bundle.settings {
            applySettings(exported, to: settings)
            summary.restoredSettings = true
        }
        mergeQuestions(from: bundle, into: &summary)
        return .success(summary)
    }

    /// Adds the student's questions and bookmarks from the file. Bundled
    /// questions themselves are this build's to supply: a 1.0 file carries
    /// its whole bank, and one this build no longer ships stays out.
    private func mergeQuestions(from bundle: ExportBundle, into summary: inout RestoreSummary) {
        let existingIDs = Set(ctx.values(of: "id", entity: names.question, as: UUID.self))
        var seen = Set<UUID>()
        var edited: [QuestionData] = []
        for var question in bundle.questions {
            // 1.0 kept an edited bundled question marked as bundled and
            // dropped its per-choice lines, which every bundled question
            // carries. `refreshSampleContent` tells them apart the same way.
            if question.isSample && question.choiceRationales.isEmpty { question.isSample = false }
            guard !question.isSample, seen.insert(question.id).inserted else { continue }
            // Checked before `bank.add` sanitises it: sanitising pads a
            // missing choice and clamps the answer, which would let a damaged
            // question through with the wrong answer marked correct.
            guard question.isStructurallyValid else { continue }
            if existingIDs.contains(question.id) {
                edited.append(question)
            } else if bank.add(question) {
                summary.questionsAdded += 1
            }
        }

        // A bundled question the student edited keeps the bundled id, so it
        // is already here in its original wording. The file's version wins,
        // but only over an unedited bundled row: a question the student has
        // written or changed on this phone since the backup is newer than the
        // file, and a restore that says it adds questions must not undo it.
        if !edited.isEmpty {
            var rows: [UUID: CDQuestion] = [:]
            for row in ctx.fetchAll(CDQuestion.self, entity: names.question,
                                    predicate: NSPredicate(format: "id IN %@", edited.map(\.id))) {
                if let id = row.id, rows[id] == nil { rows[id] = row }
            }
            for question in edited {
                guard let row = rows[question.id], row.isSample else { continue }
                let local = row.asData
                guard !Self.sameContent(local, question.sanitized()) else { continue }
                var incoming = question
                incoming.isBookmarked = local.isBookmarked || question.isBookmarked
                if bank.update(incoming) { summary.questionsUpdated += 1 }
            }
        }

        // Added, never cleared. A 1.0 file marks every bundled question
        // either way; a later one lists only the bookmarked ids.
        var bookmarkIDs = Set(bundle.bookmarkedSampleIDs ?? [])
        for question in bundle.questions where question.isBookmarked {
            bookmarkIDs.insert(question.id)
        }
        guard !bookmarkIDs.isEmpty else { return }
        let unmarked = ctx.fetchAll(CDQuestion.self, entity: names.question,
                                    predicate: NSPredicate(format: "isBookmarked == NO AND id IN %@",
                                                           Array(bookmarkIDs)))
        guard !unmarked.isEmpty else { return }
        for row in unmarked { row.isBookmarked = true }
        do {
            try ctx.save()
            summary.bookmarksAdded = unmarked.count
        } catch {
            ctx.rollback()
        }
    }

    private static func sameContent(_ a: QuestionData, _ b: QuestionData) -> Bool {
        guard a.text == b.text, a.choices == b.choices, a.correctIndex == b.correctIndex else { return false }
        guard a.explanation == b.explanation, a.choiceRationales == b.choiceRationales else { return false }
        guard a.cluster == b.cluster, a.difficulty == b.difficulty else { return false }
        return a.tags == b.tags && a.performanceIndicators == b.performanceIndicators
    }

    /// Stages the file's study history in the context without saving it, and
    /// returns the badge codes it restored.
    private func replaceProgress(with progress: ExportBundle.ProgressExport) -> Set<String> {
        var seenQuestions = Set<UUID>()
        for row in ctx.fetchAll(CDSRRecord.self, entity: names.srRecord) { ctx.delete(row) }
        for record in progress.spacedRepetition {
            guard seenQuestions.insert(record.questionID).inserted else { continue }
            let answered = Self.count(record.timesAnswered)
            let row = ctx.insert(CDSRRecord.self, entity: names.srRecord)
            row.questionID = record.questionID
            row.timesAnswered = answered
            row.timesCorrect = min(Self.count(record.timesCorrect), answered)
            row.timesIncorrect = min(Self.count(record.timesIncorrect), answered)
            row.consecutiveCorrect = min(Self.count(record.consecutiveCorrect), answered)
            row.lastAnsweredAt = record.lastAnsweredAt
            row.nextReviewAt = record.nextReviewAt
            // The bounds `SpacedRepetitionService` keeps to.
            row.intervalDays = Self.bounded(record.intervalDays, 0...120)
            row.ease = Self.bounded(record.ease, 1.3...2.8, fallback: 2.5)
            row.masteryLevel = Int32(min(max(record.masteryLevel, 0), MasteryBand.mastered.rawValue))
        }

        seenQuestions.removeAll()
        for row in ctx.fetchAll(CDMistake.self, entity: names.mistake) { ctx.delete(row) }
        for record in progress.mistakes {
            guard seenQuestions.insert(record.questionID).inserted else { continue }
            let row = ctx.insert(CDMistake.self, entity: names.mistake)
            row.questionID = record.questionID
            row.selectedIndex = Int32(min(max(record.selectedIndex, 0), 3))
            row.correctIndex = Int32(min(max(record.correctIndex ?? 0, 0), 3))
            row.timesMissed = Self.count(record.timesMissed)
            row.consecutiveCorrect = Self.count(record.consecutiveCorrect)
            row.mastered = record.mastered
            row.masteredAt = record.mastered ? record.masteredAt : nil
            row.firstMissedAt = record.firstMissedAt
            row.lastMissedAt = record.lastMissedAt
            row.cluster = Self.capped(record.cluster, 64)
        }

        var seenDays = Set<String>()
        for row in ctx.fetchAll(CDDailyProgress.self, entity: names.dailyProgress) { ctx.delete(row) }
        for record in progress.days {
            // Keyed again from the parsed date, so two spellings of one day
            // cannot become two rows.
            guard let date = DayKey.date(from: record.dayKey) else { continue }
            let key = DayKey.key(for: date)
            guard seenDays.insert(key).inserted else { continue }
            let answered = Self.count(record.questionsAnswered)
            let row = ctx.insert(CDDailyProgress.self, entity: names.dailyProgress)
            row.dayKey = key
            row.date = date
            row.questionsAnswered = answered
            row.correctCount = min(Self.count(record.correctCount), answered)
            row.goal = Int32(min(max(record.goal, 1), 100))
            row.goalMet = record.goalMet
            row.secondsStudied = Self.bounded(record.secondsStudied, 0...86_400)
        }

        let seeds = Dictionary(SeedIndicators.all.map { ($0.code, $0) },
                               uniquingKeysWith: { first, _ in first })
        var seenCodes = Set<String>()
        for row in ctx.fetchAll(CDPIMastery.self, entity: names.piMastery) { ctx.delete(row) }
        for record in progress.indicators {
            let code = record.code.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !code.isEmpty, code.count <= InputLimits.indicatorCode,
                  seenCodes.insert(code).inserted else { continue }
            let answered = Self.count(record.timesAnswered)
            let correct = min(Self.count(record.timesCorrect), answered)
            let roleplays = Self.count(record.roleplayCount)
            let row = ctx.insert(CDPIMastery.self, entity: names.piMastery)
            row.code = code
            row.text = seeds[code]?.text ?? code
            row.cluster = seeds[code]?.cluster.rawValue ?? Self.capped(record.cluster, 64)
            row.timesAnswered = answered
            row.timesCorrect = correct
            row.roleplayCount = roleplays
            // Worked out from the counts, as every answer does, rather than
            // read: a stored score the counts do not support is what Progress
            // would otherwise sort first and crash on.
            row.masteryScore = PerformanceIndicatorService.score(answered: Int(answered),
                                                                 correct: Int(correct),
                                                                 roleplays: Int(roleplays))
        }
        // The seed gives every bundled indicator a row, so Progress can show
        // one as not started. A file from before an indicator existed would
        // leave it with none, and the seed no longer runs on every launch.
        for pi in SeedIndicators.all where !seenCodes.contains(pi.code) {
            let row = ctx.insert(CDPIMastery.self, entity: names.piMastery)
            row.code = pi.code
            row.text = pi.text
            row.cluster = pi.cluster.rawValue
            row.masteryScore = 0
        }

        var attemptIDs = Set<UUID>()
        for row in ctx.fetchAll(CDMockAttempt.self, entity: names.mockAttempt) { ctx.delete(row) }
        for record in progress.mockExams {
            guard attemptIDs.insert(record.id).inserted else { continue }
            let questions = Self.count(record.questionCount)
            let row = ctx.insert(CDMockAttempt.self, entity: names.mockAttempt)
            row.id = record.id
            row.date = record.date
            row.cluster = Self.capped(record.cluster, 64)
            row.questionCount = questions
            row.correctCount = min(Self.count(record.correctCount), questions)
            row.durationSeconds = Self.bounded(record.durationSeconds, 0...86_400)
            row.timed = record.timed ?? false
            row.timeLimitSeconds = Self.bounded(record.timeLimitSeconds ?? 0, 0...86_400)
            row.weakTopicsOnly = record.weakTopicsOnly ?? false
        }
        if let results = progress.mockResults {
            for row in ctx.fetchAll(CDMockResult.self, entity: names.mockResult) { ctx.delete(row) }
            var seenResults = Set<UUID>()
            for record in results where attemptIDs.contains(record.attemptID) {
                guard seenResults.insert(record.id).inserted else { continue }
                let selected = min(max(record.selectedIndex, -1), 3)
                let correct = min(max(record.correctIndex, 0), 3)
                let row = ctx.insert(CDMockResult.self, entity: names.mockResult)
                row.id = record.id
                row.attemptID = record.attemptID
                row.questionID = record.questionID
                row.selectedIndex = Int32(selected)
                row.correctIndex = Int32(correct)
                row.isCorrect = selected == correct
                row.flagged = record.flagged
                row.order = Self.count(record.order)
            }
        } else {
            // A 1.0 file has the attempts and not their answers. This phone's
            // answers are kept for any attempt the file also has, so its review
            // still opens; the rest belong to attempts that are gone.
            for row in ctx.fetchAll(CDMockResult.self, entity: names.mockResult) {
                let kept = row.attemptID.map { attemptIDs.contains($0) } ?? false
                if !kept { ctx.delete(row) }
            }
        }

        if let sessions = progress.practiceSessions {
            var seen = Set<UUID>()
            for row in ctx.fetchAll(CDPracticeSession.self, entity: names.practiceSession) { ctx.delete(row) }
            for record in sessions {
                guard seen.insert(record.id).inserted else { continue }
                let questions = Self.count(record.questionCount)
                let row = ctx.insert(CDPracticeSession.self, entity: names.practiceSession)
                row.id = record.id
                row.mode = Self.capped(record.mode, 64)
                row.cluster = Self.capped(record.cluster, 64)
                row.startedAt = record.startedAt
                row.endedAt = record.endedAt
                row.questionCount = questions
                row.correctCount = min(Self.count(record.correctCount), questions)
                row.durationSeconds = Self.bounded(record.durationSeconds, 0...86_400)
            }
        }
        if let answers = progress.practiceAnswers {
            var seen = Set<UUID>()
            for row in ctx.fetchAll(CDPracticeAnswer.self, entity: names.practiceAnswer) { ctx.delete(row) }
            for record in answers {
                guard seen.insert(record.id).inserted else { continue }
                let row = ctx.insert(CDPracticeAnswer.self, entity: names.practiceAnswer)
                row.id = record.id
                row.sessionID = record.sessionID
                row.questionID = record.questionID
                row.selectedIndex = Int32(min(max(record.selectedIndex, -1), 3))
                row.isCorrect = record.isCorrect
                row.answeredAt = record.answeredAt
                row.secondsSpent = Self.bounded(record.secondsSpent, 0...86_400)
                row.cluster = Self.capped(record.cluster, 64)
                row.indicators = Self.capped(record.indicators, 1_000)
                row.tags = Self.capped(record.tags, 1_000)
            }
        }
        if let responses = progress.roleplayResponses {
            var seen = Set<UUID>()
            for row in ctx.fetchAll(CDRoleplayResponse.self, entity: names.roleplayResponse) { ctx.delete(row) }
            for record in responses {
                guard seen.insert(record.id).inserted else { continue }
                let row = ctx.insert(CDRoleplayResponse.self, entity: names.roleplayResponse)
                row.id = record.id
                row.promptID = record.promptID
                row.date = record.date
                row.notes = Self.capped(record.notes, InputLimits.restoredText)
                row.transcript = Self.capped(record.transcript, InputLimits.restoredText)
                row.aiFeedback = Self.capped(record.aiFeedback, InputLimits.restoredText)
                row.cluster = Self.capped(record.cluster, 64)
                row.indicators = Self.capped(record.indicators, 1_000)
                row.prepSeconds = Self.bounded(record.prepSeconds, 0...86_400)
                row.presentSeconds = Self.bounded(record.presentSeconds, 0...86_400)
                // Through the rubric, which also works the average out again.
                row.setScores(Self.rubricScores(from: record.scoresJSON))
            }
        }
        if let sessions = progress.quickThinkSessions {
            var seen = Set<UUID>()
            for row in ctx.fetchAll(CDQuickThinkSession.self, entity: names.quickThink) { ctx.delete(row) }
            for record in sessions {
                guard seen.insert(record.id).inserted else { continue }
                let row = ctx.insert(CDQuickThinkSession.self, entity: names.quickThink)
                row.id = record.id
                row.date = record.date
                row.scenarioID = Self.capped(record.scenarioID, 200)
                row.scenarioText = Self.capped(record.scenarioText, InputLimits.restoredText)
                row.response = Self.capped(record.response, InputLimits.restoredText)
                row.feedback = Self.capped(record.feedback, InputLimits.restoredText)
                row.cluster = Self.capped(record.cluster, 64)
                row.secondsSpent = Self.bounded(record.secondsSpent, 0...86_400)
                row.usedAI = record.usedAI
            }
        }

        // Added to rather than replaced. A badge on this phone keeps its row
        // and its date, so restoring an older file never takes one away, and
        // the next session never pays for one a second time because the file
        // did not list it.
        var restoredCodes = Set<String>()
        for code in progress.achievements where AchievementService.definition(code: code) != nil {
            restoredCodes.insert(code)
        }
        var rows: [String: CDAchievementRecord] = [:]
        for row in ctx.fetchAll(CDAchievementRecord.self, entity: names.achievement) {
            if let code = row.code { rows[code] = row }
        }
        let now = Date()
        for code in restoredCodes {
            let earned = min(progress.achievementDates?[code] ?? now, now)
            if let row = rows[code] {
                row.unlockedAt = min(row.unlockedAt ?? earned, earned)
            } else {
                let row = ctx.insert(CDAchievementRecord.self, entity: names.achievement)
                row.code = code
                row.unlockedAt = earned
            }
        }
        return restoredCodes
    }

    /// Adds the student's own marks and notes, and replaces what is study
    /// history. Ids this build does not know are dropped. Returns how many
    /// notes were new.
    private static func apply(_ exported: ExportBundle.ConceptsExport, to settings: UserSettings) -> Int {
        let concepts = Set(ConceptLibrary.all.map(\.id))
        if let ids = exported.saved { settings.savedConceptIDs.formUnion(concepts.intersection(ids)) }
        if let ids = exported.liked { settings.likedConceptIDs.formUnion(concepts.intersection(ids)) }
        if let ids = exported.preparedDone {
            let checks = Set(PreparedEvent.all.flatMap(\.checks).map(\.id))
            settings.preparedDoneIDs.formUnion(checks.intersection(ids))
        }

        var added = 0
        if let notes = exported.notes {
            var merged = settings.conceptNotes
            // Across every concept, because the lists identify notes by id.
            var known = Set(merged.values.joined().map(\.id))
            for (concept, list) in notes where concepts.contains(concept) {
                var kept = merged[concept] ?? []
                for note in list {
                    let text = String(note.text.trimmingCharacters(in: .whitespacesAndNewlines)
                        .prefix(ConceptNote.maxLength))
                    guard !text.isEmpty, known.insert(note.id).inserted else { continue }
                    kept.append(ConceptNote(id: note.id, text: text, createdAt: min(note.createdAt, Date())))
                    added += 1
                }
                merged[concept] = kept.isEmpty ? nil : kept.sorted { $0.createdAt < $1.createdAt }
            }
            if added > 0 { settings.conceptNotes = merged }
        }

        if let seen = exported.seenAt {
            // A time in the future would keep a concept at the back of the feed.
            let now = Date().timeIntervalSince1970
            settings.conceptSeenAt = seen.filter { concepts.contains($0.key) }
                .mapValues { bounded($0, 0...now) }
        }
        if let ids = exported.again { settings.againConceptIDs = concepts.intersection(ids) }
        if let ids = exported.missedFormulas {
            settings.missedFormulaIDs = Set(Formula.all.map(\.id)).intersection(ids)
        }
        return added
    }

    private func applySettings(_ exported: ExportBundle.SettingsExport, to settings: UserSettings) {
        if let cluster = DECACluster(rawValue: exported.cluster) { settings.cluster = cluster }
        if let exportedTrack = StudyTrack.from(exported.studyTrack) {
            settings.track = exportedTrack
        } else {
            // Older builds only had one all-cluster flag; `true` migrates to
            // the Ontario Prepared track that option was meant to describe.
            settings.studiesBusinessCore = exported.studiesBusinessCore ?? false
        }
        if let code = exported.eventCode {
            // A code this catalogue cannot resolve would reach the widget as
            // a bare chip.
            settings.eventCode = DECAEvents.event(forCode: code) == nil ? "" : code
        }
        // An event belongs to a cluster, so one picked during this phone's
        // setup must not outlive a restore to a different one.
        if let event = settings.event {
            let fits: Bool
            if let cluster = settings.selectionCluster {
                fits = event.cluster == cluster
            } else {
                fits = event.recommendedStudyTrack == settings.track
            }
            if !fits { settings.eventCode = "" }
        }
        // Held to what the Settings controls allow.
        settings.dailyGoal = min(max(exported.dailyGoal, 1), 100)
        if let goal = exported.quickThinkGoal {
            settings.quickThinkGoal = min(max(goal, 1), 10)
        }
        settings.remindersEnabled = exported.remindersEnabled
        settings.reminderHour = min(max(exported.reminderHour, 0), 23)
        settings.reminderMinute = min(max(exported.reminderMinute, 0), 59)
        if let style = ReminderStyle(rawValue: exported.reminderStyle) {
            settings.reminderStyle = style
        }
        if let appearance = AppearanceMode(rawValue: exported.appearance) {
            settings.appearance = appearance
        }
        settings.hapticsEnabled = exported.hapticsEnabled
        if let raw = exported.hapticStrength, let strength = HapticStrength(rawValue: raw) {
            settings.hapticStrength = strength
        }
        if let value = exported.soundEnabled { settings.soundEnabled = value }
        if let value = exported.aiEnabled { settings.aiEnabled = value }
        if let value = exported.aiAutoExplain { settings.aiAutoExplain = value }
        if let value = exported.prefersReducedMotion { settings.prefersReducedMotion = value }
        if let value = exported.prefersSymbolMarks { settings.prefersSymbolMarks = value }
        if let value = exported.prefersPlainBackground { settings.prefersPlainBackground = value }
        if let value = exported.prefersLargerTapTargets { settings.prefersLargerTapTargets = value }
        if let raw = exported.appTextSize, let size = AppTextSize(rawValue: raw) {
            settings.appTextSize = size
        }
        // Only a backup that holds a date sets one. An older file says
        // nothing about it, and must not clear the one on this phone.
        if let date = exported.competitionDate {
            settings.competitionDate = date
            settings.competitionStage = exported.competitionStage.flatMap(CompetitionStage.init) ?? .regionals
            settings.competitionExamDate = exported.competitionExamDate
            settings.entryDueDate = exported.entryDueDate
        }
    }

    // MARK: - Restore bounds

    /// A count from a file: never negative, and never large enough to trap
    /// in `Int32(_:)`.
    private static func count(_ value: Int) -> Int32 {
        Int32(clamping: max(0, value))
    }

    /// A duration or interval from a file: finite and inside `range`.
    private static func bounded(_ value: Double,
                                _ range: ClosedRange<Double>,
                                fallback: Double = 0) -> Double {
        value.isFinite ? min(max(value, range.lowerBound), range.upperBound) : fallback
    }

    private static func capped(_ text: String?, _ limit: Int) -> String? {
        guard let text, text.count > limit else { return text }
        return String(text.prefix(limit))
    }

    /// Scores from a file, kept to the rubric's categories and its 1 to 5.
    private static func rubricScores(from json: String?) -> [RubricCategory: Int] {
        guard let data = json?.data(using: .utf8),
              let raw = try? JSONDecoder().decode([String: Int].self, from: data) else { return [:] }
        var scores: [RubricCategory: Int] = [:]
        for (key, value) in raw {
            if let category = RubricCategory(rawValue: key) { scores[category] = min(max(value, 1), 5) }
        }
        return scores
    }

    /// Ten years of days. The calendar walks a streak a day at a time, so a
    /// streak of two billion days would hang Progress.
    private static let longestStreak = 3_660

    private static func sanitized(_ streak: StreakState) -> StreakState {
        var state = streak
        let limit = longestStreak
        if let key = state.lastCompletedDayKey, DayKey.date(from: key) == nil {
            state.lastCompletedDayKey = nil
        }
        // A run needs a last day to run to.
        state.current = state.lastCompletedDayKey == nil ? 0 : min(max(state.current, 0), limit)
        state.longest = min(max(state.longest, state.current), limit)
        state.freezes = min(max(state.freezes, 0), StreakRules.maxFreezes)
        state.freezesEarnedTotal = min(max(state.freezesEarnedTotal, 0), limit)
        var frozen = Set<String>()
        for key in state.frozenDayKeys where DayKey.date(from: key) != nil { frozen.insert(key) }
        state.frozenDayKeys = Array(frozen.sorted().suffix(limit))
        return state
    }
}

// MARK: - Minimal CSV parser

enum CSVParser {
    /// Handles quoted fields, escaped quotes and embedded newlines.
    static func parse(_ text: String) -> [[String]] {
        var rows: [[String]] = []
        var row: [String] = []
        var field = String.UnicodeScalarView()
        var inQuotes = false

        // Walked as Unicode scalars in place. It used to copy the text into
        // an array of Characters, which at 16 bytes each cost sixteen times
        // the file: a spreadsheet export could reach a gigabyte and the app
        // would be killed with no message.
        let scalars = text.replacingOccurrences(of: "\r\n", with: "\n").unicodeScalars
        var i = scalars.startIndex

        while i < scalars.endIndex {
            let ch = scalars[i]
            let next = scalars.index(after: i)
            if inQuotes {
                if ch == "\"" {
                    if next < scalars.endIndex && scalars[next] == "\"" {
                        field.append("\"")
                        i = scalars.index(after: next)
                        continue
                    }
                    inQuotes = false
                } else {
                    field.append(ch)
                }
            } else {
                switch ch {
                case "\"":
                    inQuotes = true
                case ",":
                    row.append(String(field))
                    field = String.UnicodeScalarView()
                case "\n":
                    row.append(String(field))
                    rows.append(row)
                    row = []
                    field = String.UnicodeScalarView()
                default:
                    field.append(ch)
                }
            }
            i = next
        }
        if !field.isEmpty || !row.isEmpty {
            row.append(String(field))
            rows.append(row)
        }
        return rows.filter { !$0.allSatisfy { $0.trimmingCharacters(in: .whitespaces).isEmpty } }
    }

    static func escape(_ value: String) -> String {
        if value.contains(",") || value.contains("\"") || value.contains("\n") {
            return "\"" + value.replacingOccurrences(of: "\"", with: "\"\"") + "\""
        }
        return value
    }
}
