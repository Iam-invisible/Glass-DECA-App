//
//  JudgeQuestions.swift
//  LCVI DECA Study App
//
//  What a judge might ask once a roleplay is over, and the words that suggest
//  a student has covered an indicator.
//
//  There is one question for each indicator a roleplay can carry, worded so it
//  fits every scenario with that indicator, and a set that fits any scenario.
//  `Scripts/check_roleplays.py` fails if a roleplay's indicator has none.
//
//  Original practice questions written for this app. They are NOT official
//  DECA Ontario or DECA Inc. judge questions.
//

import Foundation

struct JudgeQuestion: Identifiable, Hashable {
    let text: String
    /// What a good answer does.
    let tip: String
    /// The indicator it tests, or nil for one that fits any scenario.
    var code: String? = nil

    var id: String { text }
}

enum JudgeQuestions {
    struct Entry {
        let code: String
        let question: JudgeQuestion
        /// Lowercase. The last word of each matches the start of a spoken
        /// word, so "segment" also finds "segmentation".
        let cues: [String]
    }

    static let count = 2
    static let secondsToAnswer = 60

    /// Two questions for one practice: one on an indicator the scenario is
    /// judged on, then one that fits any scenario. `asked` holds the ones this
    /// student has just had, which come last.
    static func pick(for prompt: RoleplayPromptData, avoiding asked: Set<String> = []) -> [JudgeQuestion] {
        func first(_ pool: [JudgeQuestion]) -> JudgeQuestion? {
            pool.filter { !asked.contains($0.id) }.randomElement() ?? pool.randomElement()
        }
        let own = prompt.performanceIndicators.compactMap { byCode[$0]?.question }
        // Only these are a sales meeting. The generated ones for the selling
        // events ask for a recommendation, and a finance client is not a buyer.
        let isSelling = prompt.eventType == RoleplayFormat.professionalSelling.label && prompt.cluster != .finance
        var picked = [first(own), first(isSelling ? selling : general)].compactMap { $0 }
        // A scenario the student wrote may name no indicator Glass knows.
        while picked.count < count, let extra = general.filter({ !picked.contains($0) }).randomElement() {
            picked.append(extra)
        }
        return picked
    }

    static let byCode: [String: Entry] = Dictionary(
        (marketing + finance + hospitality + business + entrepreneurship + personal).map { ($0.code, $0) },
        uniquingKeysWith: { first, _ in first })

    private static func j(_ code: String, _ text: String, _ tip: String, _ cues: [String]) -> Entry {
        Entry(code: code, question: JudgeQuestion(text: text, tip: tip, code: code), cues: cues)
    }

    private static func g(_ text: String, _ tip: String) -> JudgeQuestion {
        JudgeQuestion(text: text, tip: tip)
    }

    // MARK: - Any scenario

    static let general: [JudgeQuestion] = [
        g("What would this cost us, and how did you reach that figure?",
          "Gives a rough number and says what it is made of. An honest estimate beats a vague promise."),
        g("What is the biggest risk in your recommendation?",
          "Names one real risk, then says how you would reduce it."),
        g("How would we know in three months whether this has worked?",
          "Picks one measure and gives the number that would count as success."),
        g("If we could only do one part of this, which part would you keep?",
          "Chooses one straight away and explains what it does that the rest cannot."),
        g("What did you consider and decide against?",
          "Describes a second option fairly, then gives the reason it lost."),
        g("Who else needs to agree before we start?",
          "Names the people affected and what each of them would want to know."),
        g("What should I do first, tomorrow morning?",
          "Gives one small step with a person responsible for it."),
        g("Some of our staff will not like this. What would you say to them?",
          "Takes the worry seriously, then explains what changes for them and what help they get."),
        g("What information were you missing when you made this recommendation?",
          "Admits one gap and says how you would fill it before spending much."),
        g("What happens if we do nothing?",
          "Describes the likely result of waiting, using a fact from the scenario."),
        g("How would you explain this to someone who has never heard of the problem?",
          "Says the problem in one sentence and the answer in the next, with no jargon."),
        g("What would make you change your mind about this?",
          "Names a result or a fact that would prove the plan wrong."),
        g("How long will it take before we see a difference?",
          "Gives a realistic time, and an early sign to watch for before then."),
        g("What would our competitors do if they saw us doing this?",
          "Names a likely response and why your plan still holds up."),
        g("You have thirty seconds left. Why should I say yes?",
          "Repeats the main benefit and the evidence for it, then asks for the decision.")
    ]

    /// Asked in place of the general set when the event is a sales meeting.
    static let selling: [JudgeQuestion] = [
        g("Your price is higher than the quote I already have. Why should I pay more?",
          "Asks what the other quote includes, then ties the difference to something this customer said they need."),
        g("I need to think about it. Can you call me next month?",
          "Finds out what is behind the delay and agrees a small next step with a date."),
        g("What happens if this does not work for us after we buy?",
          "Explains the support or terms you can offer, without promising what you cannot deliver."),
        g("How is this different from what we use now?",
          "Uses a problem the customer described and shows what would change for them."),
        g("Which of your other customers have had the same problem?",
          "Describes a similar situation in general terms and does not invent a client."),
        g("I like it, but my budget is fixed. What can you do?",
          "Changes what is included before cutting the price, and checks what matters most.")
    ]

    // MARK: - Marketing

    static let marketing: [Entry] = [
        j("MK:001", "How does this fit with the rest of our marketing?",
          "Names the overall goal and shows how this plan supports it.",
          ["marketing strateg", "marketing plan", "marketing mix", "target market"]),
        j("MK:002", "How low could our price go before this stopped making sense?",
          "Starts from our costs, then what customers would still pay for.",
          ["pric", "markup", "margin", "discount"]),
        j("MK:003", "Why would our distributors or retailers go along with this?",
          "Says what each partner gains and what they are being asked to do.",
          ["distributor", "wholesaler", "retailer", "channel", "supplier"]),
        j("MK:004", "Why did you choose that mix of promotion over spending it all on ads?",
          "Matches each kind of promotion to a job, such as reaching new people or closing a sale.",
          ["promotional mix", "public relations", "personal selling", "sales promotion", "advertis"]),
        j("MK:005", "What did you learn about our situation before you planned this?",
          "Points to a strength or a threat in the scenario and shows how it shaped the plan.",
          ["situation analysis", "swot", "strength", "weakness", "threat"]),
        j("MK:006", "Which group of customers would you go after first, and why them?",
          "Describes one group clearly and gives evidence they are worth reaching.",
          ["segment", "demographic", "psychographic", "target market", "target customer"]),
        j("MK:007", "How would you find out whether customers really feel that way?",
          "Picks a research method that fits the question and says who you would ask.",
          ["market research", "marketing research", "survey", "focus group", "interview"]),
        j("MK:008", "How do you want customers to see this product next to the others we sell?",
          "Describes its place in the range and checks it does not take sales from another product.",
          ["product mix", "product line", "position"]),
        j("MK:009", "What should an employee say when a customer is unhappy with this?",
          "Gives real words that listen first, then offers something the employee is allowed to do.",
          ["customer service", "customer experience", "listen", "loyal", "satisf"]),
        j("MK:010", "What would you post in the first week, and where?",
          "Names a platform the target customers use and gives one specific post.",
          ["social media", "instagram", "tiktok", "online", "digital", "influencer"]),
        j("MK:011", "How does this affect what people think of our brand?",
          "Says what the brand stands for now and how the plan strengthens it.",
          ["brand"]),
        j("MK:012", "What does the package need to do for the person picking it up?",
          "Covers what it protects or explains, and what makes someone notice it.",
          ["packag", "label"]),
        j("MK:013", "At what point does a customer decide to buy from us, and how does this help?",
          "Names the stage in the buying process and what the customer needs at that moment.",
          ["buying process", "purchase decision", "buying decision", "evaluat", "awareness"]),
        j("MK:014", "How did you decide how much to spend on promotion?",
          "Names the method, such as working back from the goal, and why it suits this business.",
          ["promotional budget", "promotion budget", "percent of sales", "percentage of sales", "objective and task", "budget"]),
        j("MK:015", "Why that place to advertise, and what did you turn down?",
          "Compares cost with how many of the right people would see it.",
          ["reach", "frequency", "impressions", "billboard", "radio", "advertising media", "media"]),
        j("MK:016", "What would you ask a customer before you started selling to them?",
          "Gives an open question that uncovers a need, then says how the answer would change your pitch.",
          ["sales presentation", "objection", "customer needs", "close the sale", "demonstrat"]),
        j("MK:017", "Which number would you look at first to judge this campaign?",
          "Picks a measure tied to the goal, and says what result would make you stop.",
          ["conversion", "click", "return on", "track", "measur", "data"]),
        j("MK:018", "How do we know this will not mislead anyone?",
          "Says what evidence backs the message, or rewords it so that it is true.",
          ["mislead", "truthful", "honest", "legal", "ethic", "false"]),
        j("MK:019", "Where in the store would you put this, and why there?",
          "Chooses a spot customers pass and says what the display would make them do.",
          ["display", "merchandis", "shelf", "store layout", "signage"]),
        j("MK:020", "What do our competitors do better than us?",
          "Gives a competitor real credit, then names a gap they leave open.",
          ["competit"])
    ]

    // MARK: - Finance

    static let finance: [Entry] = [
        j("FI:001", "Which statement should I look at first, and what will it tell me?",
          "Names one statement and says in plain words what it can and cannot show.",
          ["income statement", "balance sheet", "cash flow statement", "financial statement"]),
        j("FI:002", "Is that ratio good or bad for a business like ours?",
          "Compares it with last year or the industry, because a ratio means little on its own.",
          ["ratio", "liquidity", "profit margin", "return on"]),
        j("FI:003", "Why does it matter whether we get the money now or in two years?",
          "Explains that money today can earn a return, and uses a simple figure.",
          ["time value", "present value", "future value", "compound", "discount rate"]),
        j("FI:004", "Why that kind of financing and not another?",
          "Matches how long the money is needed with how long it is borrowed, and names the cost.",
          ["loan", "line of credit", "equity", "bond", "short term", "long term", "financing"]),
        j("FI:005", "What do we do if we go over budget halfway through the year?",
          "Finds the cause first, then says what would be cut or moved.",
          ["budget", "forecast", "variance"]),
        j("FI:006", "Which risk should we insure, and which should we accept?",
          "Sorts risks by how likely and how costly they are.",
          ["risk", "insur", "transfer", "avoid"]),
        j("FI:007", "A good customer keeps paying late. What would you do?",
          "Protects the cash and the relationship, with a clear step such as new terms.",
          ["accounts receivable", "accounts payable", "receivable", "payable", "invoice", "collect"]),
        j("FI:008", "What could a bank or credit union do for us here?",
          "Names a service that fits the need, and what it would cost.",
          ["bank", "credit union", "deposit", "line of credit"]),
        j("FI:009", "How many do we have to sell before we make any money?",
          "Uses fixed costs and what each sale contributes, and shows the sum out loud.",
          ["break even", "breakeven", "fixed cost", "variable cost", "contribution"]),
        j("FI:010", "How would this stop someone taking money from us?",
          "Splits the job between people so that no one person controls it all.",
          ["internal control", "segregat", "separat", "approv", "oversight"]),
        j("FI:011", "Does changing how we value stock change how much money we have?",
          "Explains that profit and tax can change while the goods on the shelf stay the same.",
          ["fifo", "lifo", "first in", "weighted average", "inventory valu", "cost of goods"]),
        j("FI:012", "Where is our cash stuck right now?",
          "Points to stock, customers who owe money or bills paid early, using the scenario.",
          ["cash conversion", "days", "cash cycle", "working capital", "cash flow"]),
        j("FI:013", "How long until this pays for itself?",
          "Gives a payback time and says what that figure leaves out.",
          ["payback", "net present value", "npv", "initial investment", "cash inflow"]),
        j("FI:014", "Our records and the bank's do not match. Should I be worried?",
          "Explains ordinary timing differences first, then what would be a warning sign.",
          ["reconcil", "bank statement", "outstanding cheque", "outstanding check", "outstanding deposit"]),
        j("FI:015", "If depreciation is not cash leaving us, why does it matter?",
          "Says it spreads the cost over the years an asset is used, which changes profit and tax.",
          ["depreciat", "amortiz", "useful life", "book value", "straight line"]),
        j("FI:016", "Should we take a supplier's discount for paying early?",
          "Compares the saving with what it would cost to have the cash ready sooner.",
          ["credit terms", "trade discount", "net thirty", "net 30", "early payment", "discount"]),
        j("FI:017", "How do I know an overseas buyer will really pay?",
          "Names a tool such as a letter of credit and explains who carries the risk.",
          ["letter of credit", "export", "import", "documentary", "trade finance"]),
        j("FI:018", "What happens to this deal if the dollar moves against us?",
          "Uses a small example, then offers one way to limit the damage.",
          ["exchange rate", "currency", "hedg", "interest rate", "forward contract"]),
        j("FI:019", "What will an auditor want to see from us?",
          "Names the records they would test, and why an outside view helps.",
          ["audit"]),
        j("FI:020", "When is borrowing better than giving up shares?",
          "Weighs keeping control against fixed payments in a bad year.",
          ["capital structure", "debt", "equity", "leverage", "shareholder"])
    ]

    // MARK: - Hospitality

    static let hospitality: [Entry] = [
        j("HT:001", "How do people who live here gain from more visitors?",
          "Follows the money from a visitor to a local job or business.",
          ["local economy", "local business", "multiplier", "jobs", "tourism", "tourist"]),
        j("HT:002", "What should a guest notice in the first two minutes at the desk?",
          "Describes the welcome and the check that happens behind it.",
          ["front desk", "check in", "check out", "reservation", "front office"]),
        j("HT:003", "Regular guests will see our rates jump around. What do we tell them?",
          "Explains in plain words why rates follow demand, and how a regular can book for less.",
          ["revenue management", "demand", "occupancy", "room rate", "dynamic"]),
        j("HT:004", "Pretend I am a guest who is still upset. What do you say to me?",
          "Listens and apologises before offering a fix, then says when you will follow up.",
          ["apolog", "sorry", "complain", "loyal", "follow up", "compensat"]),
        j("HT:005", "How will you know staff are following this when nobody is watching?",
          "Names a check that leaves a record, such as a temperature log.",
          ["food safety", "sanit", "temperature", "contaminat", "hygiene"]),
        j("HT:006", "Why would someone choose us over the next town?",
          "Names one thing visitors can only get here, and who it appeals to.",
          ["destination", "visitor", "attraction", "tourism"]),
        j("HT:007", "It is the day of the event and something goes wrong. What is your backup?",
          "Picks a likely problem and says who does what in the first ten minutes.",
          ["event", "timeline", "vendor", "backup", "contingency", "venue"]),
        j("HT:008", "Will guests pay more because we are greener?",
          "Separates what saves money from what guests notice, and avoids big claims.",
          ["sustainab", "waste", "energy", "environment", "recycl"]),
        j("HT:009", "Our rooms are full but profit is flat. How is that possible?",
          "Looks at the rate as well as how many rooms are filled.",
          ["occupancy", "average daily rate", "adr", "revpar", "revenue per available"]),
        j("HT:010", "How would you decide whether a dish stays on the menu?",
          "Uses how well it sells and how much it earns.",
          ["menu", "popular", "contribution margin", "food cost"]),
        j("HT:011", "A guest says they have a severe nut allergy. What happens next?",
          "Walks through who is told and what the kitchen changes, without guessing about ingredients.",
          ["allerg", "cross contact", "cross contaminat", "ingredient"]),
        j("HT:012", "Would you reply to a bad review we think is unfair?",
          "Replies calmly in public, takes the detail private, and never argues.",
          ["review", "reputation", "respond", "online"]),
        j("HT:013", "Which term in the contract matters most here?",
          "Names one, such as cancellation, and what it asks of each side.",
          ["contract", "attrition", "cancellation", "deposit", "clause"]),
        j("HT:014", "How do we cover a busy weekend without wearing people out?",
          "Plans from expected demand and says how staff get notice and rest.",
          ["schedul", "staffing", "shift", "overtime", "labour"]),
        j("HT:015", "What would you check before raising our menu prices?",
          "Checks portions, waste and supplier prices before touching the menu.",
          ["food cost", "portion", "waste", "beverage cost", "cost percentage"]),
        j("HT:016", "How would you check that this works for a guest who uses a wheelchair?",
          "Follows the guest's whole route and asks people with lived experience.",
          ["accessib", "wheelchair", "ramp", "disabilit", "accommodat"]),
        j("HT:017", "Booking sites take a large cut. Why not leave them?",
          "Weighs the commission against the guests they bring, then says how to win direct bookings.",
          ["booking site", "online travel", "commission", "direct book", "distribution", "expedia"]),
        j("HT:018", "What does a new employee do if the fire alarm goes off tonight?",
          "Gives clear first steps and says how they would have been trained.",
          ["emergenc", "evacuat", "safety", "first aid", "drill"])
    ]

    // MARK: - Business management

    static let business: [Entry] = [
        j("BM:001", "Who would report to whom under your plan?",
          "Names the roles and explains how decisions would get faster or clearer.",
          ["organizational structure", "chain of command", "report to", "hierarch", "department"]),
        j("BM:002", "What is a manager's part in making this happen?",
          "Links planning or checking to a task in this scenario.",
          ["planning", "organizing", "controlling", "leading", "delegat"]),
        j("BM:003", "How would you choose between two good candidates?",
          "Uses the same questions and the needs of the job for both, so the choice is fair.",
          ["recruit", "candidate", "interview", "job description", "applicant", "hiring"]),
        j("BM:004", "An employee says a task is unsafe. What do you do?",
          "Stops the task and looks into it, without blaming the person who spoke up.",
          ["health and safety", "safety", "hazard", "injur", "protective"]),
        j("BM:005", "What if the honest choice costs us money?",
          "Stands by the honest choice and explains the longer cost of the other one.",
          ["ethic", "honest", "integrity", "transparen", "values"]),
        j("BM:006", "What would we stop doing to make room for this?",
          "Names a step that adds little and what time or money it frees.",
          ["efficien", "bottleneck", "productiv", "streamline", "process"]),
        j("BM:007", "Is a verbal agreement good enough here?",
          "Explains why written terms protect both sides, and suggests legal advice where it matters.",
          ["contract", "agreement", "legal", "breach", "liab"]),
        j("BM:008", "People here have seen changes fail before. What is different this time?",
          "Explains why the change is needed and how staff help to shape it.",
          ["change management", "resist", "transition", "communicat", "involve"]),
        j("BM:009", "Which number would you put on the wall for everyone to see?",
          "Picks one measure staff can affect and says how often it would be updated.",
          ["key performance", "kpi", "indicator", "metric", "target", "benchmark"]),
        j("BM:010", "Would a pay raise fix this?",
          "Says what pay can solve, then what it cannot, such as recognition or growth.",
          ["motivat", "recogni", "incentive", "morale", "reward"]),
        j("BM:011", "How would you tell someone their work is not good enough?",
          "Uses a specific example and agrees a goal with a date.",
          ["performance review", "performance management", "feedback", "goal", "appraisal"]),
        j("BM:012", "Both sides think they are right. What do you say to them?",
          "Hears each one fairly and moves them toward a shared goal.",
          ["conflict", "mediat", "compromis", "both sides", "listen"]),
        j("BM:013", "How will you make sure the message is understood?",
          "Picks the right way to send it and a way to check people understood.",
          ["communicat", "clear", "meeting", "email", "feedback"]),
        j("BM:014", "What happens to your schedule if the first step runs late?",
          "Knows which steps depend on it and where there is time to spare.",
          ["schedul", "deadline", "milestone", "gantt", "timeline", "critical path"]),
        j("BM:015", "How would you catch a mistake before the customer does?",
          "Fixes the step where mistakes begin as well as checking the finished work.",
          ["quality", "defect", "inspect", "standard", "continuous improvement"]),
        j("BM:016", "Our main supplier lets us down. What is your plan?",
          "Has a second source ready and explains what it costs to keep one.",
          ["supplier", "vendor", "supply chain", "backup", "logistic"]),
        j("BM:017", "Why do we need to collect that information about people at all?",
          "Keeps only what has a clear purpose, and says who can see it.",
          ["privacy", "personal information", "consent", "data", "confidential"]),
        j("BM:018", "When would your style of leading this team be the wrong one?",
          "Names a situation, such as an emergency, where you would lead another way.",
          ["leadership", "democratic", "autocratic", "leader", "delegat"]),
        j("BM:019", "How would you know people feel included, and are not only being counted?",
          "Uses what staff say and who gets promoted, as well as who is hired.",
          ["divers", "inclusi", "equit", "bias", "belong"])
    ]

    // MARK: - Entrepreneurship

    static let entrepreneurship: [Entry] = [
        j("EN:001", "Which part of your business plan are you least sure of?",
          "Names one section honestly and says how you would test it.",
          ["business plan", "executive summary", "mission", "financial projection"]),
        j("EN:002", "What would convince you to drop this idea?",
          "Gives a clear result that would mean stop, and how soon you would know.",
          ["feasib", "demand", "viable", "test"]),
        j("EN:003", "Why would someone put money into this now?",
          "Matches the source of money to the stage of the business and what it would pay for.",
          ["investor", "loan", "savings", "crowdfund", "angel", "venture capital", "grant"]),
        j("EN:004", "Why is that the right form of ownership for us?",
          "Compares who is liable and who makes decisions with one other form.",
          ["sole proprietor", "partnership", "corporation", "liab", "incorporat"]),
        j("EN:005", "What stops someone copying this next month?",
          "Names something that takes time to build, such as trust or know-how.",
          ["competitive advantage", "unique", "different", "competitor"]),
        j("EN:006", "What is the smallest version of this you could sell?",
          "Keeps the one feature customers need and says what you would learn from it.",
          ["minimum viable", "mvp", "prototype", "simple version", "feedback"]),
        j("EN:007", "What breaks first if we double in size?",
          "Points to one limit, such as staff or cash, and how to get ahead of it.",
          ["scal", "grow", "expand", "system", "hire"]),
        j("EN:008", "How would you protect this idea before you show it to people?",
          "Picks the right protection for a name, an invention or a design, and says what it does not cover.",
          ["patent", "trademark", "copyright", "intellectual property", "trade secret"]),
        j("EN:009", "How many months do we have left, and what changes that?",
          "Divides cash by what is spent each month, then names the biggest cost to cut.",
          ["burn rate", "runway", "burn", "cash left", "months"]),
        j("EN:010", "What if a founder leaves after six months?",
          "Explains how vesting ties shares to staying, and why to agree it early.",
          ["vest", "equity", "shares", "founder", "ownership"]),
        j("EN:011", "How will you know customers want this and are not only being polite?",
          "Looks at what people do, such as buying again, over what they say.",
          ["product market fit", "retention", "repeat", "customers want", "need"]),
        j("EN:012", "Who have you asked, and did they pay you anything?",
          "Describes a test where people give money or time, because kind words are weak evidence.",
          ["validat", "preorder", "pre order", "survey", "interview", "landing page", "pilot"]),
        j("EN:013", "How much do you make on one customer after the cost of finding them?",
          "Compares what a customer brings in with what it cost to win them.",
          ["acquisition cost", "lifetime value", "unit economics", "cac", "per customer"]),
        j("EN:014", "What does a franchise owner give up, and what do they get back?",
          "Names the fees and the rules, then the brand and support they pay for.",
          ["franchis", "royalt"]),
        j("EN:015", "What does the end of this look like for the owners?",
          "Describes one realistic exit and what a buyer would want to see.",
          ["exit", "acqui", "sell the business", "succession", "public offering", "merger"]),
        j("EN:016", "What would you ask a mentor in the first meeting?",
          "Asks one specific question about a real decision in this business.",
          ["mentor", "incubator", "accelerator", "advis", "network"]),
        j("EN:017", "Sales are climbing. Why would you slow down?",
          "Explains how growth can use up cash or hurt quality before profit arrives.",
          ["rapid growth", "too fast", "cash flow", "overexten", "quality"]),
        j("EN:018", "Why let another company make our product?",
          "Compares a smaller share of each sale with the cost and risk of making it yourself.",
          ["licens", "royalt", "manufactur"])
    ]

    // MARK: - Personal financial literacy

    static let personal: [Entry] = [
        j("PF:001", "What should I cut first if I cannot make this budget work?",
          "Separates needs from wants and picks one real expense from the scenario.",
          ["budget", "expens", "needs", "wants", "income"]),
        j("PF:002", "What is the fastest way to hurt my credit score?",
          "Names missed payments or using too much of a limit, and what to do in its place.",
          ["credit score", "credit history", "utiliz", "on time", "payment history"]),
        j("PF:003", "Can I get a higher return without more risk?",
          "Explains why the two usually rise together, and warns about anyone promising otherwise.",
          ["risk", "return", "diversif", "volatil"]),
        j("PF:004", "I need this money in two years. Where should it go?",
          "Matches the choice to the date and how easily the money can be taken out.",
          ["savings account", "gic", "guaranteed investment", "mutual fund", "stock", "bond", "invest"]),
        j("PF:005", "If I earn more and move up a tax bracket, will I take home less?",
          "Explains that only the income inside the higher bracket is taxed at that rate.",
          ["tax bracket", "income tax", "marginal", "take home", "net pay"]),
        j("PF:006", "I am healthy and careful. Why would I pay for insurance?",
          "Explains covering a loss too large to pay yourself, and when a policy is not worth it.",
          ["insur", "premium", "deductible", "coverage"]),
        j("PF:007", "Does it really matter if I start saving five years later?",
          "Uses a simple example of interest earning interest.",
          ["compound", "interest", "over time"]),
        j("PF:008", "Is borrowing for school worth it?",
          "Compares the full cost of the loan with what the program is likely to lead to.",
          ["tuition", "student loan", "scholarship", "bursar", "grant", "student aid"]),
        j("PF:009", "Which account should I open first, and why?",
          "Matches a registered account to a goal and explains how withdrawals are taxed.",
          ["tfsa", "rrsp", "fhsa", "resp", "tax free savings", "registered"]),
        j("PF:010", "Why is my pay so much lower than my hourly rate says?",
          "Walks from gross pay to net pay and names the main deductions.",
          ["gross pay", "net pay", "deduction", "pension plan", "employment insurance", "cpp"]),
        j("PF:011", "Isn't paying rent just throwing money away?",
          "Names the costs owners pay that renters do not, and when renting makes sense.",
          ["rent", "down payment", "property tax", "maintenance", "own"]),
        j("PF:012", "Why would I pay more each month than I have to on a mortgage?",
          "Explains how a shorter amortization lowers the total interest paid.",
          ["mortgage", "amortiz", "principal", "interest"]),
        j("PF:013", "Which debt would you pay first?",
          "Compares starting with the highest rate and starting with the smallest balance, then chooses.",
          ["avalanche", "snowball", "highest interest", "smallest balance", "minimum payment", "debt"]),
        j("PF:014", "The message looked real. How could I have known?",
          "Names one sign to check and what to do straight after replying to a scam.",
          ["fraud", "scam", "phishing", "suspicious", "identity theft"]),
        j("PF:015", "I do not own much. Do I need a will?",
          "Explains who decides without one, and suggests professional advice for the details.",
          ["will", "estate", "executor", "beneficiar", "power of attorney"]),
        j("PF:016", "The car is cheap. What will it really cost me each year?",
          "Adds the costs beyond the price, such as insurance and repairs.",
          ["depreciat", "insurance", "fuel", "gas", "maintenance", "repair"]),
        j("PF:017", "What protects me if something I pay for goes wrong?",
          "Separates a store's own policy from the law, then says what proof to keep.",
          ["consumer protection", "refund", "warrant", "receipt", "return policy"]),
        j("PF:018", "My savings went up this year. Am I better off?",
          "Compares the growth with how much prices rose.",
          ["inflation", "purchasing power", "real return", "cost of living"])
    ]
}
