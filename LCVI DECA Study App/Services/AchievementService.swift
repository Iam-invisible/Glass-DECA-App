//
//  AchievementService.swift
//  LCVI DECA Study App
//
//  Evaluates achievement rules against a snapshot of local study stats.
//

import CoreData
import Foundation
import SwiftUI

/// How hard an achievement is to earn. Rarer tiers pay more coins
/// (`CoinRate.achievement(_:)`) and are drawn with more pips.
///
/// **Not colour-coded the way games do it**, on purpose: grey, green, blue,
/// purple and orange would put green beside correct-answer green and orange
/// beside the streak flame, which §5a spent a whole pass keeping apart. The
/// tier is carried by its name and by a pip ladder, one to five, which also
/// reads without colour. Colour follows the old rule: the accent below Rare,
/// `emphasis` from Rare up.
enum AchievementTier: Int, CaseIterable, Comparable, Identifiable {
    case common = 1, uncommon, rare, epic, legendary

    var id: Int { rawValue }

    var title: String {
        switch self {
        case .common:    return "Common"
        case .uncommon:  return "Uncommon"
        case .rare:      return "Rare"
        case .epic:      return "Epic"
        case .legendary: return "Legendary"
        }
    }

    var tint: Color { self >= .rare ? Palette.emphasis : Palette.accent }
    /// The soft fill that goes with `tint`, for a band behind body text.
    var softTint: Color { self >= .rare ? Palette.emphasisSoft : Palette.accentSoft }

    static func < (lhs: Self, rhs: Self) -> Bool { lhs.rawValue < rhs.rawValue }
}

struct AchievementDefinition: Identifiable, Hashable {
    /// Stored in `CDAchievementRecord`. **Never rename one**: a changed code
    /// is an achievement a student already earned going back to locked.
    let code: String
    let title: String
    let detail: String
    let symbol: String
    let tier: AchievementTier

    var id: String { code }
    /// The extra celebration beat and the `emphasis` tint, from Rare up.
    var isGold: Bool { tier >= .rare }
}

struct AchievementStatus: Identifiable, Hashable {
    let definition: AchievementDefinition
    let unlockedAt: Date?

    var id: String { definition.code }
    var isUnlocked: Bool { unlockedAt != nil }
}

/// Everything the evaluator needs, gathered once per check.
///
/// Every field is a lifetime figure read from data an install already has,
/// so a new achievement is earned retroactively by anyone who has already
/// done the work, at their next finished session.
struct AchievementContext {
    var totalQuestionsAnswered: Int = 0
    var overallAccuracy: Double = 0
    var practiceSessionsCompleted: Int = 0
    var currentStreak: Int = 0
    /// The best run ever, so a streak that has since ended still counts.
    var longestStreak: Int = 0
    var freezesEarned: Int = 0
    var goalDays: Int = 0
    /// Exams of 25 questions or more (the Quick preset's length). A
    /// 10-question check is too short to earn an exam badge: at 70% accuracy
    /// a student scores 90% on one about once in seven tries.
    var mockExamsCompleted: Int = 0
    var bestMockScore: Double = 0
    /// Best score on a full 100-question paper; a quick exam does not count.
    var bestFullExamScore: Double = 0
    var mistakesMastered: Int = 0
    var roleplayPracticeCount: Int = 0
    var quickThinkCount: Int = 0
    var examCramSessions: Int = 0
    var bestIndicatorMastery: Double = 0
    var masteredIndicators: Int = 0
    var clustersPractised: Int = 0

    var bestStreak: Int { max(currentStreak, longestStreak) }
}

@MainActor
final class AchievementService {
    private let ctx: NSManagedObjectContext
    private let names = AppModel.entityNames

    init(context: NSManagedObjectContext) { self.ctx = context }

    /// Ordered by tier, then by family, which is the order every list shows.
    static let definitions: [AchievementDefinition] = [
        // Common
        .init(code: "first_session", title: "First practice session",
              detail: "Complete your first practice session.",
              symbol: "flag.checkered", tier: .common),
        .init(code: "q_10", title: "10 questions answered",
              detail: "Answer 10 practice questions.",
              symbol: "10.circle", tier: .common),
        .init(code: "q_50", title: "50 questions answered",
              detail: "Answer 50 practice questions.",
              symbol: "50.circle", tier: .common),
        .init(code: "streak_3", title: "3-day streak",
              detail: "Meet your daily goal three days in a row.",
              symbol: "flame", tier: .common),
        .init(code: "exam_crammer", title: "First Exam Cram",
              detail: "Finish your first Exam Cram session.",
              symbol: "bolt.fill", tier: .common),
        .init(code: "first_roleplay", title: "First roleplay",
              detail: "Complete a roleplay practice.",
              symbol: "bubble.left.and.bubble.right", tier: .common),
        .init(code: "first_quickthink", title: "First Quick Think",
              detail: "Finish a Quick Think drill.",
              symbol: "timer", tier: .common),

        // Uncommon
        .init(code: "q_100", title: "100 questions answered",
              detail: "Answer 100 practice questions.",
              // Was "100.circle", which is not an SF Symbol: the numbered
              // circles stop at 50, so this badge drew nothing.
              symbol: "star.fill", tier: .uncommon),
        .init(code: "q_250", title: "250 questions answered",
              detail: "Answer 250 practice questions.",
              symbol: "square.stack.3d.up.fill", tier: .uncommon),
        .init(code: "streak_7", title: "7-day streak",
              detail: "Meet your daily goal seven days in a row.",
              symbol: "flame.fill", tier: .uncommon),
        .init(code: "freeze_earned", title: "Streak freeze earned",
              detail: "Reach a 10-day streak to earn a streak freeze.",
              symbol: "snowflake", tier: .uncommon),
        .init(code: "sessions_10", title: "10 practice sessions",
              detail: "Complete 10 practice sessions.",
              symbol: "checklist", tier: .uncommon),
        .init(code: "goals_10", title: "Goal met on 10 days",
              detail: "Meet your daily goal on 10 different days.",
              symbol: "target", tier: .uncommon),
        .init(code: "first_mock", title: "First cluster exam",
              detail: "Complete a cluster exam of 25 questions or more.",
              symbol: "doc.text.magnifyingglass", tier: .uncommon),
        .init(code: "mistake_master", title: "10 mistakes corrected",
              detail: "Correct 10 questions you previously missed.",
              symbol: "arrow.uturn.up.circle.fill", tier: .uncommon),
        .init(code: "roleplay_ready", title: "10 roleplays completed",
              detail: "Complete 10 roleplay practices.",
              symbol: "person.wave.2.fill", tier: .uncommon),

        // Rare
        .init(code: "q_500", title: "500 questions answered",
              detail: "Answer 500 practice questions.",
              symbol: "books.vertical.fill", tier: .rare),
        .init(code: "streak_14", title: "14-day streak",
              detail: "Meet your daily goal 14 days in a row.",
              symbol: "flame.circle.fill", tier: .rare),
        .init(code: "all_clusters", title: "Every cluster",
              detail: "Answer practice questions in all six clusters.",
              symbol: "square.grid.3x2.fill", tier: .rare),
        .init(code: "sharp_80", title: "80% over 250 answers",
              detail: "Keep 80% accuracy across at least 250 answers.",
              symbol: "scope", tier: .rare),
        .init(code: "mock_80", title: "80% exam score",
              detail: "Score 80% or higher on a cluster exam of 25 questions or more.",
              symbol: "rosette", tier: .rare),
        .init(code: "mocks_5", title: "5 cluster exams",
              detail: "Complete five cluster exams of 25 questions or more.",
              symbol: "doc.on.doc.fill", tier: .rare),
        .init(code: "mistakes_50", title: "50 mistakes corrected",
              detail: "Correct 50 questions you previously missed.",
              symbol: "arrow.uturn.up.square.fill", tier: .rare),
        .init(code: "quickthink_25", title: "25 Quick Thinks",
              detail: "Finish 25 Quick Think drills.",
              symbol: "stopwatch.fill", tier: .rare),
        .init(code: "performance_pro", title: "85% indicator mastery",
              detail: "Reach 85% mastery in one performance indicator.",
              symbol: "chart.bar.fill", tier: .rare),

        // Epic
        .init(code: "q_1000", title: "1,000 questions answered",
              detail: "Answer 1,000 practice questions.",
              symbol: "graduationcap.fill", tier: .epic),
        .init(code: "streak_30", title: "30-day streak",
              detail: "Meet your daily goal 30 days in a row.",
              symbol: "sun.max.fill", tier: .epic),
        .init(code: "goals_50", title: "Goal met on 50 days",
              detail: "Meet your daily goal on 50 different days.",
              symbol: "calendar.circle.fill", tier: .epic),
        .init(code: "mock_90", title: "90% exam score",
              detail: "Score 90% or higher on a cluster exam of 25 questions or more.",
              symbol: "trophy.fill", tier: .epic),
        .init(code: "mistakes_200", title: "200 mistakes corrected",
              detail: "Correct 200 questions you previously missed.",
              symbol: "arrow.triangle.2.circlepath.circle.fill", tier: .epic),
        .init(code: "roleplay_25", title: "25 roleplays completed",
              detail: "Complete 25 roleplay practices.",
              symbol: "person.3.fill", tier: .epic),
        .init(code: "indicators_10", title: "10 indicators mastered",
              detail: "Reach 85% mastery in 10 performance indicators.",
              symbol: "chart.bar.xaxis", tier: .epic),

        // Legendary
        .init(code: "q_5000", title: "5,000 questions answered",
              detail: "Answer 5,000 practice questions.",
              symbol: "crown.fill", tier: .legendary),
        .init(code: "streak_100", title: "100-day streak",
              detail: "Meet your daily goal 100 days in a row.",
              symbol: "sparkles", tier: .legendary),
        .init(code: "mock_100", title: "Perfect cluster exam",
              detail: "Score 100% on a full 100-question cluster exam.",
              symbol: "star.circle.fill", tier: .legendary),
        .init(code: "sharp_90", title: "90% over 1,000 answers",
              detail: "Keep 90% accuracy across at least 1,000 answers.",
              symbol: "checkmark.seal.fill", tier: .legendary),
    ]

    static func definition(code: String) -> AchievementDefinition? {
        definitions.first { $0.code == code }
    }

    // MARK: - Evaluation

    /// Returns definitions unlocked by this evaluation (empty if nothing new).
    @discardableResult
    func evaluate(_ context: AchievementContext) -> [AchievementDefinition] {
        var newlyUnlocked: [AchievementDefinition] = []

        // One fetch for what is already earned, rather than one per rule.
        var earned = Set(statuses().filter(\.isUnlocked).map(\.definition.code))

        func unlock(_ code: String, when condition: Bool) {
            guard condition, !earned.contains(code) else { return }
            earned.insert(code)
            let row = self.row(for: code) ?? ctx.insert(CDAchievementRecord.self, entity: names.achievement)
            row.code = code
            row.unlockedAt = Date()
            if let def = Self.definition(code: code) {
                newlyUnlocked.append(def)
            }
        }

        let c = context
        let rules: [String: Bool] = [
            "first_session":    c.practiceSessionsCompleted >= 1,
            "q_10":             c.totalQuestionsAnswered >= 10,
            "q_50":             c.totalQuestionsAnswered >= 50,
            "streak_3":         c.bestStreak >= 3,
            "exam_crammer":     c.examCramSessions >= 1,
            "first_roleplay":   c.roleplayPracticeCount >= 1,
            "first_quickthink": c.quickThinkCount >= 1,

            "q_100":            c.totalQuestionsAnswered >= 100,
            "q_250":            c.totalQuestionsAnswered >= 250,
            "streak_7":         c.bestStreak >= 7,
            "freeze_earned":    c.freezesEarned >= 1,
            "sessions_10":      c.practiceSessionsCompleted >= 10,
            "goals_10":         c.goalDays >= 10,
            "first_mock":       c.mockExamsCompleted >= 1,
            "mistake_master":   c.mistakesMastered >= 10,
            "roleplay_ready":   c.roleplayPracticeCount >= 10,

            "q_500":            c.totalQuestionsAnswered >= 500,
            "streak_14":        c.bestStreak >= 14,
            "all_clusters":     c.clustersPractised >= DECACluster.allCases.count,
            "sharp_80":         c.totalQuestionsAnswered >= 250 && c.overallAccuracy >= 0.80,
            "mock_80":          c.bestMockScore >= 80,
            "mocks_5":          c.mockExamsCompleted >= 5,
            "mistakes_50":      c.mistakesMastered >= 50,
            "quickthink_25":    c.quickThinkCount >= 25,
            "performance_pro":  c.bestIndicatorMastery >= 0.85,

            "q_1000":           c.totalQuestionsAnswered >= 1000,
            "streak_30":        c.bestStreak >= 30,
            "goals_50":         c.goalDays >= 50,
            "mock_90":          c.bestMockScore >= 90,
            "mistakes_200":     c.mistakesMastered >= 200,
            "roleplay_25":      c.roleplayPracticeCount >= 25,
            "indicators_10":    c.masteredIndicators >= 10,

            "q_5000":           c.totalQuestionsAnswered >= 5000,
            "streak_100":       c.bestStreak >= 100,
            "mock_100":         c.bestFullExamScore >= 100,
            "sharp_90":         c.totalQuestionsAnswered >= 1000 && c.overallAccuracy >= 0.90,
        ]
        // Walked in definition order so a batch comes back lowest tier first.
        for definition in Self.definitions {
            unlock(definition.code, when: rules[definition.code] ?? false)
        }

        if ctx.hasChanges { try? ctx.save() }
        return newlyUnlocked
    }

    // MARK: - Promo code

    /// Marks every locked achievement earned, for `GLASSUNLOCK`, and returns
    /// the codes it wrote. Pays no coins (the code tops the balance up on its
    /// own) and celebrates nothing: thirty-six badges landing at once is a
    /// queue, not a moment.
    func grantAllLocked(now: Date = Date()) -> [String] {
        let earned = Set(statuses().filter(\.isUnlocked).map(\.definition.code))
        var granted: [String] = []
        for definition in Self.definitions where !earned.contains(definition.code) {
            let row = self.row(for: definition.code) ?? ctx.insert(CDAchievementRecord.self, entity: names.achievement)
            row.code = definition.code
            row.unlockedAt = now
            granted.append(definition.code)
        }
        if ctx.hasChanges { try? ctx.save() }
        return granted
    }

    /// Takes back exactly the achievements the unlock code granted, for
    /// `GLASSRESET`. One the student earned by studying is never in the list,
    /// because the code only ever writes codes that were still locked.
    func revoke(_ codes: [String]) {
        guard !codes.isEmpty else { return }
        let rows = ctx.fetchAll(CDAchievementRecord.self, entity: names.achievement,
                                predicate: NSPredicate(format: "code IN %@", codes))
        for row in rows { ctx.delete(row) }
        if ctx.hasChanges { try? ctx.save() }
    }

    /// Deletes every achievement row, for `GLASSLOCK`, earned or granted.
    /// Rules read lifetime figures, so anything the student's record still
    /// supports is earned again, with its coins, at the next finished session.
    func revokeAll() {
        let rows = ctx.fetchAll(CDAchievementRecord.self, entity: names.achievement)
        for row in rows { ctx.delete(row) }
        if ctx.hasChanges { try? ctx.save() }
    }

    // MARK: - Queries

    func row(for code: String) -> CDAchievementRecord? {
        ctx.fetchAll(CDAchievementRecord.self, entity: names.achievement,
                     predicate: NSPredicate(format: "code == %@", code),
                     limit: 1).first
    }

    func isUnlocked(_ code: String) -> Bool {
        row(for: code)?.unlockedAt != nil
    }

    func statuses() -> [AchievementStatus] {
        let rows = ctx.fetchAll(CDAchievementRecord.self, entity: names.achievement)
        // Tolerates a duplicate row (an old import, say) instead of trapping,
        // and keeps the earliest date, which is when it was really earned.
        let byCode = Dictionary(rows.compactMap { row -> (String, Date)? in
            guard let code = row.code, let date = row.unlockedAt else { return nil }
            return (code, date)
        }, uniquingKeysWith: min)
        return Self.definitions.map { AchievementStatus(definition: $0, unlockedAt: byCode[$0.code]) }
    }

    func unlockedCount() -> Int {
        statuses().filter(\.isUnlocked).count
    }

    func mostRecent() -> AchievementStatus? {
        statuses()
            .filter(\.isUnlocked)
            .max { ($0.unlockedAt ?? .distantPast) < ($1.unlockedAt ?? .distantPast) }
    }
}
