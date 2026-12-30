//
//  PreparedEvent.swift
//  LCVI DECA Study App
//
//  Help for the events that are prepared ahead of the day: a written entry or
//  a pitch deck, then a presentation to a judge.
//
//  The section names, their order and the limits are the facts of the DECA
//  Guide for 2026–27, read from its own event pages. Every explanation,
//  checklist and judge question here is written for this app and is not DECA
//  material. Recheck `season` and the facts under it each summer, when the new
//  guide comes out.
//

import Foundation

struct PreparedEvent: Identifiable {
    enum Kind: String, CaseIterable {
        case operationsResearch, projectManagement, innovation, startUp
        case independent, franchise, international, campaign, selling
    }

    enum Entry: Equatable {
        case pages(Int)
        case slides(Int)
        /// Nothing handed in under DECA's guide: the presentation is the entry.
        case none

        var name: String {
            switch self {
            case .pages:  return "Written entry"
            case .slides: return "Pitch deck"
            case .none:   return "Presentation"
            }
        }

        var limit: String? {
            switch self {
            case .pages(let n):  return "\(n) pages"
            case .slides(let n): return "\(n) slides"
            case .none:          return nil
            }
        }
    }

    struct Check: Identifiable, Hashable {
        /// Stored, so never renumbered. Add a new one at the end of its section.
        let id: String
        let text: String
    }

    struct Section: Identifiable {
        let id: String
        let title: String
        /// What the section is for, in a line or two.
        let about: String
        let checks: [Check]
        var isOptional = false
    }

    struct Question: Identifiable, Hashable {
        let id: String
        let text: String
        /// What a good answer does.
        let tip: String
    }

    let kind: Kind
    let name: String
    let codes: [String]
    let entry: Entry
    let team: String
    /// Who the students are, and who the judge is.
    let role: String
    let judge: String
    let sections: [Section]
    let questions: [Question]

    var id: String { kind.rawValue }
    var checks: [Check] { sections.flatMap(\.checks) }

    /// The sections a student talks through in front of the judge.
    var spokenSections: [Section] {
        sections.filter { !$0.isOptional && !$0.id.hasSuffix(".bibliography") && $0.id != "selling.research" }
    }

    /// Minutes with the judge, their questions included.
    static let minutes = 15

    static let season = "2026–27"

    /// The next season's guide is out by now, so the limits need checking.
    static func isOutOfDate(on date: Date = Date()) -> Bool {
        let cut = DateComponents(calendar: Calendar(identifier: .gregorian), year: 2027, month: 7, day: 1).date
        return cut.map { date >= $0 } ?? false
    }

    static func guide(forCode code: String?) -> PreparedEvent? {
        guard let code else { return nil }
        return all.first { $0.codes.contains(code) }
    }

    /// This season's brief for an event that has one.
    static func topic(forCode code: String) -> String? {
        switch code {
        case "BOR", "BMOR", "FOR", "HTOR", "SEOR":
            return "Work with a local business to find out what keeps its customers coming back. Then plan how it can keep more of them, for example with a loyalty program or more personal service."
        case "PSE":
            return "You sell a platform that joins AI customer service with retail analytics. The owner of a regional retail chain wants faster replies, lower staffing costs and better control of stock."
        case "HTPS":
            return "You sell group trips built around experiences, such as food or adventure tours, for a tour wholesaler. A local travel agency wants to move on from bus tours and reach younger travellers."
        case "FCE":
            return "You advise a small-business owner in their late 50s who is starting to plan for retirement. They want to compare selling the business, passing it on or winding it down."
        default:
            return nil
        }
    }

    // MARK: - Building

    private static func section(_ kind: Kind, _ id: String, _ title: String, _ about: String,
                                optional: Bool = false, _ checks: String...) -> Section {
        Section(id: "\(kind.rawValue).\(id)", title: title, about: about,
                checks: checks.enumerated().map { Check(id: "\(kind.rawValue).\(id).\($0.offset)", text: $0.element) },
                isOptional: optional)
    }

    private static func bibliography(_ kind: Kind) -> Section {
        section(kind, "bibliography", "Bibliography", "Every source you used. This section is required.",
                "Every figure in the entry has a source listed here",
                "Interviews and surveys you ran are listed too")
    }

    private static func appendix(_ kind: Kind, _ unit: String) -> Section {
        section(kind, "appendix", "Appendix",
                "Extra material that supports the entry. It counts toward the \(unit) limit.", optional: true,
                "Nothing a judge needs is only in the appendix")
    }

    private static func questions(_ kind: Kind, _ rows: [(String, String)]) -> [Question] {
        rows.enumerated().map { Question(id: "\(kind.rawValue).q\($0.offset)", text: $0.element.0, tip: $0.element.1) }
    }

    // MARK: - Shared sections

    private static func problem(_ kind: Kind) -> Section {
        section(kind, "problem", "Problem and business opportunity",
                "The need you found, why it matters and why now is the time.",
                "The problem is stated in one sentence",
                "You name the cause, as well as the symptom",
                "A figure shows how many people have the problem")
    }

    private static func customers(_ kind: Kind) -> Section {
        section(kind, "customers", "Customer segments and channels",
                "Who will buy, and how you will reach and serve them.",
                "Each segment is a group you could count",
                "You say what these customers do today instead",
                "Each channel has a reason it suits that customer")
    }

    private static func advantage(_ kind: Kind) -> Section {
        section(kind, "advantage", "Unique value proposition and competitive advantage",
                "One clear reason to choose you, and what stops a rival from copying it.",
                "The value proposition fits in one sentence",
                "Two or more real competitors are named and compared",
                "You say what would be hard to copy")
    }

    private static func solution(_ kind: Kind) -> Section {
        section(kind, "solution", "Solution",
                "What you will sell, and how each feature answers the problem.",
                "Every feature links back to part of the problem",
                "Something shows it can really be built or run")
    }

    private static func financials(_ kind: Kind) -> Section {
        section(kind, "financials", "Detailed financials",
                "Projected income and expenses, and how you will raise the money. Choose the statements that suit your business.",
                "Monthly income statement and cash flow for the first year",
                "Balance sheet at the end of the first year",
                "Three-year plan with a short note on growth",
                "Where the money comes from and how it is repaid",
                "The totals agree from one statement to the next")
    }

    private static func ask(_ kind: Kind, _ title: String) -> Section {
        section(kind, "ask", title,
                "Why the idea is workable, and exactly how much money you want.",
                "The amount you are asking for is a number",
                "You say what the money will pay for",
                "The funder can see how they get it back")
    }

    // MARK: - Shared questions

    private static let planQuestions: [(String, String)] = [
        ("Why would a customer choose you over what they use now?",
         "Name what they use now, then give one difference that matters to them."),
        ("What is your biggest risk in the first year?",
         "Name a real one and the step you would take to reduce it."),
        ("How did you work out your sales forecast?",
         "Walk through it: how many customers, how often and at what price."),
        ("How many sales do you need to break even?",
         "Give the number, then the fixed costs and contribution behind it."),
        ("What will you do if a larger company copies you?",
         "Point to something they could not copy quickly, such as a supplier agreement."),
        ("Why are you the right people to run this?",
         "Link one skill each of you has to a job in the plan."),
        ("What would you do with twice the money?",
         "Say what you would speed up, and what you would leave alone."),
        ("When would you decide this is not working?",
         "Give a measure and a date, not a feeling.")
    ]

    // MARK: - Events

    static let all: [PreparedEvent] = [
        PreparedEvent(
            kind: .operationsResearch,
            name: "Business operations research",
            codes: ["BOR", "BMOR", "FOR", "HTOR", "SEOR"],
            entry: .pages(20), team: "1 to 3 people",
            role: "Consultants the business has hired",
            judge: "The owner or manager of the business",
            sections: [
                section(.operationsResearch, "summary", "Executive summary",
                        "One to three pages that cover the whole project. Write it last.",
                        "It gives the main finding and the main recommendation",
                        "It includes the cost of the plan",
                        "Someone who reads only this page understands the project"),
                section(.operationsResearch, "introduction", "Introduction",
                        "The business, what it sells, who buys it and what it does about this year's topic now.",
                        "The business and its purpose",
                        "Its main products or services",
                        "The target market, by who they are and how they live",
                        "What it already does about this year's topic"),
                section(.operationsResearch, "methods", "Research methods used in the study",
                        "How you studied the question, and why you chose those methods.",
                        "Each method has a reason",
                        "You say how many people took part and how you chose them",
                        "You used primary and secondary research"),
                section(.operationsResearch, "findings", "Findings and conclusions of the study",
                        "What the research showed, then what it means for the business.",
                        "Findings are facts, kept apart from your conclusions",
                        "Charts have a title and a sample size",
                        "Every conclusion rests on a finding you show"),
                section(.operationsResearch, "plan", "Proposed strategic plan",
                        "What the business should do, when, and how it will know it worked.",
                        "Each objective can be measured",
                        "Each activity answers a finding",
                        "There is a timeline",
                        "Each objective has a performance indicator"),
                section(.operationsResearch, "budget", "Proposed budget",
                        "What the plan costs, and what the business gets back.",
                        "Every activity in the plan has a cost",
                        "Costs come from real quotes or prices",
                        "The return on investment is worked out"),
                bibliography(.operationsResearch),
                appendix(.operationsResearch, "page")
            ],
            questions: questions(.operationsResearch, [
                ("Why did you choose these research methods?",
                 "Match each method to the question it answered."),
                ("How do you know your sample represents our customers?",
                 "Give the number, say how you chose them and admit any gap."),
                ("What surprised you most in the findings?",
                 "Pick one result and say how it changed the plan."),
                ("Which part of the plan should I do first if I can only afford one?",
                 "Choose one, and give the finding that supports it."),
                ("How long before I get my money back?",
                 "Give the months, then the sums behind them."),
                ("My staff are busy. Who would run this?",
                 "Name a role and the hours it takes each week."),
                ("How would I know in three months that it is working?",
                 "Give one indicator, where it stands now and the target."),
                ("What did customers say that I will not like hearing?",
                 "Be honest and polite, and go straight to what to do about it.")
            ])),

        PreparedEvent(
            kind: .projectManagement,
            name: "Project management",
            codes: ["PMBS", "PMCD", "PMCA", "PMCG", "PMFL", "PMSP"],
            entry: .pages(20), team: "1 to 3 people",
            role: "Project managers",
            judge: "Someone scoring how you managed the project",
            sections: [
                section(.projectManagement, "summary", "Executive summary",
                        "One to three pages that cover the whole project. Write it last.",
                        "It says what you did and what changed because of it",
                        "The key results are figures"),
                section(.projectManagement, "initiating", "Initiating",
                        "The need you saw, and what the project would and would not do.",
                        "The need or opportunity, with evidence",
                        "The scope: purpose, reasons and expected benefits"),
                section(.projectManagement, "planning", "Planning and organizing",
                        "The plan as it stood before you started.",
                        "Goals that can be measured",
                        "Who did what, and why it suited them",
                        "Two to four milestones, each with a date",
                        "The measures you would use to judge quality",
                        "Risks, their effect and your response",
                        "A budget that counts donated goods and services too"),
                section(.projectManagement, "execution", "Execution",
                        "What you did, with proof.",
                        "The work is told in the order it happened",
                        "Photos or records show it took place"),
                section(.projectManagement, "monitoring", "Monitoring and controlling",
                        "How you kept track, and what you did when something slipped.",
                        "How you checked the schedule, the budget and the quality",
                        "At least one problem, with how you dealt with it"),
                section(.projectManagement, "closing", "Closing the project",
                        "How it turned out against the plan, and what you learned.",
                        "Each planned measure has its result beside it",
                        "What worked and what did not, for each stage",
                        "Advice for the next team"),
                bibliography(.projectManagement),
                appendix(.projectManagement, "page")
            ],
            questions: questions(.projectManagement, [
                ("How did you decide this project was needed?",
                 "Give the evidence you had before you started."),
                ("What was the hardest risk to manage?",
                 "Say what you planned, what happened and what you did."),
                ("Tell me about a time the plan changed.",
                 "Name the cause, the decision and who made it."),
                ("How did you divide the work?",
                 "Link each person's job to a strength of theirs."),
                ("Which result are you least happy with?",
                 "Pick a real one, and say what you would do differently."),
                ("How do you know the project made the difference?",
                 "Compare before and after, and admit what else could explain it."),
                ("How did you keep to your budget?",
                 "Give planned against actual, then the largest gap."),
                ("What would you tell next year's team?",
                 "One lesson about managing the project, with the reason for it.")
            ])),

        PreparedEvent(
            kind: .innovation,
            name: "Innovation plan",
            codes: ["EIP"],
            entry: .slides(20), team: "1 to 3 people",
            role: "Entrepreneurs with a new idea",
            judge: "An investor deciding if the idea is worth exploring",
            sections: [
                section(.innovation, "overview", "Overview",
                        "The idea, the need it meets and the value it creates.",
                        "The idea fits in one sentence",
                        "A stranger could repeat it after reading the slide once"),
                section(.innovation, "opportunity", "Business opportunity",
                        "The need behind the idea, what causes it and how large it is.",
                        "You name the cause, as well as the symptom",
                        "A figure shows how large the need is",
                        "You say why it matters now"),
                section(.innovation, "customers", "Customer segments",
                        "Who has this need, how they behave and why you chose them.",
                        "Each segment is a group you could count",
                        "You say what these customers do today instead"),
                section(.innovation, "value", "Unique value proposition",
                        "One clear reason your idea beats what people use now.",
                        "The value proposition fits in one sentence",
                        "Two or more alternatives are named and compared"),
                section(.innovation, "solution", "Solution",
                        "The main features, and the part of the need each one meets.",
                        "Every feature links back to the need",
                        "Something shows it could really be made"),
                section(.innovation, "conclusion", "Conclusion",
                        "Whether the idea is workable, and what it could achieve.",
                        "Your conclusion rests on figures or stated assumptions",
                        "It says what the next step would be"),
                bibliography(.innovation),
                appendix(.innovation, "slide")
            ],
            questions: questions(.innovation, [
                ("Who has told you they would use this?",
                 "Say who you asked, how many and what they said."),
                ("What do people do now without your product?",
                 "Name the real alternative, even if it is doing nothing."),
                ("What part of this is new?",
                 "Point to one thing and compare it with the closest rival."),
                ("Which assumption worries you most?",
                 "Name it, then say how you would test it cheaply."),
                ("Could this be built with today's technology?",
                 "Give an example of the same part working somewhere else."),
                ("Why these customers first?",
                 "Show they feel the need most and are easy to reach."),
                ("How large could this get?",
                 "Count the customers and show the sum."),
                ("What would you do next with a small budget?",
                 "Describe one test and what result would make you go on.")
            ])),

        PreparedEvent(
            kind: .startUp,
            name: "Start-up business plan",
            codes: ["ESB"],
            entry: .slides(20), team: "1 to 3 people",
            role: "Entrepreneurs with a business to launch",
            judge: "Someone who could fund the business",
            sections: [
                section(.startUp, "overview", "Overview and business concept",
                        "One slide with the idea and how it makes money.",
                        "It fits on one slide",
                        "It says who pays and for what"),
                problem(.startUp), customers(.startUp), advantage(.startUp), solution(.startUp),
                section(.startUp, "revenue", "Revenue and key metrics",
                        "How money comes in, what it costs to run and what you will track.",
                        "A price or a price range for each thing you sell",
                        "The main expenses are listed",
                        "The figures you will track each month"),
                ask(.startUp, "Conclusion and financial request"),
                bibliography(.startUp),
                appendix(.startUp, "slide")
            ],
            questions: questions(.startUp, planQuestions)),

        PreparedEvent(
            kind: .independent,
            name: "Independent business plan",
            codes: ["EIB"],
            entry: .pages(20), team: "1 to 3 people",
            role: "Entrepreneurs proposing a new business",
            judge: "A bank or venture capital official",
            sections: [
                section(.independent, "summary", "Executive summary",
                        "One to three pages on the business model. Write it last.",
                        "It says what you sell, who buys it and how you profit",
                        "It includes the amount you are asking for"),
                problem(.independent), customers(.independent), advantage(.independent), solution(.independent),
                section(.independent, "revenue", "Revenue model and key metrics",
                        "How money comes in, what a customer is worth over time and what you will track.",
                        "The value of a customer over time is worked out",
                        "The cost of running the business",
                        "The figures you will track each month"),
                section(.independent, "costs", "Cost structure",
                        "What it costs to win customers, deliver to them and pay staff.",
                        "The cost of winning one customer",
                        "Distribution and staff costs",
                        "Fixed and variable costs are kept apart"),
                financials(.independent),
                ask(.independent, "Conclusion and financing request"),
                bibliography(.independent),
                appendix(.independent, "page")
            ],
            questions: questions(.independent, planQuestions)),

        PreparedEvent(
            kind: .franchise,
            name: "Franchise business plan",
            codes: ["EFB"],
            entry: .pages(20), team: "1 to 3 people",
            role: "People who want to buy a franchise",
            judge: "Someone who could fund the business",
            sections: [
                section(.franchise, "summary", "Executive summary",
                        "One to three pages on the franchise and why it is a good opportunity. Write it last.",
                        "It names the franchise and the location",
                        "It includes the amount you are asking for"),
                section(.franchise, "history", "Business history, background and objectives",
                        "The company, what it asks of a franchisee and what you aim to do.",
                        "What made the company successful, and what it struggles with",
                        "The fees and conditions of the franchise",
                        "Short-term and long-term objectives"),
                section(.franchise, "environment", "Business environment",
                        "The outside conditions that could affect the business.",
                        "Economic and demographic conditions near your location",
                        "The rules and technology that apply"),
                section(.franchise, "products", "Products and services",
                        "What you will offer, and how it meets local needs within the franchise's rules.",
                        "What the franchise lets you change, and what it does not"),
                section(.franchise, "market", "Present market",
                        "Your customers, how the market is growing, your prices and the seasons.",
                        "The target customers near your location",
                        "Growth, with a source",
                        "How the seasons change sales"),
                section(.franchise, "competition", "Competition",
                        "Your main rivals, and how the franchise compares.",
                        "Each rival's strengths and weaknesses",
                        "At least one way the franchise is weaker"),
                section(.franchise, "marketing", "Marketing plan",
                        "What the franchise already does, and what you will add locally.",
                        "National marketing is kept apart from local",
                        "Each activity has a cost"),
                section(.franchise, "management", "Management and organization",
                        "Who runs the business, and how you will staff it as it grows.",
                        "An organization chart",
                        "How you will develop leaders and replace them"),
                section(.franchise, "resources", "Business resources",
                        "The equipment, suppliers, people and training you need.",
                        "Equipment and suppliers, with costs",
                        "Training, and how you will check quality"),
                section(.franchise, "financial", "Financial plan and data",
                        "Where the money comes from, and whether the business can last.",
                        "A two-year projected operating statement",
                        "A one-year projected cash flow statement",
                        "Franchise fees and royalties are included",
                        "The totals agree from one statement to the next"),
                section(.franchise, "conclusion", "Conclusion",
                        "Why the franchise is worth funding, and how much you want.",
                        "The amount you are asking for is a number",
                        "The figures in the plan support it"),
                bibliography(.franchise),
                appendix(.franchise, "page")
            ],
            questions: questions(.franchise, [
                ("Why a franchise and not your own brand?",
                 "Say what the fee buys you, and what it costs you."),
                ("Why this location?",
                 "Use the customers nearby and the nearest rival."),
                ("What does the franchisor control that you cannot change?",
                 "Give one example and say how you would work within it."),
                ("How do royalties affect your profit?",
                 "Show the percentage and what it comes to in dollars."),
                ("What happens if the parent company gets bad press?",
                 "Say what you would do locally in the first week."),
                ("How long until you break even?",
                 "Give the month, then the sales it depends on."),
                ("Who will you hire first?",
                 "Name the role and what it frees you to do."),
                ("How would you repay me?",
                 "Give the source of the money and the schedule.")
            ])),

        PreparedEvent(
            kind: .international,
            name: "International business plan",
            codes: ["IBP"],
            entry: .pages(20), team: "1 to 3 people",
            role: "Entrepreneurs starting a business in another country",
            judge: "A business executive",
            sections: [
                section(.international, "summary", "Executive summary",
                        "One to three pages on the business model. Write it last.",
                        "It names the country and says why you chose it",
                        "It includes the amount you are asking for"),
                section(.international, "situation", "Analysis of the international business situation",
                        "The country's economy, government, laws, people and customs, and what they mean for you.",
                        "The economic system and foreign investment",
                        "How stable the government is, and how it controls trade",
                        "Labour and trade laws, in both countries",
                        "Customs and culture that affect the product",
                        "Trade documents each country needs"),
                problem(.international), customers(.international), advantage(.international), solution(.international),
                section(.international, "revenue", "Revenue and key metrics",
                        "How money comes in, what it costs and what you will track.",
                        "Prices, in the local currency too",
                        "Costs of winning customers, delivery and staff",
                        "What happens if the exchange rate moves"),
                financials(.international),
                ask(.international, "Conclusion and financing request"),
                bibliography(.international),
                appendix(.international, "page")
            ],
            questions: questions(.international, [
                ("Why this country and not its neighbour?",
                 "Compare the two on one figure and one rule."),
                ("What would you change about the product for this market?",
                 "Tie the change to a custom or a law you found."),
                ("How would a tariff change your price?",
                 "Work one example through to the customer's price."),
                ("What if the currency falls by a tenth?",
                 "Say who absorbs it, and what you would do ahead of time."),
                ("Who on the ground will help you?",
                 "Name the kind of partner and what they would do."),
                ("Which law gave you the most trouble?",
                 "Name it, and the step that keeps you within it."),
                ("How will you know the idea works before you spend it all?",
                 "Describe a small first step with a measure and a date."),
                ("What would make you leave the market?",
                 "Give a measure and a date, not a feeling.")
            ])),

        PreparedEvent(
            kind: .campaign,
            name: "Integrated marketing campaign",
            codes: ["IMCE", "IMCP", "IMCS"],
            entry: .slides(20), team: "1 to 3 people",
            role: "Account managers at a marketing agency",
            judge: "A client who might hire you",
            sections: [
                section(.campaign, "overview", "Overview",
                        "One slide on the campaign and the opportunity behind it.",
                        "It fits on one slide",
                        "It says what the client gains"),
                section(.campaign, "description", "Description of the event, product or service and its company",
                        "What you are promoting, and who is behind it.",
                        "The company is real and described in a few lines",
                        "What makes the offer worth promoting"),
                section(.campaign, "objectives", "Campaign objectives",
                        "What the campaign should achieve.",
                        "Each objective has a figure and a date"),
                section(.campaign, "market", "Campaign target market",
                        "The people the campaign is for.",
                        "Who they are and how they live",
                        "Why them, and not everyone"),
                section(.campaign, "research", "Research, insights and connection to the campaign",
                        "What shapes the audience, what media they use and how that led to your plan.",
                        "Cultural, economic or technological influences",
                        "What media they use, with a source",
                        "Each insight leads to something in the campaign"),
                section(.campaign, "strategy", "Campaign strategy, activities and schedule",
                        "What will run, where and when, over no more than 45 days.",
                        "The campaign lasts 45 days or less",
                        "A calendar shows every activity and channel",
                        "Creative samples you made yourself",
                        "The same message runs through every channel"),
                section(.campaign, "budget", "Proposed budget",
                        "What the campaign costs, and why it is worth it.",
                        "Every activity in the schedule has a cost",
                        "The likely return is worked out"),
                section(.campaign, "impact", "Impact and measurement",
                        "The figures that will show whether it worked.",
                        "Every objective has an indicator",
                        "You say how each one is measured"),
                bibliography(.campaign),
                appendix(.campaign, "slide")
            ],
            questions: questions(.campaign, [
                ("What one idea holds the campaign together?",
                 "Say it in a sentence, then show it in two channels."),
                ("Why did you choose these channels?",
                 "Use what your research says the audience watches or reads."),
                ("If I cut the budget by a quarter, what goes?",
                 "Drop the weakest activity, and say what it costs the results."),
                ("How will I know sales came from the campaign?",
                 "Name the tracking, such as a code or a survey at checkout."),
                ("What if the first week does badly?",
                 "Say which figure you would check and what you would switch."),
                ("How is this different from our last campaign?",
                 "Point to the audience or the message, with a reason."),
                ("Could a post like this upset anyone?",
                 "Show you thought about it, and who would approve each post."),
                ("What happens on day 46?",
                 "Say what the client keeps, such as a mailing list.")
            ])),

        PreparedEvent(
            kind: .selling,
            name: "Professional selling and consulting",
            codes: ["PSE", "HTPS", "FCE"],
            entry: .none, team: "1 person",
            role: "A salesperson or financial consultant",
            judge: "The buyer or client in this year's scenario",
            sections: [
                section(.selling, "research", "Before you present",
                        "Know the company you represent, what it sells and the person you are meeting.",
                        "A real company and product to represent",
                        "What the client in the scenario wants",
                        "Three likely objections, with an answer for each"),
                section(.selling, "opening", "Opening",
                        "Start the conversation and show you can be trusted.",
                        "Your greeting and your reason for coming",
                        "One line that shows you know their business"),
                section(.selling, "needs", "Assessing needs",
                        "Find out what the client wants before you offer anything.",
                        "Three open questions to ask",
                        "You repeat their needs back in your own words"),
                section(.selling, "value", "Positioning value",
                        "Join each feature to a benefit this client asked for.",
                        "Each feature has a benefit in their terms",
                        "Features they do not need are left out"),
                section(.selling, "recommendation", "Solution recommendation",
                        "Recommend something specific, and answer their doubts.",
                        "One clear recommendation, with a price",
                        "Proof, such as a case or a demonstration"),
                section(.selling, "closing", "Closing and follow-up",
                        "Ask for a decision, and agree what happens next.",
                        "The words you will use to ask for the sale",
                        "A next step with a date")
            ],
            questions: questions(.selling, [
                ("This costs more than I expected. Why should I pay it?",
                 "Go back to what the problem costs them now."),
                ("We already have a supplier for this. Why change?",
                 "Ask what they would improve, then answer that."),
                ("Can I think about it and call you?",
                 "Agree, find out what is holding them back and set a date."),
                ("What happens if it goes wrong after I buy?",
                 "Give the support they get, and how fast."),
                ("Who else like me have you worked with?",
                 "Use an example close to theirs, with a result."),
                ("What would you leave out to lower the price?",
                 "Take out what they need least, and say what they lose."),
                ("How long until I see a difference?",
                 "Give a time and the first sign they would notice."),
                ("What have I not asked you that I should?",
                 "Raise an honest limit and how you handle it.")
            ]))
    ]
}
