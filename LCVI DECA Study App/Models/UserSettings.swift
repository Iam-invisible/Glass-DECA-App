//
//  UserSettings.swift
//  LCVI DECA Study App
//
//  Stores preferences and streak data in UserDefaults. It mirrors the data to
//  the shared App Group when widgets can access it.
//

import Combine
import Foundation
import SwiftUI

// MARK: - Shared defaults

enum SharedDefaults {
    /// Must match the App Group entitlement on both the app and the widget.
    static let appGroupID = "group.com.shailpatel.LCVI-DECA-Study-NewApp"

    /// Uses the App Group suite only when its container is available; otherwise
    /// falls back to standard defaults and widget placeholders.
    nonisolated(unsafe) static let suite: UserDefaults = {
        guard hasAppGroup, let shared = UserDefaults(suiteName: appGroupID) else {
            return .standard
        }
        return shared
    }()

    static var hasAppGroup: Bool {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroupID) != nil
    }
}

// MARK: - Reminder styles

enum ReminderStyle: String, CaseIterable, Codable, Identifiable {
    case motivating, direct, calm

    var id: String { rawValue }

    var title: String {
        switch self {
        case .motivating: return "Motivating"
        case .direct:     return "Direct"
        case .calm:       return "Calm"
        }
    }

    /// The reminder's text for one day. Chosen by the date rather than at
    /// random, so Settings shows the sentence that arrives today and a redraw
    /// does not change it. Nothing in it can go stale between scheduling and
    /// arriving: it used to say "You have 10 questions left" to a student
    /// who had done seven, because the count was fixed when it was queued.
    ///
    /// It counts down to the first of `milestones` after `date`, so each queued
    /// reminder is right on the day it arrives.
    func body(goal: Int, on date: Date = Date(), milestones: [Milestone] = []) -> String {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: date)
        let ahead = milestones.lazy
            .map { (days: calendar.dateComponents([.day], from: today, to: calendar.startOfDay(for: $0.date)).day ?? 0,
                    name: $0.name) }
            .first { $0.days > 0 }
        guard let ahead else { return line(goal: goal, on: date) }
        let countdown = "\(ahead.days) day\(ahead.days == 1 ? "" : "s") to \(ahead.name)."
        return countdown + " " + line(goal: goal, on: date)
    }

    private func line(goal: Int, on date: Date) -> String {
        switch self {
        case .motivating:
            let lines = [
                "Complete today's goal to add a day to your streak.",
                "Open Glass for today's practice.",
                "Today's questions are ready when you are."
            ]
            let day = Calendar.current.ordinality(of: .day, in: .era, for: date) ?? 0
            return lines[abs(day) % lines.count]
        case .direct:
            return "Your daily goal is \(goal) question\(goal == 1 ? "" : "s"). Open Glass to start."
        case .calm:
            return "Open Glass for a short practice session."
        }
    }
}

// MARK: - Intro styles

/// Selects the launch animation. Logo and Etched are free; the others are
/// bought in the Shop, and `itemID` is the shop item that unlocks each one.
enum IntroStyle: String, CaseIterable, Codable, Identifiable {
    case logo, classic, script, serif, liquid

    /// What plays until a student picks one.
    static let standard = IntroStyle.logo
    /// Etched was the default through 2.0, so it stays free.
    var isFree: Bool { self == .logo || self == .classic }

    var id: String { rawValue }

    /// The same word the Shop uses, so the two screens name one thing once.
    var title: String {
        switch self {
        case .logo:    return "Logo"
        case .classic: return "Etched"
        case .script:  return "Script"
        case .serif:   return "Serif"
        case .liquid:  return "Liquid"
        }
    }

    var itemID: String { "intro.\(rawValue)" }

    init?(itemID: String) {
        guard let style = IntroStyle.allCases.first(where: { $0.itemID == itemID }) else { return nil }
        self = style
    }
}

// MARK: - Settings

/// Observable settings object. Every property writes straight through to
/// UserDefaults so nothing is lost if the app is killed.
@MainActor
final class UserSettings: ObservableObject {
    private let defaults: UserDefaults

    init(defaults: UserDefaults = SharedDefaults.suite) {
        self.defaults = defaults
        self.hasOnboarded = defaults.bool(forKey: Keys.hasOnboarded)
        let savedCluster = defaults.string(forKey: Keys.cluster) ?? DECACluster.marketing.rawValue
        self.clusterRaw = savedCluster
        if let savedTrack = defaults.string(forKey: Keys.studyTrack) {
            self.studyTrackRaw = savedTrack
        } else if defaults.bool(forKey: Keys.studiesBusinessCore) {
            // Migration from the old, inaccurately named all-cluster flag.
            self.studyTrackRaw = StudyTrack.ontarioPrepared.storageID
        } else {
            self.studyTrackRaw = savedCluster
        }
        self.dailyGoal = defaults.object(forKey: Keys.dailyGoal) as? Int ?? 10
        self.competitionDate = defaults.object(forKey: Keys.competitionDate) as? Date
        self.competitionStageRaw = defaults.string(forKey: Keys.competitionStage) ?? ""
        self.competitionExamDate = defaults.object(forKey: Keys.competitionExamDate) as? Date
        self.entryDueDate = defaults.object(forKey: Keys.entryDueDate) as? Date
        self.reviewAskedVersion = defaults.string(forKey: Keys.reviewAskedVersion) ?? ""
        self.remindersEnabled = defaults.bool(forKey: Keys.remindersEnabled)
        self.reminderHour = defaults.object(forKey: Keys.reminderHour) as? Int ?? 18
        self.reminderMinute = defaults.object(forKey: Keys.reminderMinute) as? Int ?? 30
        self.reminderStyleRaw = defaults.string(forKey: Keys.reminderStyle) ?? ReminderStyle.motivating.rawValue
        self.hapticsEnabled = defaults.object(forKey: Keys.haptics) as? Bool ?? true
        self.hapticStrengthRaw = defaults.string(forKey: Keys.hapticStrength) ?? HapticStrength.standard.rawValue
        self.soundEnabled = defaults.object(forKey: Keys.sound) as? Bool ?? true
        self.prefersReducedMotion = defaults.bool(forKey: Keys.prefersReducedMotion)
        self.prefersSymbolMarks = defaults.bool(forKey: Keys.prefersSymbolMarks)
        self.prefersPlainBackground = defaults.bool(forKey: Keys.prefersPlainBackground)
        self.prefersLargerTapTargets = defaults.bool(forKey: Keys.prefersLargerTapTargets)
        self.appTextSizeRaw = defaults.string(forKey: Keys.appTextSize) ?? AppTextSize.system.rawValue
        // Follows the phone until the student picks. 1.0 shipped this same
        // fallback and never wrote the key unless the picker was touched, so
        // an upgrader who never chose must keep following the phone too.
        self.appearanceRaw = defaults.string(forKey: Keys.appearance) ?? AppearanceMode.system.rawValue
        self.aiAutoExplain = defaults.object(forKey: Keys.aiAutoExplain) as? Bool ?? true
        // Defaults to on so a student who already bought the bunny does not
        // open this build and find it gone.
        self.companionEnabled = defaults.object(forKey: Keys.companionEnabled) as? Bool ?? true
        self.aiEnabled = defaults.object(forKey: Keys.aiEnabled) as? Bool ?? true
        self.seededVersion = defaults.integer(forKey: Keys.seededVersion)
        self.introStyleRaw = defaults.string(forKey: Keys.introStyle) ?? IntroStyle.standard.rawValue
        self.hasSeenGuide = defaults.bool(forKey: Keys.hasSeenGuide)
        self.seenWhatsNewVersion = defaults.integer(forKey: Keys.seenWhatsNewVersion)
        self.crossOutHintsLeft = defaults.object(forKey: Keys.crossOutHintsLeft) as? Int ?? 4
        self.acceptedPrivacyVersion = defaults.integer(forKey: Keys.acceptedPrivacyVersion)
        self.acceptedPrivacyAt = defaults.object(forKey: Keys.acceptedPrivacyAt) as? Date
        self.eventCode = defaults.string(forKey: Keys.eventCode) ?? ""
        self.quickThinkGoal = defaults.object(forKey: Keys.quickThinkGoal) as? Int ?? 1
        self.coins = defaults.integer(forKey: Keys.coins)
        self.ownedCosmeticIDs = Set(defaults.stringArray(forKey: Keys.ownedCosmetics) ?? [])
        self.equippedCosmeticIDs = (defaults.dictionary(forKey: Keys.equippedCosmetics) as? [String: String]) ?? [:]
        self.ownedAppItemIDs = Set(defaults.stringArray(forKey: Keys.ownedAppItems) ?? [])
        self.appIconID = defaults.string(forKey: Keys.appIcon) ?? "icon.default"
        self.themeID = defaults.string(forKey: Keys.theme) ?? AccentTheme.deca.itemID
        self.soundPackID = defaults.string(forKey: Keys.soundPack) ?? "sound.default"
        self.backgroundID = defaults.string(forKey: Keys.background) ?? AppBackground.ambient.itemID
        self.promoAchievementCodes = defaults.stringArray(forKey: Keys.promoAchievements) ?? []
        self.conceptSeenAt = defaults.dictionary(forKey: Keys.conceptSeen) as? [String: Double] ?? [:]
        self.savedConceptIDs = Set(defaults.stringArray(forKey: Keys.conceptSaved) ?? [])
        self.missedFormulaIDs = Set(defaults.stringArray(forKey: Keys.missedFormulas) ?? [])
        self.preparedDoneIDs = Set(defaults.stringArray(forKey: Keys.preparedDone) ?? [])
        self.listenPace = defaults.string(forKey: Keys.listenPace).flatMap(ListenPace.init) ?? .normal
        self.againConceptIDs = Set(defaults.stringArray(forKey: Keys.conceptAgain) ?? [])
        self.likedConceptIDs = Set(defaults.stringArray(forKey: Keys.conceptLiked) ?? [])
        self.conceptNotes = defaults.data(forKey: Keys.conceptNotes)
            .flatMap { try? JSONDecoder().decode([String: [ConceptNote]].self, from: $0) } ?? [:]
        Haptics.enabled = self.hapticsEnabled
        Haptics.strength = self.hapticStrength
        SoundEffects.enabled = self.soundEnabled
        Palette.accentTheme = AccentTheme(itemID: self.themeID)
        // Assignment in `init` does not call `didSet`, so update the static value
        // here too. Otherwise the default background remains until a new choice.
        AppBackground.current = AppBackground.from(itemID: self.backgroundID)
        SoundEffects.pack = self.soundPackID

        // Teal and Clay were sold before the palette rebuild and could not
        // come back (see `AccentTheme`). A student who paid for one owns its
        // replacement and, if it was in use, is switched to it rather than
        // dropped silently back to the default. Written explicitly, because
        // assignment in `init` does not call `didSet`.
        for (retired, replacement) in AccentTheme.retiredItemIDs
        where self.ownedAppItemIDs.contains(retired) {
            self.ownedAppItemIDs.insert(replacement.itemID)
            defaults.set(Array(self.ownedAppItemIDs), forKey: Keys.ownedAppItems)
            if self.themeID == retired {
                self.themeID = replacement.itemID
                defaults.set(self.themeID, forKey: Keys.theme)
                Palette.accentTheme = replacement
            }
        }

        let icons = IconPurchaseMigration.apply(owned: self.ownedAppItemIDs,
                                                selected: self.appIconID)
        if icons.owned != self.ownedAppItemIDs {
            self.ownedAppItemIDs = icons.owned
            defaults.set(Array(icons.owned), forKey: Keys.ownedAppItems)
        }
        if icons.selected != self.appIconID {
            self.appIconID = icons.selected
            defaults.set(icons.selected, forKey: Keys.appIcon)
        }

        // Script used to be free and is now a shop item. Reset a saved intro
        // the student does not own, and one this build does not know.
        let savedIntro = IntroStyle(rawValue: self.introStyleRaw) ?? .standard
        if !savedIntro.isFree, !self.ownedAppItemIDs.contains(savedIntro.itemID) {
            self.introStyleRaw = IntroStyle.standard.rawValue
        }

        // One-time migration for installs that only stored a cluster plus the
        // old all-cluster boolean. A saved competitive event is the strongest
        // signal: Principles map to Business Administration Core and prepared
        // written events map to Ontario Prepared automatically.
        if defaults.string(forKey: Keys.studyTrack) == nil {
            if let event = DECAEvents.event(forCode: self.eventCode) {
                self.studyTrackRaw = event.recommendedStudyTrack.storageID
            }
            defaults.set(self.studyTrackRaw, forKey: Keys.studyTrack)
        }

        // 1.0's catalogue had EBG, which this one does not. The app already
        // reads an unknown code as no event, but the raw string still went to
        // the widget, which drew it as a chip. Written explicitly, because
        // assignment in `init` does not call `didSet`.
        if !self.eventCode.isEmpty, DECAEvents.event(forCode: self.eventCode) == nil {
            self.eventCode = ""
            defaults.set("", forKey: Keys.eventCode)
        }
    }

    private enum Keys {
        static let hasOnboarded = "hasOnboarded"
        static let cluster = "selectedCluster"
        static let dailyGoal = "dailyGoal"
        static let competitionDate = "competitionDate"
        static let competitionStage = "competitionStage"
        static let competitionExamDate = "competitionExamDate"
        static let entryDueDate = "entryDueDate"
        static let missedFormulas = "missedFormulas"
        static let reviewAskedVersion = "reviewAskedVersion"
        static let remindersEnabled = "remindersEnabled"
        static let reminderHour = "reminderHour"
        static let reminderMinute = "reminderMinute"
        static let reminderStyle = "reminderStyle"
        static let haptics = "hapticsEnabled"
        static let hapticStrength = "hapticStrength"
        static let sound = "soundEnabled"
        static let appearance = "appearance"
        static let aiAutoExplain = "aiAutoExplain"
        static let aiEnabled = "aiEnabled"
        static let seededVersion = "seededVersion"
        static let introStyle = "introStyle"
        static let hasSeenGuide = "hasSeenGuide"
        static let seenWhatsNewVersion = "seenWhatsNewVersion"
        static let crossOutHintsLeft = "crossOutHintsLeft"
        static let acceptedPrivacyVersion = "acceptedPrivacyVersion"
        static let acceptedPrivacyAt = "acceptedPrivacyAt"
        static let eventCode = "eventCode"
        static let quickThinkGoal = "quickThinkGoal"
        static let coins = "coins"
        static let ownedCosmetics = "ownedCosmetics"
        static let equippedCosmetics = "equippedCosmetics"
        static let ownedAppItems = "ownedAppItems"
        static let appIcon = "appIcon"
        static let theme = "appTheme"
        static let soundPack = "soundPack"
        static let tipSalt = "tipSalt"
        static let companionEnabled = "companionEnabled"
        static let studyTrack = "studyTrack"
        /// Legacy import/migration key. New builds persist `studyTrack`.
        static let studiesBusinessCore = "studiesBusinessCore"
        static let prefersReducedMotion = "a11yReducedMotion"
        static let prefersSymbolMarks = "a11ySymbolMarks"
        static let prefersPlainBackground = "a11yPlainBackground"
        static let prefersLargerTapTargets = "a11yLargerTapTargets"
        static let appTextSize = "a11yTextSize"
        static let background = "appBackground"
        static let promoAchievements = "promoAchievementCodes"
        static let conceptSeen = "conceptSeenAt"
        static let conceptSaved = "conceptSaved"
        static let conceptAgain = "conceptAgain"
        static let conceptLiked = "conceptLiked"
        static let conceptNotes = "conceptNotes"
        static let preparedDone = "preparedDoneIDs"
        static let listenPace = "listenPace"
    }

    @Published var hasOnboarded: Bool { didSet { defaults.set(hasOnboarded, forKey: Keys.hasOnboarded) } }
    @Published var clusterRaw: String { didSet { defaults.set(clusterRaw, forKey: Keys.cluster) } }

    /// Stored separately from `clusterRaw` so a special exam can draw across
    /// clusters while forms that require a concrete cluster retain the last
    /// one the student chose.
    @Published var studyTrackRaw: String {
        didSet { defaults.set(studyTrackRaw, forKey: Keys.studyTrack) }
    }
    @Published var dailyGoal: Int { didSet { defaults.set(dailyGoal, forKey: Keys.dailyGoal) } }
    /// The day the student competes, if they have said. Nil until then, and
    /// nothing in the app assumes a date.
    @Published var competitionDate: Date? {
        didSet {
            defaults.set(competitionDate, forKey: Keys.competitionDate)
            // The other two dates belong to this one.
            if competitionDate == nil {
                competitionExamDate = nil
                entryDueDate = nil
            }
        }
    }
    /// The day of the exam, when it is written before `competitionDate`. Nil
    /// means the same day. Read `earlyExamDate`, which checks it still applies.
    @Published var competitionExamDate: Date? {
        didSet { defaults.set(competitionExamDate, forKey: Keys.competitionExamDate) }
    }
    /// The day a written entry or pitch deck has to be handed in.
    @Published var entryDueDate: Date? {
        didSet { defaults.set(entryDueDate, forKey: Keys.entryDueDate) }
    }
    /// Whole days from today to `competitionDate`, nil once it has passed.
    var daysToCompetition: Int? {
        guard let competitionDate else { return nil }
        let calendar = Calendar.current
        let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: Date()),
                                           to: calendar.startOfDay(for: competitionDate)).day ?? 0
        return days >= 0 ? days : nil
    }
    /// True from the day after the date until the student says how it went.
    var competitionHasPassed: Bool { competitionDate != nil && daysToCompetition == nil }

    @Published var competitionStageRaw: String {
        didSet { defaults.set(competitionStageRaw, forKey: Keys.competitionStage) }
    }
    /// The round `competitionDate` is for. Until the student says, the one the
    /// time of year suggests.
    var competitionStage: CompetitionStage {
        get { CompetitionStage(rawValue: competitionStageRaw) ?? .likely() }
        set { competitionStageRaw = newValue.rawValue }
    }

    /// What the student's event asks for at that round. With no event chosen,
    /// the most common format.
    var roundComponents: EventComponents {
        event?.components(at: competitionStage) ?? .examAndRoleplay
    }
    /// The exam's own day, when this round has one before the competition.
    var earlyExamDate: Date? {
        guard roundComponents.hasExam, !roundComponents.isExamOnly else { return nil }
        return beforeCompetition(competitionExamDate)
    }
    /// The entry's deadline, when this round has an entry.
    var roundEntryDate: Date? {
        guard roundComponents.hasWrittenSubmission, let entryDueDate, let competitionDate else { return nil }
        return min(entryDueDate, competitionDate)
    }
    /// Every day being counted down to, the soonest first.
    var milestones: [Milestone] {
        guard let competitionDate else { return [] }
        return [roundEntryDate.map { Milestone(date: $0, name: "your entry deadline") },
                earlyExamDate.map { Milestone(date: $0, name: "your exam") },
                Milestone(date: competitionDate, name: competitionStage.name)]
            .compactMap { $0 }
            .sorted { $0.date < $1.date }
    }

    private func beforeCompetition(_ date: Date?) -> Date? {
        guard let date, let competitionDate,
              Calendar.current.startOfDay(for: date) < Calendar.current.startOfDay(for: competitionDate) else { return nil }
        return date
    }

    /// The app version that last asked for an App Store rating.
    var reviewAskedVersion: String {
        didSet { defaults.set(reviewAskedVersion, forKey: Keys.reviewAskedVersion) }
    }
    @Published var remindersEnabled: Bool { didSet { defaults.set(remindersEnabled, forKey: Keys.remindersEnabled) } }
    @Published var reminderHour: Int { didSet { defaults.set(reminderHour, forKey: Keys.reminderHour) } }
    @Published var reminderMinute: Int { didSet { defaults.set(reminderMinute, forKey: Keys.reminderMinute) } }
    @Published var reminderStyleRaw: String { didSet { defaults.set(reminderStyleRaw, forKey: Keys.reminderStyle) } }
    @Published var hapticsEnabled: Bool {
        didSet {
            defaults.set(hapticsEnabled, forKey: Keys.haptics)
            Haptics.enabled = hapticsEnabled
        }
    }
    @Published var hapticStrengthRaw: String {
        didSet {
            defaults.set(hapticStrengthRaw, forKey: Keys.hapticStrength)
            Haptics.strength = hapticStrength
        }
    }
    /// Unknown values read as Standard, so a value from a newer build cannot
    /// leave an older one with no haptics.
    var hapticStrength: HapticStrength {
        get { HapticStrength(rawValue: hapticStrengthRaw) ?? .standard }
        set { hapticStrengthRaw = newValue.rawValue }
    }
    @Published var soundEnabled: Bool {
        didSet {
            defaults.set(soundEnabled, forKey: Keys.sound)
            SoundEffects.enabled = soundEnabled
        }
    }
    @Published var appearanceRaw: String { didSet { defaults.set(appearanceRaw, forKey: Keys.appearance) } }

    // MARK: - Accessibility preferences
    //
    // App preferences can add to matching iOS settings but cannot disable them.
    // Missing saved values use the off or system defaults.

    @Published var prefersReducedMotion: Bool {
        didSet { defaults.set(prefersReducedMotion, forKey: Keys.prefersReducedMotion) }
    }
    @Published var prefersSymbolMarks: Bool {
        didSet { defaults.set(prefersSymbolMarks, forKey: Keys.prefersSymbolMarks) }
    }
    @Published var prefersPlainBackground: Bool {
        didSet { defaults.set(prefersPlainBackground, forKey: Keys.prefersPlainBackground) }
    }
    @Published var prefersLargerTapTargets: Bool {
        didSet { defaults.set(prefersLargerTapTargets, forKey: Keys.prefersLargerTapTargets) }
    }
    @Published var appTextSizeRaw: String {
        didSet { defaults.set(appTextSizeRaw, forKey: Keys.appTextSize) }
    }

    var appTextSize: AppTextSize {
        get { AppTextSize(rawValue: appTextSizeRaw) ?? .system }
        set { appTextSizeRaw = newValue.rawValue }
    }

    /// True when the student has changed anything on the accessibility screen.
    /// Settings uses it to say so on the row rather than making them open it
    /// to find out.
    var hasAccessibilityPreferences: Bool {
        prefersReducedMotion || prefersSymbolMarks || prefersPlainBackground
            || prefersLargerTapTargets || appTextSize != .system
    }
    @Published var aiAutoExplain: Bool { didSet { defaults.set(aiAutoExplain, forKey: Keys.aiAutoExplain) } }
    @Published var aiEnabled: Bool { didSet { defaults.set(aiEnabled, forKey: Keys.aiEnabled) } }
    @Published var seededVersion: Int { didSet { defaults.set(seededVersion, forKey: Keys.seededVersion) } }
    @Published var introStyleRaw: String { didSet { defaults.set(introStyleRaw, forKey: Keys.introStyle) } }
    @Published var hasSeenGuide: Bool { didSet { defaults.set(hasSeenGuide, forKey: Keys.hasSeenGuide) } }
    /// How many more sessions say that an answer can be crossed out. 0 once
    /// the student has done it.
    @Published var crossOutHintsLeft: Int {
        didSet { defaults.set(crossOutHintsLeft, forKey: Keys.crossOutHintsLeft) }
    }
    /// The last `WhatsNew.version` this student was offered. 0 on an install
    /// that has never been asked, which is every install from before the list
    /// existed; onboarding writes the current version, so a fresh install is
    /// never asked about changes it has only ever known.
    @Published var seenWhatsNewVersion: Int {
        didSet { defaults.set(seenWhatsNewVersion, forKey: Keys.seenWhatsNewVersion) }
    }

    /// True for a student who set Glass up before this version's list.
    var hasUnseenWhatsNew: Bool {
        hasOnboarded && seenWhatsNewVersion < WhatsNew.version
    }

    /// Which version of the privacy notice the student accepted, or 0 if none.
    ///
    /// A version lets the app request consent again after a material change.
    /// Increase `PrivacyPolicy.version` to show the updated notice at launch.
    @Published var acceptedPrivacyVersion: Int {
        didSet { defaults.set(acceptedPrivacyVersion, forKey: Keys.acceptedPrivacyVersion) }
    }

    /// The date when the student accepted the current notice.
    @Published var acceptedPrivacyAt: Date? {
        didSet { defaults.set(acceptedPrivacyAt, forKey: Keys.acceptedPrivacyAt) }
    }

    /// True when the current notice has been accepted.
    var hasAcceptedCurrentPrivacyPolicy: Bool {
        acceptedPrivacyVersion >= PrivacyPolicy.version
    }

    func acceptPrivacyPolicy() {
        acceptedPrivacyAt = Date()
        acceptedPrivacyVersion = PrivacyPolicy.version
    }
    /// The student's competitive event code, or "" while undecided. Stored as
    /// the code rather than the resolved event so a corrected catalogue takes
    /// effect immediately instead of freezing last year's format.
    @Published var eventCode: String { didSet { defaults.set(eventCode, forKey: Keys.eventCode) } }
    @Published var quickThinkGoal: Int { didSet { defaults.set(quickThinkGoal, forKey: Keys.quickThinkGoal) } }

    /// The resolved event, or nil while undecided. Everything that shapes the
    /// app around a student's season reads this.
    var event: DECAEvent? {
        eventCode.isEmpty ? nil : DECAEvents.event(forCode: eventCode)
    }

    /// Whether an exam appears anywhere in the student's season. With no event
    /// chosen the answer is yes; the app should not hide its core feature
    /// from someone who has not told it anything yet.
    var eventHasExam: Bool { event?.hasAnyExam ?? true }
    var eventHasRoleplay: Bool { event?.hasAnyRoleplay ?? true }

    var cluster: DECACluster {
        get { DECACluster(rawValue: clusterRaw) ?? .marketing }
        set {
            clusterRaw = newValue.rawValue
            if !track.isCombined { studyTrackRaw = StudyTrack.cluster(newValue).storageID }
        }
    }

    /// What the student is preparing for. Special exams retain `clusterRaw`
    /// as the fallback used by editors and imports that require one cluster.
    var track: StudyTrack {
        get { StudyTrack.from(studyTrackRaw) ?? .cluster(cluster) }
        set {
            studyTrackRaw = newValue.storageID
            switch newValue {
            case .cluster(let c):
                clusterRaw = c.rawValue
            case .businessAdministrationCore, .ontarioPrepared, .undecided:
                break
            }
        }
    }

    /// Backwards-compatible name retained for existing backup files and the
    /// handful of views that only need to know whether every cluster is in
    /// scope. Setting `true` migrates to Ontario Prepared, the meaning the old
    /// all-cluster option was intended to carry.
    var studiesBusinessCore: Bool {
        get { track.isCombined }
        set {
            if newValue {
                track = .ontarioPrepared
            } else if track.isCombined {
                track = .cluster(cluster)
            }
        }
    }

    /// The cluster used to filter content, or nil when all six apply. Selection
    /// uses this value; display uses `track`. Passing `cluster` would narrow a
    /// combined exam to one cluster.
    var selectionCluster: DECACluster? { track.selectionCluster }

    var reminderStyle: ReminderStyle {
        get { ReminderStyle(rawValue: reminderStyleRaw) ?? .motivating }
        set { reminderStyleRaw = newValue.rawValue }
    }

    /// Logo is the default, and Etched is free too. The others are bought
    /// from the Shop, so this setter rejects one the student does not own.
    var introStyle: IntroStyle {
        get { IntroStyle(rawValue: introStyleRaw) ?? .standard }
        set {
            guard ownsIntro(newValue) else { return }
            introStyleRaw = newValue.rawValue
        }
    }

    func ownsIntro(_ style: IntroStyle) -> Bool {
        style.isFree || ownedAppItemIDs.contains(style.itemID)
    }


    // MARK: - Wallet and customisation

    /// Study coins used in the customisation shop. They cannot be purchased.
    @Published var coins: Int { didSet { defaults.set(coins, forKey: Keys.coins) } }

    /// Whether the owned companion appears on screen.
    @Published var companionEnabled: Bool {
        didSet { defaults.set(companionEnabled, forKey: Keys.companionEnabled) }
    }

    /// Toggles visibility without changing ownership or selection.
    func toggleCompanion() {
        companionEnabled.toggle()
    }

    /// Random install-local seed for the widget's daily tip order.
    var tipSalt: UInt64 {
        let stored = defaults.object(forKey: Keys.tipSalt) as? NSNumber
        if let stored { return stored.uint64Value }
        let fresh = UInt64.random(in: 1 ... .max)
        defaults.set(NSNumber(value: fresh), forKey: Keys.tipSalt)
        return fresh
    }

    @Published var ownedCosmeticIDs: Set<String> {
        didSet { defaults.set(Array(ownedCosmeticIDs), forKey: Keys.ownedCosmetics) }
    }

    /// Slot raw value → item id. A slot missing from the dictionary is bare,
    /// which is how "take it off" works without a null item in the catalogue.
    @Published var equippedCosmeticIDs: [String: String] {
        didSet { defaults.set(equippedCosmeticIDs, forKey: Keys.equippedCosmetics) }
    }

    @Published var ownedAppItemIDs: Set<String> {
        didSet { defaults.set(Array(ownedAppItemIDs), forKey: Keys.ownedAppItems) }
    }

    @Published var appIconID: String { didSet { defaults.set(appIconID, forKey: Keys.appIcon) } }

    @Published var themeID: String {
        didSet {
            defaults.set(themeID, forKey: Keys.theme)
            Palette.accentTheme = AccentTheme(itemID: themeID)
        }
    }

    /// Achievements `GLASSUNLOCK` marked earned, so `GLASSRESET` can take back
    /// those without touching any the student earned by studying.
    var promoAchievementCodes: [String] {
        didSet { defaults.set(promoAchievementCodes, forKey: Keys.promoAchievements) }
    }

    // MARK: Concept feed

    /// When each concept card was last shown, as seconds since 1970. Orders
    /// the feed: unseen first, then the longest ago. Study state, so Reset
    /// progress clears it.
    @Published var conceptSeenAt: [String: Double] {
        didSet { defaults.set(conceptSeenAt, forKey: Keys.conceptSeen) }
    }
    /// Concepts the student saved from the feed. Listed under Library ▸ Concepts.
    @Published var savedConceptIDs: Set<String> {
        didSet { defaults.set(Array(savedConceptIDs).sorted(), forKey: Keys.conceptSaved) }
    }
    /// Formulas got wrong in the drill and not right since. They come first in
    /// the next one.
    var missedFormulaIDs: Set<String> {
        didSet { defaults.set(Array(missedFormulaIDs).sorted(), forKey: Keys.missedFormulas) }
    }
    /// The checklist boxes ticked for a prepared event (`PreparedEvent.Check`).
    /// The student's own project, so Reset progress keeps it, as it keeps notes.
    @Published var preparedDoneIDs: Set<String> {
        didSet { defaults.set(Array(preparedDoneIDs).sorted(), forKey: Keys.preparedDone) }
    }
    /// How fast concepts are read aloud (`ListenPace`).
    @Published var listenPace: ListenPace {
        didSet { defaults.set(listenPace.rawValue, forKey: Keys.listenPace) }
    }
    /// "Show me again": these lead the next set, then the mark clears.
    @Published var againConceptIDs: Set<String> {
        didSet { defaults.set(Array(againConceptIDs).sorted(), forKey: Keys.conceptAgain) }
    }
    /// Concepts liked from the feed. Listed under Library ▸ Concepts.
    @Published var likedConceptIDs: Set<String> {
        didSet { defaults.set(Array(likedConceptIDs).sorted(), forKey: Keys.conceptLiked) }
    }
    /// Notes a student wrote to themselves on a concept, oldest first. Only
    /// ever on this phone: never sent anywhere and not in a backup.
    @Published var conceptNotes: [String: [ConceptNote]] {
        didSet {
            defaults.set(try? JSONEncoder().encode(conceptNotes), forKey: Keys.conceptNotes)
        }
    }
    @Published var backgroundID: String {
        didSet {
            defaults.set(backgroundID, forKey: Keys.background)
            AppBackground.current = AppBackground.from(itemID: backgroundID)
        }
    }

    @Published var soundPackID: String {
        didSet {
            defaults.set(soundPackID, forKey: Keys.soundPack)
            SoundEffects.pack = soundPackID
        }
    }

    // MARK: Queries

    func owns(_ item: CosmeticItem) -> Bool { ownedCosmeticIDs.contains(item.id) }

    func owns(_ item: AppCosmeticItem) -> Bool {
        item.isDefault || ownedAppItemIDs.contains(item.id)
    }

    func equipped(_ slot: CosmeticSlot) -> CosmeticItem? {
        equippedCosmeticIDs[slot.rawValue].flatMap(CosmeticCatalogue.item(id:))
    }

    var equippedCosmetics: [CosmeticSlot: CosmeticItem] {
        var out: [CosmeticSlot: CosmeticItem] = [:]
        for slot in CosmeticSlot.allCases {
            if let item = equipped(slot) { out[slot] = item }
        }
        return out
    }

    func isSelected(_ item: AppCosmeticItem) -> Bool {
        // A pack is a purchase, not a choice; nothing is ever "wearing" it.
        guard !item.isPack else { return false }
        switch item.kind {
        // There is nothing to select between, so "selected" means the
        // companion is bought and switched on.
        case .companion: return ownedAppItemIDs.contains(item.id) && companionEnabled
        case .icon:  return appIconID == item.id
        case .background: return backgroundID == item.id
        // Through `AccentTheme` so an id that no longer exists still shows
        // the theme actually in effect as the one in use.
        case .theme: return AccentTheme(itemID: themeID).itemID == item.id
        case .sound: return soundPackID == item.id
        case .intro: return introStyle.itemID == item.id
        }
    }

    // MARK: Mutations

    func award(_ amount: Int) {
        guard amount > 0 else { return }
        coins += amount
    }

    /// Returns false when the balance will not cover it, so the caller can say
    /// so rather than silently doing nothing.
    @discardableResult
    func buy(_ item: CosmeticItem) -> Bool {
        guard !owns(item), coins >= item.price else { return false }
        coins -= item.price
        ownedCosmeticIDs.insert(item.id)
        equip(item)
        return true
    }

    @discardableResult
    func buy(_ item: AppCosmeticItem) -> Bool {
        guard !owns(item), coins >= item.price else { return false }
        coins -= item.price
        ownedAppItemIDs.insert(item.id)
        // A pack grants its members outright. It is not itself selectable, so
        // buying one leaves the current icon alone rather than picking a
        // member at random on the student's behalf.
        ownedAppItemIDs.formUnion(item.unlocks)
        if !item.isPack { select(item) }
        return true
    }

    func equip(_ item: CosmeticItem) {
        guard owns(item) else { return }
        equippedCosmeticIDs[item.slot.rawValue] = item.id
    }

    func unequip(_ slot: CosmeticSlot) {
        equippedCosmeticIDs.removeValue(forKey: slot.rawValue)
    }

    /// Toggles: tapping an equipped item takes it off, which is what a student
    /// expects and saves a separate remove control per slot.
    func toggleEquip(_ item: CosmeticItem) {
        if equipped(item.slot)?.id == item.id { unequip(item.slot) } else { equip(item) }
    }

    /// Applies a promo code. Returns nil when the entry matches nothing, so
    /// the caller can say so rather than silently doing nothing.
    @discardableResult
    func redeem(_ entry: String) -> PromoCode? {
        guard let code = PromoCode(entry: entry) else { return nil }
        switch code {
        case .unlockEverything:
            ownedAppItemIDs = Set(AppCosmeticCatalogue.all.map(\.id))
            ownedCosmeticIDs = Set(CosmeticCatalogue.all.map(\.id))
            coins = max(coins, PromoCode.unlockGrant)
        case .resetEverything, .lockEverything:
            resetPurchases()
        #if DEBUG
        case .previewState:
            // Settings-side only. The study history this code exists for lives
            // in Core Data, which `UserSettings` cannot reach; `ShopView`
            // calls `AppStore.applyPreviewSeed()` for that half.
            ownedAppItemIDs = Set(AppCosmeticCatalogue.all.map(\.id))
            ownedCosmeticIDs = Set(CosmeticCatalogue.all.map(\.id))
        #endif
        }
        return code
    }

    func select(_ item: AppCosmeticItem) {
        // A pack is bought, never worn: selecting one stored the pack's id as
        // the icon and changed nothing on the Home Screen.
        guard owns(item), !item.isPack else { return }
        switch item.kind {
        // Not a toggle: `buy` routes through here, and a purchase should
        // always leave the companion on. `toggleCompanion()` is the switch.
        case .companion: companionEnabled = true
        case .icon:  appIconID = item.id
        case .background: backgroundID = item.id
        case .theme: themeID = item.id
        case .sound: soundPackID = item.id
        case .intro: introStyleRaw = (IntroStyle(itemID: item.id) ?? .standard).rawValue
        }
    }

    var appearance: AppearanceMode {
        get { AppearanceMode(rawValue: appearanceRaw) ?? .system }
        set { appearanceRaw = newValue.rawValue }
    }

    var reminderDate: Date {
        get {
            var comps = DateComponents()
            comps.hour = reminderHour
            comps.minute = reminderMinute
            return Calendar.current.date(from: comps) ?? Date()
        }
        set {
            let comps = Calendar.current.dateComponents([.hour, .minute], from: newValue)
            reminderHour = comps.hour ?? 18
            reminderMinute = comps.minute ?? 30
        }
    }

    /// Coins, ownership and every selection back to zero.
    ///
    /// Restore active selections along with ownership; a reset that
    /// un-owns the Script intro but leaves it selected would keep a locked
    /// item in effect; the same trap the intro migration in `init` closes.
    func resetPurchases() {
        coins = 0
        ownedCosmeticIDs = []
        ownedAppItemIDs = []
        equippedCosmeticIDs = [:]
        appIconID = "icon.default"
        themeID = AccentTheme.deca.itemID
        soundPackID = "sound.default"
        backgroundID = AppBackground.ambient.itemID
        introStyleRaw = IntroStyle.standard.rawValue
        // Back to on, so re-buying the companion behaves like buying it fresh
        // rather than inheriting a switch position from a wallet that no
        // longer exists.
        companionEnabled = true
        // The Home Screen keeps the last icon applied until something asks
        // for another. Without this, Erase everything and the reset and lock
        // codes left a student showing an icon they no longer own, with Glass
        // reading "In use" and no button to put it back.
        Self.showDefaultHomeScreenIcon()
    }

    /// Skipped when the default is already showing, because every change
    /// shows a system alert.
    private static func showDefaultHomeScreenIcon() {
        let app = UIApplication.shared
        guard app.supportsAlternateIcons, app.alternateIconName != nil else { return }
        app.setAlternateIconName(nil) { _ in }
    }

    func resetToDefaults() {
        hasOnboarded = false
        // Through `track` rather than `cluster`, so the combined-exam flag is
        // cleared too. Setting the cluster alone would leave an erased install
        // still preparing for an exam nobody chose.
        track = .cluster(.marketing)
        // An event belongs to the cluster just cleared, and the widgets
        // would go on showing its code until setup chose another.
        eventCode = ""
        quickThinkGoal = 1
        // Setup runs again, so the tour it ends on should be offered again.
        hasSeenGuide = false
        crossOutHintsLeft = 4
        dailyGoal = 10
        competitionDate = nil
        competitionStageRaw = ""
        remindersEnabled = false
        reminderHour = 18
        reminderMinute = 30
        reminderStyle = .motivating
        hapticsEnabled = true
        hapticStrength = .standard
        soundEnabled = true
        appearance = .system
        aiAutoExplain = true
        aiEnabled = true
        seededVersion = 0
        // "Erase everything" left coins and every purchase untouched, which
        // made the sentence untrue.
        resetPurchases()
    }
}

// MARK: - Streak state

struct StreakState: Codable, Equatable {
    var current: Int = 0
    var longest: Int = 0
    /// Everyone starts with one, so the first missed day of a new streak
    /// does not end it. `StreakStore` gives it.
    var freezes: Int = 0
    var freezesEarnedTotal: Int = 0
    var lastCompletedDayKey: String? = nil
    /// Day keys that were rescued by a freeze; prevents double-spending.
    var frozenDayKeys: [String] = []

    /// Streak days completed since the last freeze was earned (0..<10).
    var progressToNextFreeze: Int {
        guard current > 0 else { return 0 }
        return current % 10
    }

    var daysUntilNextFreeze: Int {
        current == 0 ? 10 : (10 - (current % 10))
    }
}

@MainActor
final class StreakStore: ObservableObject {
    private let defaults: UserDefaults
    private let key = "streakState"
    private let starterKey = "starterFreezeGiven"

    @Published private(set) var state: StreakState

    init(defaults: UserDefaults = SharedDefaults.suite) {
        self.defaults = defaults
        if let data = defaults.data(forKey: key),
           let decoded = try? JSONDecoder().decode(StreakState.self, from: data) {
            self.state = decoded
        } else {
            self.state = StreakState()
        }
        giveStarterFreeze()
    }

    /// One freeze to start with, once per install. A student who already had
    /// Glass and holds none gets it too; one who holds a freeze keeps what
    /// they have. It is not an earned freeze, so the badge for earning one
    /// still waits for a 10-day streak.
    private func giveStarterFreeze() {
        guard !defaults.bool(forKey: starterKey) else { return }
        defaults.set(true, forKey: starterKey)
        guard state.freezes == 0 else { return }
        update { $0.freezes = 1 }
    }

    func update(_ transform: (inout StreakState) -> Void) {
        var copy = state
        transform(&copy)
        state = copy
        persist()
    }

    func replace(with newState: StreakState) {
        state = newState
        persist()
    }

    func reset() {
        state = StreakState(freezes: 1)
        persist()
    }

    private func persist() {
        if let data = try? JSONEncoder().encode(state) {
            defaults.set(data, forKey: key)
        }
    }
}
