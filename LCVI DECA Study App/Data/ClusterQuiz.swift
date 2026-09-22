//
//  ClusterQuiz.swift
//  LCVI DECA Study App
//
//  The quiz behind "I haven't decided yet". Eight questions rank the six
//  clusters, and a short second half ranks the events inside the cluster the
//  student picks. Data and scoring only; `ClusterQuizView` draws it.
//
//  Scoring is plain arithmetic on this phone, never AI. It matches interests
//  to clusters and formats to events; it does not claim to know what a
//  student should enter. The event half reads each event's cluster and format
//  from `DECAEvents`, so a catalogue correction reaches the quiz with no edit
//  here.
//

import Foundation

/// One screen of either half, as the view sees it.
struct QuizStep: Equatable {
    let prompt: String
    let options: [String]
}

// MARK: - Clusters

enum ClusterQuiz {

    struct Option {
        let text: String
        /// 2 for the cluster the answer is about, 1 for a close neighbour.
        let weights: [DECACluster: Int]
    }

    struct Question {
        let prompt: String
        let options: [Option]
    }

    /// Balanced so the wording cannot favour a cluster. Each one is the main
    /// pull (a 2) of five or six answers, can score at most 12, and carries 13
    /// points of weight in total. The first draft had ceilings from 10 to 13,
    /// and dividing by them handed Business Management 25% of random answer
    /// sets; equal ceilings leave the division nothing to distort.
    /// `Scripts/check_cluster_quiz.py` walks all 65,536 answer sets and fails
    /// if any cluster wins outside 12–22%.
    static let questions: [Question] = [
        Question(prompt: "In a group project, which part do you take?", options: [
            Option(text: "Designing the slides and presenting",
                   weights: [.marketing: 2]),
            Option(text: "Handling the budget and the numbers",
                   weights: [.finance: 2, .personalFinancialLiteracy: 1]),
            Option(text: "Keeping everyone organised and on time",
                   weights: [.businessManagement: 2]),
            Option(text: "Coming up with the idea",
                   weights: [.entrepreneurship: 2, .marketing: 1]),
        ]),
        Question(prompt: "Which class would you pick as an elective?", options: [
            Option(text: "Accounting",
                   weights: [.finance: 2]),
            Option(text: "Hospitality and tourism",
                   weights: [.hospitality: 2]),
            Option(text: "Business leadership",
                   weights: [.businessManagement: 2, .entrepreneurship: 1]),
            Option(text: "Personal finance",
                   weights: [.personalFinancialLiteracy: 2, .finance: 1]),
        ]),
        Question(prompt: "Someone gives you $500. What do you do first?", options: [
            Option(text: "Make a plan and save most of it",
                   weights: [.personalFinancialLiteracy: 2]),
            Option(text: "Invest it so it grows",
                   weights: [.finance: 2, .personalFinancialLiteracy: 1]),
            Option(text: "Buy supplies to make something and sell it",
                   weights: [.entrepreneurship: 2, .marketing: 1]),
            Option(text: "Put it toward a trip",
                   weights: [.hospitality: 2]),
        ]),
        Question(prompt: "Which job would you try for a week?", options: [
            Option(text: "Running a hotel or resort",
                   weights: [.hospitality: 2, .businessManagement: 1]),
            Option(text: "Running social media for a brand",
                   weights: [.marketing: 2]),
            Option(text: "Giving people advice at a bank",
                   weights: [.finance: 2, .personalFinancialLiteracy: 1]),
            Option(text: "Hiring and training new staff",
                   weights: [.businessManagement: 2]),
        ]),
        Question(prompt: "Which video would you watch first?", options: [
            Option(text: "How a small brand went viral",
                   weights: [.marketing: 2, .entrepreneurship: 1]),
            Option(text: "How to build a good credit score",
                   weights: [.personalFinancialLiteracy: 2]),
            Option(text: "Behind the scenes at a five-star hotel",
                   weights: [.hospitality: 2, .businessManagement: 1]),
            Option(text: "How a teenager turned an idea into a company",
                   weights: [.entrepreneurship: 2]),
        ]),
        Question(prompt: "What would your friends say you're good at?", options: [
            Option(text: "Convincing people",
                   weights: [.marketing: 2, .entrepreneurship: 1]),
            Option(text: "Working with numbers",
                   weights: [.finance: 2]),
            Option(text: "Taking charge of a group",
                   weights: [.businessManagement: 2]),
            Option(text: "Being careful with money",
                   weights: [.personalFinancialLiteracy: 2]),
        ]),
        Question(prompt: "A local café is losing customers. What would you look at first?", options: [
            Option(text: "What it sells, and whether to change it",
                   weights: [.entrepreneurship: 2, .hospitality: 1]),
            Option(text: "Its ads and social media",
                   weights: [.marketing: 2]),
            Option(text: "Its costs and prices",
                   weights: [.finance: 2, .businessManagement: 1]),
            Option(text: "How it treats its customers",
                   weights: [.hospitality: 2]),
        ]),
        Question(prompt: "Which goal sounds most like you in ten years?", options: [
            Option(text: "Building my own brand or company",
                   weights: [.entrepreneurship: 2, .marketing: 1]),
            Option(text: "Managing a team at a big company",
                   weights: [.businessManagement: 2]),
            Option(text: "A job where I get to travel",
                   weights: [.hospitality: 2]),
            Option(text: "Never having to worry about money",
                   weights: [.personalFinancialLiteracy: 2]),
        ]),
    ]

    static var count: Int { questions.count }

    /// What a finished quiz sets. An event chosen in the quiz wins. Otherwise
    /// an event the student already had is kept if it belongs to the chosen
    /// cluster and dropped if it does not, since an event from another cluster
    /// would contradict the cluster they just picked.
    static func outcome(cluster: DECACluster,
                        event: DECAEvent?,
                        currentEventCode: String) -> (track: StudyTrack, eventCode: String) {
        if let event { return (event.recommendedStudyTrack, event.code) }
        if let held = DECAEvents.event(forCode: currentEventCode), held.cluster == cluster {
            return (held.recommendedStudyTrack, held.code)
        }
        return (.cluster(cluster), "")
    }

    static func step(_ index: Int) -> QuizStep {
        let question = questions[index]
        return QuizStep(prompt: question.prompt, options: question.options.map(\.text))
    }

    struct Match: Identifiable, Equatable {
        let cluster: DECACluster
        let score: Int
        let maximum: Int
        /// The answers that pulled hardest toward this cluster, at most two,
        /// so the result can say why rather than only what.
        let reasons: [String]
        /// Tie-breaks: more main pulls first, then the earliest one.
        let strongPicks: Int
        let firstStrongPick: Int

        var id: DECACluster { cluster }

        /// Share of what this cluster could have scored. Dividing by the
        /// cluster's own maximum is what keeps the questions from favouring
        /// whichever cluster happens to appear in more answers.
        var percent: Int {
            guard maximum > 0 else { return 0 }
            return Int((Double(score) / Double(maximum) * 100).rounded())
        }
    }

    /// The most a cluster can score across the whole quiz.
    static func maximum(for cluster: DECACluster) -> Int {
        questions.reduce(0) { total, question in
            total + (question.options.map { $0.weights[cluster] ?? 0 }.max() ?? 0)
        }
    }

    /// All six clusters, best match first. `picks[i]` is the option chosen for
    /// question `i`; nil or out of range counts as unanswered.
    static func rank(_ picks: [Int?]) -> [Match] {
        let chosen: [(question: Int, option: Option)] = picks.enumerated().compactMap { index, pick in
            guard let pick,
                  questions.indices.contains(index),
                  questions[index].options.indices.contains(pick) else { return nil }
            return (index, questions[index].options[pick])
        }

        let matches = DECACluster.allCases.map { cluster -> Match in
            let strong = chosen.filter { $0.option.weights[cluster] == 2 }
            let weak = chosen.filter { $0.option.weights[cluster] == 1 }
            return Match(cluster: cluster,
                         score: strong.count * 2 + weak.count,
                         maximum: maximum(for: cluster),
                         reasons: (strong + weak).prefix(2).map(\.option.text),
                         strongPicks: strong.count,
                         firstStrongPick: strong.first?.question ?? Int.max)
        }

        let order = DECACluster.allCases
        return matches.sorted { a, b in
            // Compare score / maximum exactly, without rounding to a percent.
            let left = a.score * b.maximum
            let right = b.score * a.maximum
            if left != right { return left > right }
            if a.strongPicks != b.strongPicks { return a.strongPicks > b.strongPicks }
            if a.firstStrongPick != b.firstStrongPick { return a.firstStrongPick < b.firstStrongPick }
            return (order.firstIndex(of: a.cluster) ?? 0) < (order.firstIndex(of: b.cluster) ?? 0)
        }
    }
}

// MARK: - Events

enum EventQuiz {

    /// How an event runs, read off which list in `DECAEvents` holds it.
    enum Format {
        case principles, series, teamDecisionMaking, personalFinance
        case operationsResearch, project, businessPlan
        case integratedMarketing, professionalSelling

        /// Team sizes follow DECA's event guidelines. Recheck them with the
        /// catalogue each season; they are here only to rank, and the results
        /// screen tells the student to confirm with their advisor.
        var teamSize: TeamSize {
            switch self {
            case .principles, .series, .personalFinance, .professionalSelling:
                return .solo
            case .teamDecisionMaking:
                return .pair
            case .operationsResearch, .project, .businessPlan, .integratedMarketing:
                return .upToThree
            }
        }

        /// Judged live on a case the student has not seen before.
        var isLive: Bool {
            switch self {
            case .principles, .series, .teamDecisionMaking, .personalFinance: return true
            default: return false
            }
        }

        /// Researched and written ahead, then presented.
        var isPrepared: Bool {
            switch self {
            case .operationsResearch, .project, .businessPlan, .integratedMarketing: return true
            default: return false
            }
        }
    }

    enum TeamSize {
        case solo, pair, upToThree

        var reason: String {
            switch self {
            case .solo:      return "Compete on your own"
            case .pair:      return "Compete with a partner"
            case .upToThree: return "Alone or in a team of up to three"
            }
        }
    }

    private static let formats: [String: Format] = {
        let lists: [([DECAEvent], Format)] = [
            (DECAEvents.principles, .principles),
            (DECAEvents.individualSeries, .series),
            (DECAEvents.teamDecisionMaking, .teamDecisionMaking),
            (DECAEvents.personalFinance, .personalFinance),
            (DECAEvents.businessOperations, .operationsResearch),
            (DECAEvents.projectManagement, .project),
            (DECAEvents.entrepreneurshipWritten, .businessPlan),
            (DECAEvents.integratedMarketing, .integratedMarketing),
            (DECAEvents.professionalSelling, .professionalSelling),
        ]
        var map: [String: Format] = [:]
        for (events, format) in lists {
            for event in events { map[event.code] = format }
        }
        return map
    }()

    static func format(of event: DECAEvent) -> Format {
        formats[event.code] ?? .series
    }

    // MARK: Questions

    enum Question: Hashable {
        case firstYear, teamSize, style, topic
    }

    enum TeamChoice: CaseIterable {
        case solo, team, either

        var text: String {
            switch self {
            case .solo:   return "On my own"
            case .team:   return "With a partner or a small team"
            case .either: return "Either is fine"
            }
        }
    }

    enum Style {
        case live, prepared, pitch, unsure

        var text: String {
            switch self {
            case .live:     return "Solving a case on the spot in front of a judge"
            case .prepared: return "Preparing a project over a few months, then presenting it"
            case .pitch:    return "Pitching or selling something to a judge"
            case .unsure:   return "Not sure yet"
            }
        }

        var reason: String {
            switch self {
            case .live:     return "Judged live on a case"
            case .prepared: return "A prepared project and presentation"
            case .pitch:    return "A pitch to a judge"
            case .unsure:   return ""
            }
        }
    }

    struct Topic {
        let title: String
        let codes: Set<String>
    }

    /// What the events inside a cluster are about. A cluster whose events do
    /// not split by subject has none, and skips the question.
    static func topics(for cluster: DECACluster) -> [Topic] {
        switch cluster {
        case .marketing:
            return [
                Topic(title: "Fashion and retail", codes: ["AAM", "RMS", "BTDM", "BMOR"]),
                Topic(title: "Sports and entertainment", codes: ["SEM", "STDM", "SEOR"]),
                Topic(title: "Advertising and campaigns", codes: ["MCS", "MTDM", "IMCE", "IMCP", "IMCS"]),
                Topic(title: "Sales and customer service", codes: ["PSE", "PMSP", "BSM", "ASM", "FMS"]),
                Topic(title: "Community and charity", codes: ["PMCA", "PMCG"]),
            ]
        case .finance:
            return [
                Topic(title: "Accounting", codes: ["ACT"]),
                Topic(title: "Company finances and investing", codes: ["BFS", "FOR"]),
                Topic(title: "Banking and financial advice", codes: ["FTDM", "FCE"]),
            ]
        case .hospitality:
            return [
                Topic(title: "Hotels and resorts", codes: ["HLM", "HTDM", "HTOR", "HTPS"]),
                Topic(title: "Restaurants and food service", codes: ["RFSM"]),
                Topic(title: "Travel and tourism", codes: ["TTDM", "HTPS"]),
            ]
        case .businessManagement:
            return [
                Topic(title: "Hiring and managing people", codes: ["HRM", "PMCD"]),
                Topic(title: "Law and ethics", codes: ["BLTDM"]),
                Topic(title: "Improving how a business runs", codes: ["BOR", "PMBS"]),
            ]
        case .entrepreneurship:
            return [
                Topic(title: "Inventing a new product or service", codes: ["EIP"]),
                Topic(title: "Starting my own business", codes: ["ESB", "EIB", "ENT", "ETDM"]),
                Topic(title: "Taking a business to another country", codes: ["IBP"]),
                Topic(title: "Buying into a franchise", codes: ["EFB"]),
            ]
        case .personalFinancialLiteracy:
            return []
        }
    }

    /// The pitch option is only offered where the cluster has an event built
    /// around one; elsewhere it would be an answer that matches nothing.
    static func styles(for cluster: DECACluster) -> [Style] {
        let hasPitch = DECAEvents.events(in: cluster).contains {
            let format = format(of: $0)
            return format == .professionalSelling || format == .integratedMarketing
        }
        return hasPitch ? [.live, .prepared, .pitch, .unsure] : [.live, .prepared, .unsure]
    }

    /// The first-year question is skipped where the cluster has no Principles
    /// event, and the topic question where its events do not split by subject.
    static func questions(for cluster: DECACluster) -> [Question] {
        var list: [Question] = []
        if DECAEvents.events(in: cluster).contains(where: { format(of: $0) == .principles }) {
            list.append(.firstYear)
        }
        list += [.teamSize, .style]
        if !topics(for: cluster).isEmpty { list.append(.topic) }
        return list
    }

    static func step(_ question: Question, cluster: DECACluster) -> QuizStep {
        switch question {
        case .firstYear:
            return QuizStep(prompt: "Is this your first year in DECA?",
                            options: ["Yes, it's my first year", "No, I've competed before"])
        case .teamSize:
            return QuizStep(prompt: "Do you want to compete alone or with others?",
                            options: TeamChoice.allCases.map(\.text))
        case .style:
            return QuizStep(prompt: "How would you rather be judged?",
                            options: styles(for: cluster).map(\.text))
        case .topic:
            return QuizStep(prompt: "Which of these interests you most?",
                            options: topics(for: cluster).map(\.title) + ["No preference"])
        }
    }

    // MARK: Ranking

    struct Match: Identifiable, Equatable {
        let event: DECAEvent
        let score: Int
        /// The two strongest things that matched, in plain words.
        let reasons: [String]
        var id: String { event.code }
    }

    /// The cluster's events, best match first. `picks` lines up with
    /// `questions(for:)`. Principles events are left out for a student who
    /// has competed before, because they are for first-year members.
    static func rank(cluster: DECACluster, picks: [Int?]) -> [Match] {
        let asked = questions(for: cluster)
        func pick(_ question: Question) -> Int? {
            guard let index = asked.firstIndex(of: question), picks.indices.contains(index) else { return nil }
            return picks[index]
        }
        func element<T>(_ list: [T], at index: Int?) -> T? {
            guard let index, list.indices.contains(index) else { return nil }
            return list[index]
        }

        let firstYear: Bool? = pick(.firstYear).map { $0 == 0 }
        let team = element(TeamChoice.allCases, at: pick(.teamSize))
        let style = element(styles(for: cluster), at: pick(.style))
        // The last option is "No preference", one past the end of the topics.
        let topic = element(topics(for: cluster), at: pick(.topic))

        var scored: [(match: Match, order: Int)] = []
        for (order, event) in DECAEvents.events(in: cluster).enumerated() {
            let format = format(of: event)
            if format == .principles && firstYear == false { continue }

            var score = 0
            var reasons: [(weight: Int, text: String)] = []
            func add(_ points: Int, _ reason: String? = nil) {
                score += points
                if points > 0, let reason, !reason.isEmpty { reasons.append((points, reason)) }
            }

            if format == .principles && firstYear == true { add(4, "For first-year members") }

            if let topic, topic.codes.contains(event.code) { add(3, topic.title) }

            switch style {
            case .live:
                if format.isLive { add(3, Style.live.reason) }
                else if format == .professionalSelling { add(1) }
            case .prepared:
                if format.isPrepared { add(3, Style.prepared.reason) }
                else if format == .professionalSelling { add(1) }
            case .pitch:
                if format == .professionalSelling { add(3, Style.pitch.reason) }
                else if format == .integratedMarketing { add(2, Style.pitch.reason) }
                else if event.code == "PMSP" { add(1) }
            case .unsure, .none:
                break
            }

            let size = format.teamSize
            switch team {
            case .solo:
                if size == .pair { add(-3) } else { add(2, size.reason) }
            case .team:
                if size == .solo { add(-3) } else { add(2, size.reason) }
            case .either, .none:
                break
            }

            let best = reasons.sorted { $0.weight > $1.weight }.prefix(2).map(\.text)
            scored.append((Match(event: event, score: score, reasons: best), order))
        }

        return scored
            .sorted { $0.match.score != $1.match.score ? $0.match.score > $1.match.score : $0.order < $1.order }
            .map(\.match)
    }
}
