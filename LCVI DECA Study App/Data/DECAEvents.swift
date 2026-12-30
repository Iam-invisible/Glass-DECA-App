//
//  DECAEvents.swift
//  LCVI DECA Study App
//
//  Competitive-event catalogue keyed by event code. Regional and provincial
//  components are stored separately. Recheck official rules each season.
//

import Foundation

// MARK: - Components

/// What a student actually has to *do* at one level of competition.
struct EventComponents: Equatable, Codable {
    var hasExam = false
    var hasRoleplay = false
    var hasWrittenSubmission = false
    var hasPresentation = false

    static let examOnly = EventComponents(hasExam: true)
    static let examAndRoleplay = EventComponents(hasExam: true, hasRoleplay: true)
    static let presentationOnly = EventComponents(hasPresentation: true)
    static let examAndPresentation = EventComponents(hasExam: true, hasPresentation: true)
    static let writtenAndPresentation = EventComponents(hasWrittenSubmission: true, hasPresentation: true)
    static let examWrittenAndPresentation = EventComponents(hasExam: true,
                                                             hasWrittenSubmission: true,
                                                             hasPresentation: true)
    static let none = EventComponents()

    /// Nothing but a cluster exam, so the exam is the competition day.
    var isExamOnly: Bool { self == .examOnly }

    var summary: String {
        var parts: [String] = []
        if hasExam { parts.append("exam") }
        if hasRoleplay { parts.append("roleplay") }
        if hasWrittenSubmission { parts.append("written submission") }
        if hasPresentation { parts.append("presentation") }
        return parts.isEmpty ? "no scored component listed" : parts.joined(separator: " + ")
    }
}

// MARK: - Event

struct DECAEvent: Equatable, Identifiable, Codable {
    /// The abbreviation students use. Uppercase, and unique.
    let code: String
    let name: String
    let cluster: DECACluster
    let regional: EventComponents
    let provincial: EventComponents

    var id: String { code }

    /// What one round asks for. Internationals is not in Ontario's list, so it
    /// takes the provincial format.
    func components(at stage: CompetitionStage) -> EventComponents {
        stage == .regionals ? regional : provincial
    }

    /// True if an exam appears anywhere in the student's season.
    var hasAnyExam: Bool { regional.hasExam || provincial.hasExam }
    var hasAnyRoleplay: Bool { regional.hasRoleplay || provincial.hasRoleplay }
    var hasAnyWrittenSubmission: Bool {
        regional.hasWrittenSubmission || provincial.hasWrittenSubmission
    }
    var hasAnyPresentation: Bool { regional.hasPresentation || provincial.hasPresentation }

    /// The exam track this event actually writes. Principles use Business
    /// Administration Core; Ontario prepared written events use Ontario's own
    /// regional exam; every other exam event uses its cluster blueprint.
    var recommendedStudyTrack: StudyTrack {
        DECAEvents.studyTrack(forCode: code, cluster: cluster)
    }

    /// One line describing the shape of the season, said plainly. When the
    /// two levels differ that difference *is* the headline.
    var formatSummary: String {
        if regional == provincial { return "Regionals and provincials: \(regional.summary)." }
        return "Regionals: \(regional.summary). Provincials: \(provincial.summary)."
    }
}

// MARK: - Catalogue

enum DECAEvents {

    /// Sentinel for a student who has not chosen yet. Never appears in
    /// `all`, so it can't be matched by a code search.
    static let undecidedCode = "UNDECIDED"

    static let all: [DECAEvent] = principles + individualSeries + teamDecisionMaking
        + personalFinance + businessOperations + projectManagement
        + entrepreneurshipWritten + integratedMarketing + professionalSelling

    private static let principleCodes: Set<String> = ["PBM", "PEN", "PFN", "PHT", "PMK"]
    private static let ontarioPreparedCodes: Set<String> = [
        "BOR", "BMOR", "FOR", "HTOR", "SEOR",
        "PMBS", "PMCD", "PMCA", "PMCG", "PMFL", "PMSP",
        "EIP", "ESB", "EIB", "IBP", "EFB"
    ]

    static func studyTrack(forCode code: String, cluster: DECACluster) -> StudyTrack {
        if principleCodes.contains(code) { return .businessAdministrationCore }
        if ontarioPreparedCodes.contains(code) { return .ontarioPrepared }
        return .cluster(cluster)
    }

    // MARK: Principles; first-year events. Exam plus one roleplay.

    static let principles: [DECAEvent] = [
        DECAEvent(code: "PBM", name: "Principles of Business Management and Administration",
                  cluster: .businessManagement,
                  regional: .examAndRoleplay, provincial: .examAndRoleplay),
        DECAEvent(code: "PEN", name: "Principles of Entrepreneurship",
                  cluster: .entrepreneurship,
                  regional: .examAndRoleplay, provincial: .examAndRoleplay),
        DECAEvent(code: "PFN", name: "Principles of Finance",
                  cluster: .finance,
                  regional: .examAndRoleplay, provincial: .examAndRoleplay),
        DECAEvent(code: "PHT", name: "Principles of Hospitality and Tourism",
                  cluster: .hospitality,
                  regional: .examAndRoleplay, provincial: .examAndRoleplay),
        // Ontario restricts PMK to Grade 9. The catalogue has nowhere to say
        // that yet; the picker offers it to everyone.
        DECAEvent(code: "PMK", name: "Principles of Marketing",
                  cluster: .marketing,
                  regional: .examAndRoleplay, provincial: .examAndRoleplay),
    ]

    // MARK: Individual series; exam plus roleplay at both levels.

    static let individualSeries: [DECAEvent] = [
        DECAEvent(code: "ACT", name: "Accounting Applications Series", cluster: .finance,
                  regional: .examAndRoleplay, provincial: .examAndRoleplay),
        DECAEvent(code: "AAM", name: "Apparel and Accessories Marketing Series", cluster: .marketing,
                  regional: .examAndRoleplay, provincial: .examAndRoleplay),
        DECAEvent(code: "ASM", name: "Automotive Services Marketing Series", cluster: .marketing,
                  regional: .examAndRoleplay, provincial: .examAndRoleplay),
        DECAEvent(code: "BFS", name: "Business Finance Series", cluster: .finance,
                  regional: .examAndRoleplay, provincial: .examAndRoleplay),
        DECAEvent(code: "BSM", name: "Business Services Marketing Series", cluster: .marketing,
                  regional: .examAndRoleplay, provincial: .examAndRoleplay),
        DECAEvent(code: "ENT", name: "Entrepreneurship Series", cluster: .entrepreneurship,
                  regional: .examAndRoleplay, provincial: .examAndRoleplay),
        DECAEvent(code: "FMS", name: "Food Marketing Series", cluster: .marketing,
                  regional: .examAndRoleplay, provincial: .examAndRoleplay),
        DECAEvent(code: "HLM", name: "Hotel and Lodging Management Series", cluster: .hospitality,
                  regional: .examAndRoleplay, provincial: .examAndRoleplay),
        DECAEvent(code: "HRM", name: "Human Resources Management Series", cluster: .businessManagement,
                  regional: .examAndRoleplay, provincial: .examAndRoleplay),
        DECAEvent(code: "MCS", name: "Marketing Communications Series", cluster: .marketing,
                  regional: .examAndRoleplay, provincial: .examAndRoleplay),
        // QSRM (Quick Serve Restaurant Management) was removed: DECA Inc runs
        // it, but it does not appear on Ontario's competitive events list.
        // If an Ontario region does offer it, restoring it is one line.
        DECAEvent(code: "RFSM", name: "Restaurant and Food Service Management Series", cluster: .hospitality,
                  regional: .examAndRoleplay, provincial: .examAndRoleplay),
        DECAEvent(code: "RMS", name: "Retail Merchandising Series", cluster: .marketing,
                  regional: .examAndRoleplay, provincial: .examAndRoleplay),
        DECAEvent(code: "SEM", name: "Sports and Entertainment Marketing Series", cluster: .marketing,
                  regional: .examAndRoleplay, provincial: .examAndRoleplay),
    ]

    // MARK: Team decision making; exam plus a team case study.

    static let teamDecisionMaking: [DECAEvent] = [
        DECAEvent(code: "BLTDM", name: "Business Law and Ethics Team Decision Making",
                  cluster: .businessManagement,
                  regional: .examAndRoleplay, provincial: .examAndRoleplay),
        DECAEvent(code: "BTDM", name: "Buying and Merchandising Team Decision Making",
                  cluster: .marketing,
                  regional: .examAndRoleplay, provincial: .examAndRoleplay),
        DECAEvent(code: "ETDM", name: "Entrepreneurship Team Decision Making",
                  cluster: .entrepreneurship,
                  regional: .examAndRoleplay, provincial: .examAndRoleplay),
        DECAEvent(code: "FTDM", name: "Financial Services Team Decision Making",
                  cluster: .finance,
                  regional: .examAndRoleplay, provincial: .examAndRoleplay),
        DECAEvent(code: "HTDM", name: "Hospitality Services Team Decision Making",
                  cluster: .hospitality,
                  regional: .examAndRoleplay, provincial: .examAndRoleplay),
        DECAEvent(code: "MTDM", name: "Marketing Management Team Decision Making",
                  cluster: .marketing,
                  regional: .examAndRoleplay, provincial: .examAndRoleplay),
        DECAEvent(code: "STDM", name: "Sports and Entertainment Marketing Team Decision Making",
                  cluster: .marketing,
                  regional: .examAndRoleplay, provincial: .examAndRoleplay),
        DECAEvent(code: "TTDM", name: "Travel and Tourism Team Decision Making",
                  cluster: .hospitality,
                  regional: .examAndRoleplay, provincial: .examAndRoleplay),
    ]

    // MARK: Personal financial literacy

    static let personalFinance: [DECAEvent] = [
        DECAEvent(code: "PFL", name: "Personal Financial Literacy",
                  cluster: .personalFinancialLiteracy,
                  regional: .examAndRoleplay, provincial: .examAndRoleplay),
    ]

    // MARK: Business operations research; written report plus presentation.

    static let businessOperations: [DECAEvent] = [
        DECAEvent(code: "BOR", name: "Business Services Operations Research", cluster: .businessManagement,
                  regional: .examOnly, provincial: .writtenAndPresentation),
        DECAEvent(code: "BMOR", name: "Buying and Merchandising Operations Research", cluster: .marketing,
                  regional: .examOnly, provincial: .writtenAndPresentation),
        DECAEvent(code: "FOR", name: "Finance Operations Research", cluster: .finance,
                  regional: .examOnly, provincial: .writtenAndPresentation),
        DECAEvent(code: "HTOR", name: "Hospitality and Tourism Operations Research", cluster: .hospitality,
                  regional: .examOnly, provincial: .writtenAndPresentation),
        DECAEvent(code: "SEOR", name: "Sports and Entertainment Marketing Operations Research",
                  cluster: .marketing,
                  regional: .examOnly, provincial: .writtenAndPresentation),
    ]

    // MARK: Project management; written project plus presentation.

    static let projectManagement: [DECAEvent] = [
        DECAEvent(code: "PMBS", name: "Business Solutions Project",
                  cluster: .businessManagement,
                  regional: .examOnly, provincial: .writtenAndPresentation),
        DECAEvent(code: "PMCD", name: "Career Development Project",
                  cluster: .businessManagement,
                  regional: .examOnly, provincial: .writtenAndPresentation),
        DECAEvent(code: "PMCA", name: "Community Awareness Project",
                  cluster: .marketing,
                  regional: .examOnly, provincial: .writtenAndPresentation),
        DECAEvent(code: "PMCG", name: "Community Giving Project",
                  cluster: .marketing,
                  regional: .examOnly, provincial: .writtenAndPresentation),
        DECAEvent(code: "PMFL", name: "Financial Literacy Project",
                  cluster: .personalFinancialLiteracy,
                  regional: .examOnly, provincial: .writtenAndPresentation),
        DECAEvent(code: "PMSP", name: "Sales Project",
                  cluster: .marketing,
                  regional: .examOnly, provincial: .writtenAndPresentation),
    ]

    // MARK: Entrepreneurship written events
    // These events use Ontario's regional online exam, then a written entry and
    // presentation at provincials.

    static let entrepreneurshipWritten: [DECAEvent] = [
        DECAEvent(code: "EIP", name: "Innovation Plan",
                  cluster: .entrepreneurship,
                  regional: .examOnly, provincial: .writtenAndPresentation),
        DECAEvent(code: "ESB", name: "Start-Up Business Plan",
                  cluster: .entrepreneurship,
                  regional: .examOnly, provincial: .writtenAndPresentation),
        DECAEvent(code: "EIB", name: "Independent Business Plan",
                  cluster: .entrepreneurship,
                  regional: .examOnly, provincial: .writtenAndPresentation),
        DECAEvent(code: "IBP", name: "International Business Plan",
                  cluster: .entrepreneurship,
                  regional: .examOnly, provincial: .writtenAndPresentation),
        DECAEvent(code: "EFB", name: "Franchise Business Plan",
                  cluster: .entrepreneurship,
                  regional: .examOnly, provincial: .writtenAndPresentation),
    ]

    // MARK: Integrated marketing campaigns
    // Regional cluster exam, followed by a pitch deck and presentation.

    static let integratedMarketing: [DECAEvent] = [
        DECAEvent(code: "IMCE", name: "Integrated Marketing Campaign — Event", cluster: .marketing,
                  regional: .examOnly, provincial: .examWrittenAndPresentation),
        DECAEvent(code: "IMCP", name: "Integrated Marketing Campaign — Product", cluster: .marketing,
                  regional: .examOnly, provincial: .examWrittenAndPresentation),
        DECAEvent(code: "IMCS", name: "Integrated Marketing Campaign — Service", cluster: .marketing,
                  regional: .examOnly, provincial: .examWrittenAndPresentation),
    ]

    // MARK: Professional selling and consulting
    //
    // These events use a regional cluster exam, then a provincial exam,
    // submission and live judged sales interaction.

    static let professionalSelling: [DECAEvent] = [
        DECAEvent(code: "PSE", name: "Professional Selling", cluster: .marketing,
                  regional: .examOnly,
                  provincial: EventComponents(hasExam: true, hasRoleplay: true,
                                              hasWrittenSubmission: true, hasPresentation: true)),
        DECAEvent(code: "FCE", name: "Financial Consulting", cluster: .finance,
                  regional: .examOnly,
                  provincial: EventComponents(hasExam: true, hasRoleplay: true,
                                              hasWrittenSubmission: true, hasPresentation: true)),
        DECAEvent(code: "HTPS", name: "Hospitality and Tourism Professional Selling",
                  cluster: .hospitality,
                  regional: .examOnly,
                  provincial: EventComponents(hasExam: true, hasRoleplay: true,
                                              hasWrittenSubmission: true, hasPresentation: true)),
    ]

    // MARK: - Lookup

    /// Exact match on the code, case- and whitespace-insensitive. This is the
    /// validator: anything it cannot resolve is not a real event.
    static func event(forCode raw: String) -> DECAEvent? {
        let needle = normalise(raw)
        guard !needle.isEmpty else { return nil }
        return all.first { $0.code == needle }
    }

    /// Suggestions while typing: code prefix first (what a student is most
    /// likely typing), then anything whose name contains the text.
    static func suggestions(for raw: String,
                            cluster: DECACluster? = nil,
                            limit: Int = 5) -> [DECAEvent] {
        let pool = cluster.map { c in all.filter { $0.cluster == c } } ?? all
        let needle = normalise(raw)
        // With a cluster in hand an empty field still has something useful to
        // say: here is everything you could be entering.
        guard !needle.isEmpty else { return Array(pool.prefix(limit)) }
        let byCode = pool.filter { $0.code.hasPrefix(needle) }
        let byName = pool.filter {
            !$0.code.hasPrefix(needle) && $0.name.uppercased().contains(needle)
        }
        return Array((byCode + byName).prefix(limit))
    }

    /// Every event a given cluster can enter.
    static func events(in cluster: DECACluster) -> [DECAEvent] {
        all.filter { $0.cluster == cluster }
    }

    static func normalise(_ raw: String) -> String {
        raw.trimmingCharacters(in: .whitespacesAndNewlines)
            .uppercased()
            .filter { $0.isLetter || $0.isNumber }
    }
}
