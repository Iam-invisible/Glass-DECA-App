//
//  SeedIndicators.swift
//  LCVI DECA Study App
//
//  Sample performance indicators grouped by instructional area. These are not
//  official DECA material; students should check current event guidelines.
//

import Foundation

enum SeedIndicators {
    static let all: [PerformanceIndicatorData] = marketing + finance + hospitality
        + businessManagement + entrepreneurship + personalFinance + shared

    // MARK: Marketing

    static let marketing: [PerformanceIndicatorData] = [
        .init(code: "MK:001", text: "Explain the concept of marketing strategies",
              instructionalArea: "Marketing", cluster: .marketing),
        .init(code: "MK:002", text: "Explain factors affecting pricing decisions",
              instructionalArea: "Pricing", cluster: .marketing),
        .init(code: "MK:003", text: "Explain the nature of channel-member relationships",
              instructionalArea: "Channel Management", cluster: .marketing),
        .init(code: "MK:004", text: "Identify the elements of the promotional mix",
              instructionalArea: "Promotion", cluster: .marketing),
        .init(code: "MK:005", text: "Explain the role of situation analysis in the marketing planning process",
              instructionalArea: "Market Planning", cluster: .marketing),
        .init(code: "MK:006", text: "Describe methods used to segment a target market",
              instructionalArea: "Market Planning", cluster: .marketing),
        .init(code: "MK:007", text: "Explain the nature of marketing research problems and issues",
              instructionalArea: "Marketing-Information Management", cluster: .marketing),
        .init(code: "MK:008", text: "Explain the concept of product mix and product positioning",
              instructionalArea: "Product/Service Management", cluster: .marketing),
        .init(code: "MK:009", text: "Demonstrate a customer-service mindset",
              instructionalArea: "Customer Relations", cluster: .marketing),
        .init(code: "MK:010", text: "Explain the use of digital and social media in promotion",
              instructionalArea: "Promotion", cluster: .marketing),
        .init(code: "MK:011", text: "Explain the nature of brand equity and brand positioning",
              instructionalArea: "Product/Service Management", cluster: .marketing),
        .init(code: "MK:012", text: "Describe the role of packaging in product marketing",
              instructionalArea: "Product/Service Management", cluster: .marketing),
        .init(code: "MK:013", text: "Explain the stages of the consumer buying process",
              instructionalArea: "Marketing", cluster: .marketing),
        .init(code: "MK:014", text: "Determine the methods used to set a promotional budget",
              instructionalArea: "Promotion", cluster: .marketing),
        .init(code: "MK:015", text: "Explain the criteria for selecting advertising media",
              instructionalArea: "Promotion", cluster: .marketing),
        .init(code: "MK:016", text: "Describe the elements of a sales presentation",
              instructionalArea: "Selling", cluster: .marketing),
        .init(code: "MK:017", text: "Explain the use of data in measuring campaign performance",
              instructionalArea: "Marketing-Information Management", cluster: .marketing),
        .init(code: "MK:018", text: "Describe ethical and legal issues in advertising claims",
              instructionalArea: "Promotion", cluster: .marketing),
        .init(code: "MK:019", text: "Explain the nature of retail merchandising and display",
              instructionalArea: "Channel Management", cluster: .marketing),
        .init(code: "MK:020", text: "Describe how competitive analysis informs positioning",
              instructionalArea: "Market Planning", cluster: .marketing)
    ]

    // MARK: Finance

    static let finance: [PerformanceIndicatorData] = [
        .init(code: "FI:001", text: "Explain the purpose and components of financial statements",
              instructionalArea: "Financial Analysis", cluster: .finance),
        .init(code: "FI:002", text: "Calculate and interpret financial ratios",
              instructionalArea: "Financial Analysis", cluster: .finance),
        .init(code: "FI:003", text: "Explain the time value of money",
              instructionalArea: "Financial-Information Management", cluster: .finance),
        .init(code: "FI:004", text: "Describe sources of short-term and long-term financing",
              instructionalArea: "Financial Analysis", cluster: .finance),
        .init(code: "FI:005", text: "Explain the role of budgeting in financial planning",
              instructionalArea: "Financial Analysis", cluster: .finance),
        .init(code: "FI:006", text: "Describe types of business risk and methods of risk management",
              instructionalArea: "Risk Management", cluster: .finance),
        .init(code: "FI:007", text: "Explain the nature of accounts payable and receivable",
              instructionalArea: "Accounting", cluster: .finance),
        .init(code: "FI:008", text: "Describe the services provided by financial institutions",
              instructionalArea: "Banking Services", cluster: .finance),
        .init(code: "FI:009", text: "Explain the concept of break-even analysis",
              instructionalArea: "Financial Analysis", cluster: .finance),
        .init(code: "FI:010", text: "Explain the purpose of internal controls",
              instructionalArea: "Accounting", cluster: .finance),
        .init(code: "FI:011", text: "Describe methods of inventory valuation and their effects",
              instructionalArea: "Accounting", cluster: .finance),
        .init(code: "FI:012", text: "Explain the components of the cash conversion cycle",
              instructionalArea: "Financial Analysis", cluster: .finance),
        .init(code: "FI:013", text: "Evaluate capital investments using payback and net present value",
              instructionalArea: "Financial Analysis", cluster: .finance),
        .init(code: "FI:014", text: "Explain the purpose and preparation of a bank reconciliation",
              instructionalArea: "Accounting", cluster: .finance),
        .init(code: "FI:015", text: "Describe the nature of depreciation and asset amortisation",
              instructionalArea: "Accounting", cluster: .finance),
        .init(code: "FI:016", text: "Explain the use of credit terms and trade discounts",
              instructionalArea: "Financial-Information Management", cluster: .finance),
        .init(code: "FI:017", text: "Describe instruments used in international trade finance",
              instructionalArea: "Financing", cluster: .finance),
        .init(code: "FI:018", text: "Explain how currency and interest rate risk are managed",
              instructionalArea: "Risk Management", cluster: .finance),
        .init(code: "FI:019", text: "Describe the role of auditing in financial reporting",
              instructionalArea: "Accounting", cluster: .finance),
        .init(code: "FI:020", text: "Explain the relationship between capital structure and risk",
              instructionalArea: "Financing", cluster: .finance)
    ]

    // MARK: Hospitality and Tourism

    static let hospitality: [PerformanceIndicatorData] = [
        .init(code: "HT:001", text: "Explain the impact of tourism on a local economy",
              instructionalArea: "Tourism", cluster: .hospitality),
        .init(code: "HT:002", text: "Describe front-office procedures in lodging operations",
              instructionalArea: "Lodging", cluster: .hospitality),
        .init(code: "HT:003", text: "Explain revenue management in the hospitality industry",
              instructionalArea: "Pricing", cluster: .hospitality),
        .init(code: "HT:004", text: "Handle guest complaints to build guest loyalty",
              instructionalArea: "Customer Relations", cluster: .hospitality),
        .init(code: "HT:005", text: "Explain food-safety and sanitation requirements",
              instructionalArea: "Food Service", cluster: .hospitality),
        .init(code: "HT:006", text: "Describe the components of a destination marketing plan",
              instructionalArea: "Market Planning", cluster: .hospitality),
        .init(code: "HT:007", text: "Explain the nature of event and meeting planning",
              instructionalArea: "Event Management", cluster: .hospitality),
        .init(code: "HT:008", text: "Describe the role of sustainability in hospitality operations",
              instructionalArea: "Operations", cluster: .hospitality),
        .init(code: "HT:009", text: "Explain the use of occupancy and rate metrics in lodging",
              instructionalArea: "Lodging", cluster: .hospitality),
        .init(code: "HT:010", text: "Describe menu planning and menu engineering methods",
              instructionalArea: "Food Service", cluster: .hospitality),
        .init(code: "HT:011", text: "Explain allergen management and guest disclosure duties",
              instructionalArea: "Food Service", cluster: .hospitality),
        .init(code: "HT:012", text: "Describe the role of online reviews in reputation management",
              instructionalArea: "Customer Relations", cluster: .hospitality),
        .init(code: "HT:013", text: "Explain contract terms used in event and group bookings",
              instructionalArea: "Event Management", cluster: .hospitality),
        .init(code: "HT:014", text: "Describe staffing and scheduling practices in hospitality",
              instructionalArea: "Human Resources Management", cluster: .hospitality),
        .init(code: "HT:015", text: "Explain the control of food and beverage cost percentages",
              instructionalArea: "Food Service", cluster: .hospitality),
        .init(code: "HT:016", text: "Describe accessibility requirements in guest-facing operations",
              instructionalArea: "Operations", cluster: .hospitality),
        .init(code: "HT:017", text: "Explain the role of distribution channels in selling rooms",
              instructionalArea: "Lodging", cluster: .hospitality),
        .init(code: "HT:018", text: "Describe safety and emergency procedures for guests and staff",
              instructionalArea: "Risk Management", cluster: .hospitality)
    ]

    // MARK: Business Management and Administration

    static let businessManagement: [PerformanceIndicatorData] = [
        .init(code: "BM:001", text: "Explain the nature of organizational structure",
              instructionalArea: "Operations", cluster: .businessManagement),
        .init(code: "BM:002", text: "Describe the functions of management",
              instructionalArea: "Strategic Management", cluster: .businessManagement),
        .init(code: "BM:003", text: "Explain the recruitment and selection process",
              instructionalArea: "Human Resources Management", cluster: .businessManagement),
        .init(code: "BM:004", text: "Describe the nature of workplace health and safety regulations",
              instructionalArea: "Operations", cluster: .businessManagement),
        .init(code: "BM:005", text: "Explain the role of business ethics in decision making",
              instructionalArea: "Professional Development", cluster: .businessManagement),
        .init(code: "BM:006", text: "Describe methods of improving operational efficiency",
              instructionalArea: "Operations", cluster: .businessManagement),
        .init(code: "BM:007", text: "Explain the nature of contracts and business law",
              instructionalArea: "Business Law", cluster: .businessManagement),
        .init(code: "BM:008", text: "Describe approaches to change management",
              instructionalArea: "Strategic Management", cluster: .businessManagement),
        .init(code: "BM:009", text: "Explain the use of key performance indicators",
              instructionalArea: "Information Management", cluster: .businessManagement),
        .init(code: "BM:010", text: "Describe theories of employee motivation",
              instructionalArea: "Human Resources Management", cluster: .businessManagement),
        .init(code: "BM:011", text: "Explain the purpose and stages of performance management",
              instructionalArea: "Human Resources Management", cluster: .businessManagement),
        .init(code: "BM:012", text: "Describe methods of resolving workplace conflict",
              instructionalArea: "Human Resources Management", cluster: .businessManagement),
        .init(code: "BM:013", text: "Explain the elements of effective business communication",
              instructionalArea: "Professional Development", cluster: .businessManagement),
        .init(code: "BM:014", text: "Describe the role of project planning and scheduling",
              instructionalArea: "Operations", cluster: .businessManagement),
        .init(code: "BM:015", text: "Explain quality management approaches in operations",
              instructionalArea: "Operations", cluster: .businessManagement),
        .init(code: "BM:016", text: "Describe the nature of supply chain and vendor management",
              instructionalArea: "Operations", cluster: .businessManagement),
        .init(code: "BM:017", text: "Explain data privacy obligations in business operations",
              instructionalArea: "Information Management", cluster: .businessManagement),
        .init(code: "BM:018", text: "Describe leadership styles and when each is effective",
              instructionalArea: "Strategic Management", cluster: .businessManagement),
        .init(code: "BM:019", text: "Explain the role of diversity and inclusion in the workplace",
              instructionalArea: "Human Resources Management", cluster: .businessManagement)
    ]

    // MARK: Entrepreneurship

    static let entrepreneurship: [PerformanceIndicatorData] = [
        .init(code: "EN:001", text: "Explain the components of a business plan",
              instructionalArea: "Business Planning", cluster: .entrepreneurship),
        .init(code: "EN:002", text: "Assess the feasibility of a business concept",
              instructionalArea: "Business Planning", cluster: .entrepreneurship),
        .init(code: "EN:003", text: "Describe sources of start-up capital",
              instructionalArea: "Financing", cluster: .entrepreneurship),
        .init(code: "EN:004", text: "Explain forms of business ownership",
              instructionalArea: "Business Law", cluster: .entrepreneurship),
        .init(code: "EN:005", text: "Identify a venture's competitive advantage",
              instructionalArea: "Market Planning", cluster: .entrepreneurship),
        .init(code: "EN:006", text: "Explain the value of a minimum viable product",
              instructionalArea: "Product Development", cluster: .entrepreneurship),
        .init(code: "EN:007", text: "Describe strategies for scaling a small business",
              instructionalArea: "Growth Management", cluster: .entrepreneurship),
        .init(code: "EN:008", text: "Explain the role of intellectual property protection",
              instructionalArea: "Business Law", cluster: .entrepreneurship),
        .init(code: "EN:009", text: "Explain the use of burn rate and runway in a venture",
              instructionalArea: "Financing", cluster: .entrepreneurship),
        .init(code: "EN:010", text: "Describe how founders divide and vest equity",
              instructionalArea: "Business Planning", cluster: .entrepreneurship),
        .init(code: "EN:011", text: "Explain the concept of product-market fit",
              instructionalArea: "Product Development", cluster: .entrepreneurship),
        .init(code: "EN:012", text: "Describe methods of validating customer demand",
              instructionalArea: "Product Development", cluster: .entrepreneurship),
        .init(code: "EN:013", text: "Explain unit economics and customer acquisition cost",
              instructionalArea: "Financial Analysis", cluster: .entrepreneurship),
        .init(code: "EN:014", text: "Describe the obligations created by franchise agreements",
              instructionalArea: "Business Law", cluster: .entrepreneurship),
        .init(code: "EN:015", text: "Explain routes by which a founder exits a venture",
              instructionalArea: "Growth Management", cluster: .entrepreneurship),
        .init(code: "EN:016", text: "Describe the role of mentorship and incubator support",
              instructionalArea: "Professional Development", cluster: .entrepreneurship),
        .init(code: "EN:017", text: "Explain the risks of rapid growth for a small business",
              instructionalArea: "Growth Management", cluster: .entrepreneurship),
        .init(code: "EN:018", text: "Describe licensing as an alternative to direct production",
              instructionalArea: "Growth Management", cluster: .entrepreneurship)
    ]

    // MARK: Personal Financial Literacy

    static let personalFinance: [PerformanceIndicatorData] = [
        .init(code: "PF:001", text: "Explain the components of a personal budget",
              instructionalArea: "Money Management", cluster: .personalFinancialLiteracy),
        .init(code: "PF:002", text: "Describe the factors that affect a credit score",
              instructionalArea: "Credit and Debt", cluster: .personalFinancialLiteracy),
        .init(code: "PF:003", text: "Explain the relationship between risk and return",
              instructionalArea: "Investing", cluster: .personalFinancialLiteracy),
        .init(code: "PF:004", text: "Describe types of savings and investment vehicles",
              instructionalArea: "Investing", cluster: .personalFinancialLiteracy),
        .init(code: "PF:005", text: "Explain how income tax affects take-home pay",
              instructionalArea: "Earning Income", cluster: .personalFinancialLiteracy),
        .init(code: "PF:006", text: "Describe the purpose of insurance in managing personal risk",
              instructionalArea: "Insuring", cluster: .personalFinancialLiteracy),
        .init(code: "PF:007", text: "Explain the effect of compound interest on savings and debt",
              instructionalArea: "Saving", cluster: .personalFinancialLiteracy),
        .init(code: "PF:008", text: "Evaluate the costs and benefits of post-secondary financing options",
              instructionalArea: "Earning Income", cluster: .personalFinancialLiteracy),
        .init(code: "PF:009", text: "Describe the registered accounts available to Canadian savers",
              instructionalArea: "Investing", cluster: .personalFinancialLiteracy),
        .init(code: "PF:010", text: "Explain how payroll deductions reduce gross pay",
              instructionalArea: "Earning Income", cluster: .personalFinancialLiteracy),
        .init(code: "PF:011", text: "Describe the costs of renting compared with owning a home",
              instructionalArea: "Money Management", cluster: .personalFinancialLiteracy),
        .init(code: "PF:012", text: "Explain how mortgage terms and amortisation affect cost",
              instructionalArea: "Credit and Debt", cluster: .personalFinancialLiteracy),
        .init(code: "PF:013", text: "Describe strategies for repaying multiple debts",
              instructionalArea: "Credit and Debt", cluster: .personalFinancialLiteracy),
        .init(code: "PF:014", text: "Explain how to recognise and avoid financial fraud",
              instructionalArea: "Money Management", cluster: .personalFinancialLiteracy),
        .init(code: "PF:015", text: "Describe the purpose of a will and basic estate planning",
              instructionalArea: "Money Management", cluster: .personalFinancialLiteracy),
        .init(code: "PF:016", text: "Explain how vehicle ownership costs are calculated",
              instructionalArea: "Money Management", cluster: .personalFinancialLiteracy),
        .init(code: "PF:017", text: "Describe the role of consumer protection law in purchases",
              instructionalArea: "Money Management", cluster: .personalFinancialLiteracy),
        .init(code: "PF:018", text: "Explain how inflation affects purchasing power over time",
              instructionalArea: "Money Management", cluster: .personalFinancialLiteracy)
    ]

    // MARK: Shared business areas

    /// The areas every DECA exam tests alongside its cluster's own, which
    /// the bank had no questions in (Economics, Emotional Intelligence,
    /// Communications, Quality, Project and Knowledge Management) or only
    /// definitions (HR, Operations, Professional Development, Information
    /// Management). Area names match the exam blueprints in
    /// `MockExamService` exactly, so the blueprint draws on them.
    ///
    /// `cluster` is only a home for storage: these belong to every cluster.
    /// `isShared` is what Progress and the indicator lists read, and the
    /// questions that test them are filed under each cluster in turn
    /// (Scripts/build_bank.py, kind "general").
    static let shared: [PerformanceIndicatorData] = [
        // Economics
        .init(code: "EC:001", text: "Explain the concepts of scarcity and opportunity cost",
              instructionalArea: "Economics", cluster: .businessManagement),
        .init(code: "EC:002", text: "Explain how supply and demand set prices",
              instructionalArea: "Economics", cluster: .businessManagement),
        .init(code: "EC:003", text: "Describe market structures and their level of competition",
              instructionalArea: "Economics", cluster: .businessManagement),
        .init(code: "EC:004", text: "Explain how GDP, inflation and unemployment affect business",
              instructionalArea: "Economics", cluster: .businessManagement),
        .init(code: "EC:005", text: "Describe how interest rates and government policy affect business",
              instructionalArea: "Economics", cluster: .businessManagement),
        .init(code: "EC:006", text: "Explain how trade and exchange rates affect business",
              instructionalArea: "Economics", cluster: .businessManagement),
        // Emotional Intelligence
        .init(code: "EI:001", text: "Demonstrate self-awareness and self-control at work",
              instructionalArea: "Emotional Intelligence", cluster: .businessManagement),
        .init(code: "EI:002", text: "Recognise and respond to the emotions of others",
              instructionalArea: "Emotional Intelligence", cluster: .businessManagement),
        .init(code: "EI:003", text: "Manage conflict constructively",
              instructionalArea: "Emotional Intelligence", cluster: .businessManagement),
        .init(code: "EI:004", text: "Act ethically and with integrity",
              instructionalArea: "Emotional Intelligence", cluster: .businessManagement),
        .init(code: "EI:005", text: "Build trust and influence others",
              instructionalArea: "Emotional Intelligence", cluster: .businessManagement),
        .init(code: "EI:006", text: "Contribute effectively to a team",
              instructionalArea: "Emotional Intelligence", cluster: .businessManagement),
        .init(code: "EI:007", text: "Adapt to change and manage stress",
              instructionalArea: "Emotional Intelligence", cluster: .businessManagement),
        // Communications
        .init(code: "CO:001", text: "Apply active listening skills",
              instructionalArea: "Communications", cluster: .businessManagement),
        .init(code: "CO:002", text: "Write clear and appropriate business messages",
              instructionalArea: "Communications", cluster: .businessManagement),
        .init(code: "CO:003", text: "Plan and deliver effective presentations",
              instructionalArea: "Communications", cluster: .businessManagement),
        .init(code: "CO:004", text: "Interpret nonverbal communication",
              instructionalArea: "Communications", cluster: .businessManagement),
        .init(code: "CO:005", text: "Give and receive constructive feedback",
              instructionalArea: "Communications", cluster: .businessManagement),
        // Quality Management
        .init(code: "QM:001", text: "Explain the purpose and steps of Six Sigma",
              instructionalArea: "Quality Management", cluster: .businessManagement),
        .init(code: "QM:002", text: "Interpret a control chart to judge whether a process is stable",
              instructionalArea: "Quality Management", cluster: .businessManagement),
        .init(code: "QM:003", text: "Use Pareto analysis to set improvement priorities",
              instructionalArea: "Quality Management", cluster: .businessManagement),
        .init(code: "QM:004", text: "Identify the root cause of a quality problem",
              instructionalArea: "Quality Management", cluster: .businessManagement),
        .init(code: "QM:005", text: "Explain continuous-improvement methods such as lean and kaizen",
              instructionalArea: "Quality Management", cluster: .businessManagement),
        // Project Management
        .init(code: "PJ:001", text: "Define a project's scope and deliverables",
              instructionalArea: "Project Management", cluster: .businessManagement),
        .init(code: "PJ:002", text: "Plan and schedule project tasks",
              instructionalArea: "Project Management", cluster: .businessManagement),
        .init(code: "PJ:003", text: "Monitor a project's budget and progress",
              instructionalArea: "Project Management", cluster: .businessManagement),
        .init(code: "PJ:004", text: "Manage project risks and changes",
              instructionalArea: "Project Management", cluster: .businessManagement),
        // Knowledge Management
        .init(code: "KM:001", text: "Explain how organisations capture and share knowledge",
              instructionalArea: "Knowledge Management", cluster: .businessManagement),
        .init(code: "KM:002", text: "Use data to support business decisions",
              instructionalArea: "Knowledge Management", cluster: .businessManagement),
        .init(code: "KM:003", text: "Document processes and lessons learned",
              instructionalArea: "Knowledge Management", cluster: .businessManagement),
        // Human Resources Management
        .init(code: "HR:001", text: "Explain the recruiting and selection process",
              instructionalArea: "Human Resources Management", cluster: .businessManagement),
        .init(code: "HR:002", text: "Describe onboarding and employee training",
              instructionalArea: "Human Resources Management", cluster: .businessManagement),
        .init(code: "HR:003", text: "Explain types of compensation and benefits",
              instructionalArea: "Human Resources Management", cluster: .businessManagement),
        .init(code: "HR:004", text: "Explain the purpose of performance appraisals",
              instructionalArea: "Human Resources Management", cluster: .businessManagement),
        .init(code: "HR:005", text: "Describe employment standards and workplace rights",
              instructionalArea: "Human Resources Management", cluster: .businessManagement),
        .init(code: "HR:006", text: "Explain ways to retain employees and manage separations",
              instructionalArea: "Human Resources Management", cluster: .businessManagement),
        // Operations
        .init(code: "OP:001", text: "Explain inventory control methods",
              instructionalArea: "Operations", cluster: .businessManagement),
        .init(code: "OP:002", text: "Describe the flow of goods through a supply chain",
              instructionalArea: "Operations", cluster: .businessManagement),
        .init(code: "OP:003", text: "Explain how businesses plan production capacity",
              instructionalArea: "Operations", cluster: .businessManagement),
        // Professional Development
        .init(code: "PD:001", text: "Prepare job applications and interviews",
              instructionalArea: "Professional Development", cluster: .businessManagement),
        .init(code: "PD:002", text: "Manage time and set priorities",
              instructionalArea: "Professional Development", cluster: .businessManagement),
        .init(code: "PD:003", text: "Demonstrate professional behaviour in the workplace",
              instructionalArea: "Professional Development", cluster: .businessManagement),
        .init(code: "PD:004", text: "Plan career development and ongoing learning",
              instructionalArea: "Professional Development", cluster: .businessManagement),
        // Information Management
        .init(code: "IM:001", text: "Interpret business data in tables and charts",
              instructionalArea: "Information Management", cluster: .businessManagement),
        .init(code: "IM:002", text: "Protect business information from security threats",
              instructionalArea: "Information Management", cluster: .businessManagement),
        .init(code: "IM:003", text: "Choose technology tools for business tasks",
              instructionalArea: "Information Management", cluster: .businessManagement)
    ]

    static let sharedPrefixes: Set<String> = ["EC", "EI", "CO", "QM", "PJ", "KM", "HR", "OP", "PD", "IM"]

    /// True for an indicator every cluster studies (`shared`).
    static func isShared(_ code: String) -> Bool {
        guard let prefix = code.split(separator: ":").first else { return false }
        return sharedPrefixes.contains(String(prefix))
    }

    static func indicators(for cluster: DECACluster) -> [PerformanceIndicatorData] {
        all.filter { $0.cluster == cluster || isShared($0.code) }
    }

    static func text(forCode code: String) -> String? {
        all.first { $0.code == code }?.text
    }

    static func instructionalArea(forCode code: String) -> String? {
        all.first { $0.code == code }?.instructionalArea
    }
}
