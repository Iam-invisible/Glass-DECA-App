"""Per-question corrections to the links build_concepts.py works out.

HOLD: links the automatic rule shows before answering but which give the answer
away. Each is held until the question is answered.

DROP: links where the stem uses the word in another sense, so the page would
explain the wrong thing. Each is removed.

Entries are "question-key:concept-id", with a short reason.

ALWAYS_HOLD: concepts whose page explains the very contrast questions about
them test (SWOT's internal against external, scope creep, the menu-engineering
quadrants). Reviewed on a sample, these leaked on nearly every question that
linked them, so their links always wait for the answer.

AREA_ONLY: concepts whose word forms mean something else in other clusters.
"Diversification" in a marketing stem is Ansoff growth, not a portfolio; a
budget in a hospitality stem is a business budget, not a household one. These
link only in questions from the clusters named.
"""

ALWAYS_HOLD = {
    "swot", "project-scope", "menu-engineering", "leading-indicator",
    "control-chart", "pareto", "governance", "equity",
    # From the full review of every pre-answer link: each leaked on 60% or
    # more of at least four questions, because its page's advice or rule is
    # what those questions ask for.
    "feedback", "stress-management", "segmentation", "credit-score", "tfsa",
    "debt-repayment", "mvp", "student-loan", "differentiation", "beneficiary",
}

AREA_ONLY = {
    "diversification": {"personalFinancialLiteracy", "finance"},
    "budget": {"personalFinancialLiteracy"},
    "lease-buy": {"personalFinancialLiteracy"},
    "credit-utilization": {"personalFinancialLiteracy"},
    "mortgage": {"personalFinancialLiteracy", "finance"},
    "audit": {"finance", "businessManagement", "entrepreneurship"},
    "onboarding": {"businessManagement", "hospitality", "finance", "personalFinancialLiteracy"},
    "identity-theft": {"personalFinancialLiteracy", "finance"},
    "packaging": {"marketing", "hospitality", "entrepreneurship"},
    # In a kitchen, FIFO means rotating stock, not the costing method.
    "fifo": {"finance", "entrepreneurship", "businessManagement"},
}

HOLD = {
    'bma-17:leadership-style',  # Page says autocratic leadership suits emergencies, the answer
    'bma-18:motivation',  # Page says Maslow's next step after basic needs is respect, which is the answer
    'bma-22:onboarding',  # Page says onboarding makes hires productive sooner and less likely to quit, the answer
    'bma-38:consumer-protection',  # Page says consumer protection guards against unfair sales tactics, the answer
    'bma-43:leading-indicator',  # Explanation contrasts leading and lagging indicators and says managers can still act on leading ones, the corr
    'bma-53:motivation',  # Page defines intrinsic motivation as coming from the work itself, the answer
    'bma-55:feedback',  # Page says feedback should describe a specific action, not the person
    'bma-63:intellectual-property',  # Page says trademarks protect brand names and logos, the answer
    'bma-70:stakeholder',  # Page defines stakeholders as those affected or able to affect, which is the answer
    'bma-87:supply-chain',  # Page says firms use more than one supplier to guard against delays, the answer
    'bma-93:emotional-intelligence',  # Page says emotional intelligence is reading and responding to others' emotions, the answer
    'bus-121:contract',  # Page lists legal capacity as a requirement, which is the answer for a minor
    'bus-127:kpi',  # Page says a KPI is tied to a goal and something the team can influence, the answer
    'bus-162:feedback',  # Page says feedback should come soon after the action, the annual review's weakness
    'bus-162:performance-appraisal',  # Page says appraisals work best with feedback throughout the year, the weakness asked for
    'bus-179:lead-time',  # Page definition is the answer word for word
    'bus-183:leadership-style',  # Page says autocratic leadership suits emergencies, the answer
    'bus-195:conflict-resolution',  # Explanation and example say to look for the option that meets each side's most important needs, matching the f
    'bus-229:governance',  # Explanation says the board oversees senior managers and checks they act in the owners' interest, the answer.
    'bus-332:seasonality',  # Page definition (a pattern repeating at the same time each year) is the answer
    'bus-390:capacity',  # Page definition is the answer word for word
    'ent-118:mvp',  # Page example runs the service by hand as the MVP, which picks hand-delivering kits
    'ent-11:business-plan',  # Page says the plan gives financial forecasts, which picks projected statements over past ones
    'ent-159:burn-rate',  # Explanation says burn shows how fast the bank balance is falling and when money must be raised, i.e. how long 
    'ent-192:cac',  # Explanation says paying more to win a customer than the customer brings in loses money on every sale, i.e. fas
    'ent-199:pitch',  # Explanation says an elevator pitch lasts under a minute and aims only to earn a longer meeting, matching the b
    'ent-19:feasibility',  # Page says the study ends in a go-or-stop decision and its example revises the plan, the answer
    'ent-1:business-plan',  # Page describes the executive summary as a short overview of the whole plan, often written last
    'ent-220:equity',  # Explanation says equity financing means selling part ownership, so 'backers get a product, not a share' follow
    'ent-25:crowdfunding',  # Page says equity crowdfunding backers get a share of the company, the answer
    'ent-275:runway',  # Asks what runway is; the definition is the correct choice.
    'ent-358:conversion-rate',  # Asks what conversion rate is; the definition (share of visitors who make the purchase) is the correct choice.
    'ent-383:sustainability',  # Page says green claims must be real, not exaggerated, which picks changing the product over the description
    'ent-43:mvp',  # Page example does the service by hand before building, the concierge answer
    'ent-457:positioning',  # Page definition (the place a product holds in customers' minds) is the answer
    'ent-52:intellectual-property',  # Page says a patent lasts a set term in return for publishing, the answer
    'ent-58:opportunity-cost',  # Page says opportunity cost includes income you could have earned, which is the answer
    'ent-59:break-even',  # Page defines break-even as the sales level that ends losses, which is the answer
    'ent-62:incubator',  # Page lists workspace, mentoring and accelerators investing for a share, the answer
    'ent-76:churn',  # Page definition is the answer
    'ent-86:pitch',  # Page says a strong pitch names the problem, which is the answer
    'ent-95:mvp',  # Page says an MVP is built to learn whether the idea is worth pursuing, the answer
    'fin-132:depreciation',  # Page definition (spreading cost over years used, no cash leaves) is the answer
    'fin-169:cash-conversion',  # Page formula and explanation show fewer receivable days shortens the cycle, the answer
    'fin-18:inventory-turnover',  # Page says low turnover means too much stock and cash on the shelves, the answer
    'fin-202:cash-flow',  # Page says a profitable firm runs short because credit sales are not yet cash, pointing at receivables
    'fin-431:credit-terms',  # Explanation says passing up 2/10 net 30 costs about 37% a year, which is the annualised-value answer.
    'fin-441:inventory-turnover',  # Explanation says slow turnover means cash sits on the shelves in stock that does not sell, which is the correc
    'fin-443:roi',  # Explanation says ROI's main limit is that it ignores time, with a one-year vs five-year example: the answer.
    'fin-445:equity',  # Asks what ROE measures; the definition of equity as the owners' / shareholders' share is the denominator in th
    'fin-49:present-value',  # Page says a higher rate makes present value smaller, the answer
    'fin-67:deductible',  # Page says a higher deductible means you take on more of each loss, which is risk retained
    'fin-89:break-even',  # Page's formula and explanation give the direction directly: more fixed costs, more units
    'gb-bm-035:feedback',  # Page says useful feedback names a specific action, which picks the answer
    'gb-bm-044:stress-management',  # Page says managing stress means tackling the cause where you can, which is the answer
    'gb-bm-049:stress-management',  # Page says managers help by setting realistic workloads and clear priorities, which is the answer
    'gb-bm-051:active-listening',  # Explanation defines paraphrasing and its example ('So the delivery came...?') has the same form as the correct
    'gb-bm-054:active-listening',  # Page says active listeners ask questions when something is unclear, which is the answer
    'gb-bm-083:feedback',  # Page says describe the specific action, which is the answer
    'gb-bm-086:opportunity-cost',  # Explanation states opportunity cost includes non-cash items and is not every option, deciding the true/false c
    'gb-bm-091:opportunity-cost',  # Page says it is only the single best alternative, not every option, which is the trap tested
    'gb-bm-124:six-sigma',  # Page says Six Sigma cuts variation, which is the answer (narrow the spread)
    'gb-bm-134:pareto',  # Explanation says the chart has a line for the running total, which is the cumulative-percentage answer.
    'gb-ent-045:stress-management',  # Page separates tackling the cause from self-care, which sorts the problem-focused choice
    'gb-ent-046:stress-management',  # Page example plans one task per evening while keeping a break, which is the answer
    'gb-ent-085:feedback',  # Page's specific-action rule picks the constructive choice
    'gb-ent-087:opportunity-cost',  # Page says opportunity cost includes non-cash income given up, which is the answer
    'gb-ent-094:supply-demand',  # Page gives the direction of a demand shift on price and quantity, which picks the answer without the chart
    'gb-ent-121:six-sigma',  # Page says Six Sigma reduces variation, pointing straight at sigma as spread
    'gb-ent-131:pareto',  # Explanation says the chart ranks causes by how often they occur, which is the data the question asks for.
    'gb-fin-014:conflict-resolution',  # Page says to focus on the problem rather than the person, which is what the answer says
    'gb-fin-046:stress-management',  # Page names rest and protecting sleep, which is the answer
    'gb-fin-084:feedback',  # Page's specific-not-judging rule picks the answer among the I statements
    'gb-fin-085:feedback',  # Page says useful feedback is specific, which picks the focused request
    'gb-fin-086:opportunity-cost',  # Page says it includes income you could have earned, picking the forgone interest
    'gb-fin-106:inflation',  # Page example works the same 150 to 156 case to 4%
    'gb-fin-110:interest-rate',  # Page says the central bank sets the policy rate, which names the answer
    'gb-fin-112:bond',  # Page says bond prices fall when market rates rise, the answer
    'gb-fin-115:inflation',  # Page says central banks raise rates to slow inflation, the rule the question tests
    'gb-fin-126:six-sigma',  # Page says DMAIC begins with defining the problem, which is the answer
    'gb-fin-128:kaizen',  # Page says kaizen is small changes suggested by workers, which picks the answer
    'gb-fin-134:root-cause',  # Page contrasts a fix that lasts a day with one that keeps the problem away, which is the answer
    'gb-fin-141:six-sigma',  # Page says Six Sigma cuts variation, which picks the branch with wider spread
    'gb-ht-001:stress-management',  # Page recommends exercise and rest, which is the walk answer
    'gb-ht-043:stress-management',  # Page says too much stress hurts sleep, the answer
    'gb-ht-046:stress-management',  # Page's tactic of splitting work into one step at a time is the answer
    'gb-ht-081:feedback',  # Page says useful feedback names a specific action, which picks the answer
    'gb-ht-084:feedback',  # Page says feedback must describe a specific action, the weakness tested
    'gb-ht-091:opportunity-cost',  # Page says opportunity cost is only the single best alternative, not the sum, the rule tested
    'gb-ht-092:supply-demand',  # Page states buyers' and sellers' quantities are equal at equilibrium
    'gb-ht-097:supply-demand',  # Page says a demand shift moves price and quantity together, the rule tested
    'gb-ht-101:market-structures',  # Explanation says in monopolistic competition each seller makes its product a little different, citing restaura
    'gb-ht-111:interest-rate',  # Page says higher rates make firms borrow and spend less
    'gb-ht-134:quality-control',  # Page frames a defect as failing the standard, which is the answer
    'gb-ht-146:project-scope',  # Explanation says writing scope down lets everyone agree on what finished looks like, which is the correct reas
    'gb-mkt-007:active-listening',  # Page defines active listening as paraphrasing, the answer
    'gb-mkt-010:feedback',  # Page's rules (name what went well, specific, soon after) select the answer
    'gb-mkt-011:opportunity-cost',  # Page says opportunity cost is the single alternative given up, the answer
    'gb-mkt-015:control-chart',  # Explanation says a point outside a limit signals a special cause worth investigating, matching the correct cho
    'gb-mkt-016:pareto',  # Example uses the same 100-complaint scenario with late deliveries and wrong items as the top two causes, match
    'gb-mkt-073:stress-management',  # Page says managers help by setting clear priorities, pointing to asking them
    'gb-mkt-094:nonverbal',  # Classification answered by the definition: a frown is body language, the only nonverbal choice.
    'gb-mkt-099:nonverbal',  # Page says steady eye contact signals interest, the answer
    'gb-mkt-100:feedback',  # Page contrasts a specific measurable comment with a vague one, the answer
    'gb-mkt-102:feedback',  # Page says feedback should come soon after the action; only the answer says soon
    'gb-mkt-117:opportunity-cost',  # Page's rule and two-option example work the same case: the forgone option's value
    'gb-pf-041:stress-management',  # Page advises splitting into steps plus rest, which is the answer
    'gb-pf-050:stress-management',  # Page's example lists tasks by due date and plans them, the answer
    'gb-pf-082:feedback',  # Page says useful feedback names a specific action rather than judging, the answer
    'gb-pf-084:feedback',  # Page says useful feedback names a specific action to change, the answer
    'gb-pf-087:opportunity-cost',  # Page defines opportunity cost as the single best alternative given up, verbatim the answer
    'gb-pf-095:supply-demand',  # Page states a rise in demand shifts right and raises price, the direction tested
    'gb-pf-110:interest-rate',  # Page says the central bank sets the policy rate, the fact tested
    'gb-pf-117:exchange-rate',  # Page says a falling Canadian dollar makes imports cost Canadians more
    'gb-pf-121:six-sigma',  # Page says DMAIC starts with defining the problem, the answer
    'gb-pf-124:six-sigma',  # Page says DMAIC ends by controlling the process so gains last, the answer
    'gb-pf-125:six-sigma',  # Page gives DMAIC running from defining to controlling; only the answer starts Define and ends Control
    'gb-pf-130:control-chart',  # Explanation says a point outside a limit signals a special cause worth investigating, the exact next step.
    'gb-pf-194:performance-appraisal',  # Page says appraisal measures results against agreed goals, the answer
    'gb-pf-216:capacity',  # Page's definition of capacity is the answer word for word
    'hos-118:destination-marketing',  # Page says DMOs are funded by government or a fee on hotel bills, the answer
    'hos-128:food-cost',  # Page says a rising food cost points to waste, the answer
    'hos-143:allergen',  # Page example has the server check with the kitchen to make the dish safe, the answer
    'hos-156:adr',  # Page says ADR can rise while revenue falls if rooms sit empty, the answer
    'hos-156:revpar',  # Page states RevPAR = ADR x occupancy, which settles the conceptual question
    'hos-459:franchising',  # Explanation says franchisees must follow the franchisor's rules on things like design, which is what a brand s
    'hos-490:service-recovery',  # Page defines the service recovery paradox, the answer
    'ht-31:revpar',  # Definition 'revenue per available room' makes 'revenue per available seat hour' the obvious analogue.
    'ht-57:stakeholder',  # Page says stakeholders include outside groups such as the local community, picking the only broad choice
    'ht-7:destination-marketing',  # Page's definition of destination marketing is the answer
    'ht-88:sustainability',  # Page says sustainability steps save money and honest claims build trust, the answer
    'mkt-122:segmentation',  # Page defines the behaviour base as how often people buy, which names the answer
    'mkt-123:segmentation',  # Page says a useful segment must be big enough to be worth serving, the criterion tested
    'mkt-126:survey',  # Page says a survey sample must represent the whole group, the answer
    'mkt-138:conversion-rate',  # Page says clicks can come with low conversion when checkout or price fails, the answer
    'mkt-143:gross-margin',  # Page example works the same 80/52/35% margin case to the answer
    'mkt-14:target-market',  # Page says selling to everyone means the message fits no one, the answer
    'mkt-161:marketing-research',  # Page says research starts by stating the question, the answer
    'mkt-164:packaging',  # Page says packaging protects the product and separately that it sells, the contrast tested
    'mkt-178:packaging',  # Page says packaging carries legally required facts like ingredients, pointing to the answer
    'mkt-180:buying-process',  # Page lists the buying process starting with need recognition, the answer
    'mkt-18:differentiation',  # Page example shows differentiation letting a seller charge more, the answer
    'mkt-22:elasticity',  # Page names medicine as a typical inelastic necessity, the answer
    'mkt-243:churn',  # Page's definition of churn is the answer
    'mkt-30:distribution-channel',  # Explanation says wholesalers buy in bulk and supply stores, pointing to the break-bulk answer, the only choice
    'mkt-36:distribution-channel',  # Page says intermediaries do the storing and selling a producer would otherwise do, the answer
    'mkt-50:swot',  # Explanation says threats are external such as a new competitor, and the example names a chain opening as a thr
    'mkt-64:segmentation',  # Page lists age as demographic, income demographic, buying frequency behavioural, settling every pair
    'mkt-69:marketing-research',  # Page says research starts by stating the question, the answer
    'mkt-80:product-life-cycle',  # Page says introduction has low sales and high costs, the answer
    'mkt-82:packaging',  # Page lists protection and information as packaging functions, leaving only the answer
    'mkt-85:customer-lifetime-value',  # Page defines CLV as total money over the relationship, the answer
    'pfl-105:credit-score',  # Page says paying on time matters most, the answer
    'pfl-106:credit-score',  # Page says credit use is the next factor and its example ties low use to a high score
    'pfl-111:tfsa',  # Explanation states withdrawals are added back to room at the start of the next calendar year, the exact answer
    'pfl-115:marginal-tax',  # Page says a higher rate applies only to income inside the higher band, the answer
    'pfl-132:budget',  # Page names rent as a fixed expense, the answer
    'pfl-142:gic',  # Asks the main feature of a GIC; the definition (deposit returned at a guaranteed rate) is the answer.
    'pfl-151:effective-rate',  # Explanation defines APR as the yearly rate, matching 'the yearly cost of borrowing'.
    'pfl-184:inflation',  # Page says pay rising more slowly than prices means you can afford less, the direction tested
    'pfl-214:rrsp',  # Page says contributions cut taxable income and save at the marginal rate, with the same worked case
    'pfl-2:credit-score',  # Page says paying on time matters most, the answer
    'pfl-351:student-loan',  # Page says repayment starts six months after full-time study ends, the answer
    'pfl-378:liability',  # Explanation and example (customer slips; liability insurance covers her costs) give 'claims from harm caused t
    'pfl-38:payroll-deductions',  # Page says employers must take CPP and EI, the answer
    'pfl-446:will',  # Explanation says the executor pays the debts and then hands out what is left, which is the answer.
    'pfl-462:will',  # Page says a power of attorney acts for you while you are alive, implying it ends at death
    'pfl-470:credit-score',  # Page says paying on time and low credit use drive the score, the answer
    'pfl-479:gic',  # Page says a cashable GIC pays a lower rate, so locking in earns more, the answer
    'pfl-57:student-loan',  # Page says repayment starts six months after full-time study ends, the answer
    'pfl-5:payroll-deductions',  # Page says net pay is what remains after tax and CPP deductions, the answer
    'pfl-66:consumer-protection',  # Page says a warranty promises the product works as intended, pointing to defects
    'pfl-6:deductible',  # Page's definition of a deductible is the answer
    'pfl-81:tfsa',  # Page says TFSA growth and withdrawals are never taxed, the answer
    'pfl-82:tfsa',  # Page says withdrawn room returns at the start of the next calendar year, the answer
    'pfl-88:emergency-fund',  # Page says the fund should be safe and easy to reach, in savings not shares, the answer
    'pfl-95:will',  # Page says a will directs who receives your property, the answer
    'pfl-96:beneficiary',  # Page says a named beneficiary is paid outside the estate, the answer
    'pfl-97:compensation',  # Page says benefits are part of compensation, the answer
    'sc-bm-001:org-structure',  # Page describes grouping jobs by function into departments, the answer
    'sc-bm-056:recruitment',  # Definition (finding people and attracting them to apply, with selection coming after) is the correct choice.
    'sc-bm-080:health-safety',  # Explanation says removing a hazard is better than relying on protective equipment, naming PPE as the weaker co
    'sc-bm-146:capacity',  # Formula/definition says utilization compares actual output with maximum, which is the pair asked for
    'sc-bm-205:leading-indicator',  # Explanation says sales quotes come before sales and the example uses bookings, pointing to 'meetings booked'.
    'sc-bm-269:performance-appraisal',  # Page says appraisals work best with feedback throughout the year, the rule tested
    'sc-bm-275:feedback',  # Page says useful feedback names a specific action soon after it, which picks the answer
    'sc-bm-343:project-scope',  # Definition includes 'the limits of what it will not include', matching the 'not included' line.
    'sc-bm-378:safety-stock',  # Asks why safety stock is held; the definition (a buffer in case demand rises or delivery is late) is the answe
    'sc-bm-384:safety-stock',  # Definition says safety stock buffers late deliveries, so more reliable delivery means less is needed
    'sc-bm-399:safety-stock',  # Page says safety stock covers surprise demand, which decides the unpredictable item
    'sc-bm-417:data-privacy',  # Page says to collect only what is needed, the exact problem tested
    'sc-bm-435:leadership-style',  # Page example is a kitchen fire where the chef gives orders, the same case and style
    'sc-bm-449:leadership-style',  # Democratic leader asks input then decides, which resolves participative vs directive
    'sc-bm-479:stock',  # Page says common shares carry a vote, the right tested
    'sc-bm-480:governance',  # Explanation says the board hires and oversees senior managers, so appointing a CEO is given away.
    'sc-bm-481:governance',  # Explanation says governance separates those who run the company from those who watch over it, the reason teste
    'sc-ent-024:pitch',  # Page says a strong pitch shows evidence customers want it, the answer
    'sc-ent-097:corporation',  # Page states the exact comparison: corporation costs more and limits liability, sole owner personally liable
    'sc-ent-129:pilot',  # Page contrasts pilot (near-finished, real use) with MVP (tests one assumption), the distinction tested
    'sc-ent-146:mvp',  # Page example is a hand-run booking form with paid bookings, the same MVP pattern as the answer
    'sc-ent-157:capacity',  # Definition of capacity as max output picks the only output question
    'sc-ent-167:capacity',  # Definition of capacity as max output picks production not keeping up
    'sc-ent-177:trademark',  # Definition says a trademark is a mark identifying the source, so only the slogan fits
    'sc-ent-181:trademark',  # Definition says a trademark tells customers which business the product comes from
    'sc-ent-205:runway',  # Definition states what runway measures
    'sc-ent-207:runway',  # Formula and 'cutting costs slows the burn and lengthens the runway' answer this no-numbers direction question 
    'sc-ent-209:burn-rate',  # Page defines net burn as spending minus money coming in, gross as all spending, which answers it
    'sc-ent-225:depreciation',  # Page says no cash leaves when depreciation is recorded, the trap in the question
    'sc-ent-247:vesting',  # Explanation says vesting stops someone who leaves early from walking away with stock they did not earn, the co
    'sc-ent-305:customer-lifetime-value',  # Definition states CLV is the total from a customer over the whole relationship
    'sc-ent-306:payback',  # Formula gives cost and periodic inflow as the two figures asked for
    'sc-ent-318:cac',  # Definition says CAC is sales and marketing spending to win new customers
    'sc-ent-345:franchising',  # Page says franchisees must follow the franchisor's rules
    'sc-ent-399:incubator',  # Page lists the defining features of an accelerator, which picks the option
    'sc-ent-456:royalty',  # Page defines royalty as a payment for the right to use and its example is a licence
    'sc-fin-024:equity',  # Explanation says equity shrinks with money the owners take out, identifying the withdrawal.
    'sc-fin-027:gross-margin',  # Page states gross margin is gross profit as a percentage of revenue
    'sc-fin-049:inventory-turnover',  # Page says low turnover can mean holding too much stock, which the answer fixes
    'sc-fin-050:current-ratio',  # Page says a ratio above 1 means more assets than debts, the threshold tested
    'sc-fin-057:compound-interest',  # Page says more frequent compounding makes the final amount larger
    'sc-fin-066:compound-interest',  # Page explains interest joins the balance and earns interest, the answer's reason
    'sc-fin-069:present-value',  # Definition says discounting uses the return you could earn meanwhile
    'sc-fin-080:equity',  # Explanation defines equity financing as selling part ownership, which is the correct choice.
    'sc-fin-082:equity',  # Explanation contrasts equity financing with debt that must be repaid, which is the answer.
    'sc-fin-084:accounts-payable',  # Definition says AP is owed to suppliers for goods bought on credit, i.e. trade credit
    'sc-fin-093:line-of-credit',  # Page contrasts a term loan lump sum with a line kept for short cash gaps, the answer
    'sc-fin-113:depreciation',  # Page says no cash leaves when depreciation is recorded, the trap in the question
    'sc-fin-208:fixed-costs',  # Classification question answered by the definition: the yearly permit is the only cost not tied to units sold.
    'sc-fin-226:internal-control',  # Page names separation of duties as cash handler not recording it, the answer
    'sc-fin-235:internal-control',  # Page example is the same case: one person opens mail and another records payments
    'sc-fin-284:cash-conversion',  # Page says a negative cycle means customers pay before suppliers, the answer
    'sc-fin-299:cash-conversion',  # Page says a negative cycle means customers pay before suppliers, the answer
    'sc-fin-346:bank-reconciliation',  # Page says uncleared cheques are normal reconciling items, which settles the question
    'sc-fin-460:audit',  # Page says a clean opinion means fairly presented, which maps directly to unmodified
    'sc-fin-498:stock',  # page says shares give a claim on profits and a vote, which is the answer
    'sc-ht-079:service-recovery',  # page ties staff authority to fixing the problem, which identifies Resolve
    'sc-ht-081:service-recovery',  # page gives the order listen, apologize, then fix, which answers what comes next
    'sc-ht-155:beo',  # page and example list room setup and menu as BEO contents
    'sc-ht-206:occupancy',  # definition (rooms sold over rooms available) directly answers what raises occupancy
    'sc-ht-222:adr',  # page states ADR can rise while the hotel earns less because rooms sit empty
    'sc-ht-238:menu-engineering',  # Explanation says dogs (low on both measures) are dropped or reworked, which is the answer once the item is cla
    'sc-ht-247:menu-engineering',  # Explanation says stars are kept and shown off, pointing to keeping the recipe unchanged.
    'sc-ht-261:allergen',  # page names cross-contact through shared fryer oil, the exact case
    'sc-ht-263:allergen',  # page says an allergic reaction can need emergency care
    'sc-mkt-013:distribution-channel',  # page's example of a direct channel is a farm selling at its own stand
    'sc-mkt-027:segmentation',  # page lists behaviour, such as how often people buy, as a segmentation basis
    'sc-mkt-090:sales-promotion',  # page says sales promotion pushes for action right away
    'sc-mkt-100:sales-promotion',  # page defines a short-term offer and contrasts it with advertising
    'sc-mkt-116:swot',  # Explanation states the internal-vs-external rule (abilities the business controls are strengths) that the ques
    'sc-mkt-122:swot',  # Explanation states threats are external, the classification tested (the external positive choice is plainly an
    'sc-mkt-131:swot',  # Explanation states opportunities are external and strengths internal, the exact distinction tested.
    'sc-mkt-133:segmentation',  # page lists each segmentation basis with examples, enough to eliminate
    'sc-mkt-138:segmentation',  # page lists the bases with examples, enough to pair usage rate and loyalty
    'sc-mkt-140:segmentation',  # page names geography as a basis, matching location-based catalogues
    'sc-mkt-145:segmentation',  # page lists demographics, behaviour and geography, enough to eliminate
    'sc-mkt-178:product-mix',  # page defines depth as versions within a line
    'sc-mkt-183:product-mix',  # page says a new line widens and a new version deepens
    'sc-mkt-185:product-mix',  # page defines width as the number of lines
    'sc-mkt-189:product-mix',  # page says adding versions to a line deepens it
    'sc-mkt-197:product-mix',  # page says adding lines spreads risk
    'sc-mkt-199:product-mix',  # page defines width as the number of lines, which picks the only 'B wider' choice
    'sc-mkt-231:conversion-rate',  # page gives the conversion rate formula the question asks for
    'sc-mkt-276:packaging',  # page says packaging protects the product on its way to the customer
    'sc-mkt-279:differentiation',  # page defines differentiation as standing out from competitors
    'sc-mkt-284:packaging',  # page says packaging gives required facts, separating information from the rest
    'sc-mkt-285:packaging',  # page says packaging protects the product in transit
    'sc-mkt-289:packaging',  # page says packaging protects the product in transit
    'sc-mkt-292:differentiation',  # page defines differentiation as standing out from competitors
    'sc-mkt-317:buying-process',  # page lists the five steps in order, so evaluation follows information search
    'sc-mkt-403:click-through-rate',  # page gives the CTR formula the question asks for
    'sc-pf-006:budget',  # page defines variable vs fixed expenses with rent as fixed
    'sc-pf-014:budget',  # page says variable expenses like food change
    'sc-pf-032:credit-score',  # page says checking your own report does not lower your score
    'sc-pf-041:credit-score',  # page says checking your own report does not lower your score
    'sc-pf-063:inflation',  # page says if pay rises slower than prices you can afford less
    'sc-pf-069:bond',  # page says bond prices fall when market rates rise
    'sc-pf-079:gic',  # page says a non-redeemable GIC locks money in until the end of the term
    'sc-pf-091:gic',  # page says the GIC trade-off is access and non-redeemable locks money in
    'sc-pf-100:gic',  # page contrasts non-redeemable and cashable GICs on early withdrawal
    'sc-pf-133:liability',  # page defines liability as responsibility for harm to others
    'sc-pf-165:compound-interest',  # page says more frequent compounding gives a larger amount
    'sc-pf-165:effective-rate',  # page says more frequent compounding widens the gap over APR
    'sc-pf-167:effective-rate',  # page example works 12% APR compounded monthly to 12.68%, the same case
    'sc-pf-180:student-loan',  # definition says a student loan is repaid after you finish
    'sc-pf-192:student-loan',  # page says only the loans have to be repaid, not grants
    'sc-pf-219:tfsa',  # page says withdrawals are added back to room only next year
    'sc-pf-224:tfsa',  # page says withdrawals are added back to room only next year
    'sc-pf-281:amortization',  # page says a longer amortization means smaller payments but more interest
    'sc-pf-283:mortgage',  # Explanation states that a fixed rate holds only for the term and the term differs from the amortization, which
    'sc-pf-286:amortization',  # page defines amortization as the whole payoff period vs the term
    'sc-pf-286:mortgage',  # page defines term as current contract and amortization as the whole loan
    'sc-pf-288:mortgage',  # page says a variable rate moves with the lender's prime rate
    'sc-pf-292:mortgage',  # page says a fixed rate holds for the term, and term differs from amortization
    'sc-pf-305:debt-repayment',  # page says both methods pay the minimum on every debt
    'sc-pf-309:debt-repayment',  # page says avalanche targets the highest interest rate first
    'sc-pf-314:debt-repayment',  # page says avalanche targets the highest interest rate first
    'sc-pf-315:debt-repayment',  # page says snowball targets the smallest balance first
    'sc-pf-318:debt-repayment',  # page says the paid-off payment rolls onto the next smallest balance
    'sc-pf-347:identity-theft',  # definition says identity theft is using stolen details to borrow or open accounts
    'sc-pf-363:beneficiary',  # definition says the beneficiary receives the policy money when the owner dies
    'sc-pf-368:beneficiary',  # page says a named beneficiary is paid directly rather than through the estate
    'sc-pf-393:deductible',  # page says a higher deductible lowers the premium because you take on more of each loss
    'sc-pf-408:consumer-protection',  # page says consumer law is mostly provincial, so rules depend on where you live
    'sc-pf-430:inflation',  # page says inflation reduces purchasing power
    'sc-pf-483:emergency-fund',  # page says an emergency fund is only for unexpected costs
    'sc-pf-495:emergency-fund',  # page says an emergency fund is only for unexpected costs
    'fin-31:balance-sheet',  # diagram pass: The diagram lists accounts receivable, equipment and retained earnings as balance-sheet items, so co
    'gb-pf-141:kaizen',  # diagram pass: The question only asks to recognise a small continuous fix, and the page's tape-dispenser example (m
    'gb-pf-145:kaizen',  # diagram pass: The cycle diagram ends 'keep what works, then start again with the next small problem', which is the
    'ht-87:sustainability',  # diagram pass: Diagram's People side ('Support the local community') restates the answer that local hiring keeps in
    'sc-ent-026:feasibility',  # diagram pass: Diagram's Customers stage ('Do enough people want it?') paraphrases the correct choice for what a ma
    'sc-fin-315:npv',  # diagram pass: The page's example and equation diagram are this question's own case: $10,000, $6,000 a year for 2 y
    'sc-fin-395:credit-terms',  # diagram pass: Page and timeline state that net 30 means the full amount by day 30 with no discount, which answers 
    'sc-ht-420:distribution-channel',  # diagram pass: Page and diagram say a wholesaler buys in bulk, which maps straight onto the committed room block th
    'sc-pf-170:compound-interest',  # diagram pass: The page's example is this question's own case ($1,500 at 4% for 3 years = $1,687.30), and the chart
    'sc-pf-173:effective-rate',  # diagram pass: The page's formula, (1 + APR / periods)^periods - 1, is the correct choice written out; the question
    'fin-129:balance-sheet',  # diagram pass: Diagram lists accounts payable as a liability, naming the correct choice among the options
    'fin-14:balance-sheet',  # diagram pass: Diagram lists accounts payable as a liability, naming the correct choice among the options
    'sc-ent-037:feasibility',  # diagram pass: Market stage and 'enough customers want the idea' name the exact feasibility area asked
    'sc-ent-041:feasibility',  # diagram pass: Market stage ('count likely buyers') vs Costs stage sorts the evidence and points at the deposits
    'sc-mkt-281:packaging',  # diagram pass: Matrix names Protect as a packaging job, the exact function asked for the seal
    'sc-mkt-298:packaging',  # diagram pass: Matrix names Protect as a packaging job, the exact function asked for the film
    'sc-pf-173:compound-interest',  # diagram pass: Formula's (1 + rate)^n shape singles out the only choice with an exponent
}

DROP = {
    'bma-81:buying-process',  # A management decision-making process, while the page is the consumer buying process
    'bma-94:sustainability',  # Sustainable competitive advantage means durable, not environmental sustainability
    'bus-150:consumer-protection',  # warranty as a contract term, not consumer protection
    'bus-259:equity',  # pay equity, not ownership equity
    'bus-318:attrition-clause',  # staff attrition, not a group booking attrition clause
    'bus-384:audit',  # A 'recurring meeting audit' is a review of meetings, not a financial audit.
    'bus-388:bank-reconciliation',  # reconciling a sales and operations plan, not a bank reconciliation
    'bus-450:capacity',  # Project capacity is organisational bandwidth for project work, not production output
    'bus-485:feedback',  # accessibility feedback process means user complaints, not performance feedback
    'ent-113:sustainability',  # Sustainable competitive advantage means durable, not environmental sustainability
    'ent-200:onboarding',  # Product/user onboarding in a start-up, not employee onboarding.
    'ent-277:contract',  # Contract manufacturer is an outsourced producer, not contract law
    'ent-278:occupancy',  # Occupancy cost ratio is a shop's rent against sales, while the page is hotel room occupancy
    'ent-340:effective-rate',  # effective hourly rate for a consultant, not an interest rate
    'ent-354:packaging',  # packaging a service means bundling it at a price
    'ent-380:co-operative',  # co-op student work placement, not a co-operative business
    'ent-436:dividend',  # patronage dividend is a co-op refund to members, not a shareholder dividend
    'fin-129:liability',  # Balance-sheet liability (a debt), while the page explains legal liability
    'fin-14:liability',  # Balance-sheet liability (a debt), while the page explains legal liability
    'fin-23:business-cycle',  # 'Expansion' means a business growing, not the expansion phase of the business cycle.
    'fin-261:compensation',  # securities commission is a regulator, not pay
    'fin-297:diversification',  # diversified company means many business lines, not a diversified portfolio
    'fin-324:consumer-protection',  # warranty provision is an accounting estimate
    'fin-325:liability',  # liability as an accounting obligation, not legal responsibility
    'fin-333:credit-score',  # corporate/bond credit rating, not a personal credit score
    'fin-348:sales-promotion',  # bond coupon payment, not a sales promotion coupon
    'fin-455:liability',  # grant recorded as an accounting liability
    'gb-bm-091:packaging',  # 'Packaging' is part of the company name Pembrook Packaging; the question is about opportunity cost.
    'gb-bm-115:income-tax',  # Corporate taxable income, while the page explains personal income tax, RRSP deductions and refunds
    'gb-bm-156:budget-variance',  # Earned-value schedule variance, not a budget-versus-actual variance; page formula gives a wrong distractor
    'gb-bm-198:compensation',  # workers' compensation is injury insurance, not pay
    'gb-ent-008:pitch',  # Sales pitch to a buyer, not a business-idea pitch to investors
    'gb-fin-020:conflict-resolution',  # 'Conflict of interest' is an ethics concept, not conflict resolution between people.
    'gb-fin-072:pitch',  # vocal pitch, not a business pitch
    'gb-fin-109:mortgage',  # 'Mortgage' is part of the company name Pinecrest Mortgage; the question is about unemployment types.
    'gb-fin-160:budget-variance',  # Earned-value schedule variance, not a budget-versus-actual variance; page formula misleads
    'gb-fin-198:equity',  # pay equity law, not ownership equity
    'gb-fin-203:customer-retention',  # Employee retention, while the page explains customer retention
    'gb-ht-038:audit',  # A hotel night auditor is a front-desk role; the question is about shift handover, not a financial audit.
    'gb-ht-166:allergen',  # Feather-pillow allergy linked to a food-allergen page
    'gb-ht-217:credit-utilization',  # Capacity utilization of hotel rooms, linked to credit utilization.
    'gb-mkt-003:pitch',  # Agency's client pitch in a conflict question; page is an investor pitch and off-topic
    'gb-pf-078:lean',  # 'Lean away' is body language, linked to lean operations.
    'gb-pf-103:stock',  # 'Shares' means market shares, not shares of stock.
    'gb-pf-248:conflict-resolution',  # 'Updates conflict' means conflicting file versions, not interpersonal conflict.
    'hos-199:fifo',  # FIFO kitchen stock rotation, not the inventory costing method
    'hos-207:compensation',  # Commission here is a fee a hotel pays a booking agency; page is about a worker's pay
    'hos-265:capacity',  # venue capacity means headcount limit, not production output
    'hos-273:compensation',  # agency's sales commission is a business fee, not employee pay
    'hos-275:compensation',  # platform commission is a fee charged to the restaurant
    'hos-346:exchange-rate',  # currency symbols on menus, not exchange rates
    'hos-363:delegation',  # Delegates means convention attendees; page is about delegating authority
    'hos-417:fifo',  # first in first out kitchen stock rotation, not the costing method
    'ht-13:capacity',  # carrying capacity of a tourism destination, not production capacity
    'ht-47:fifo',  # FIFO kitchen storeroom rotation, not the costing method
    'mkt-212:consumer-protection',  # warranty as a product element in the four Ps, not consumer law
    'mkt-296:compensation',  # affiliate commission is a referral fee, not employee pay
    'mkt-333:pitch',  # A sales product pitch here; page is an investor pitch and says a strong pitch starts from the problem, which m
    'mkt-34:co-operative',  # Co-operative advertising funds linked to a page on co-operative businesses
    'mkt-362:reach-frequency',  # purchase frequency in RFM, not ad frequency
    'pfl-128:co-operative',  # co-op education programme, not a co-operative business
    'pfl-133:fixed-costs',  # personal fixed monthly expenses, not business cost behaviour
    'pfl-177:will',  # power of attorney is a separate document from a will
    'pfl-179:depreciation',  # A car losing market value; page is accounting depreciation and its straight-line formula points to a distracto
    'pfl-17:inflation',  # lifestyle inflation is personal spending creep, not price inflation
    'pfl-240:stress-management',  # mortgage stress test, not personal stress management
    'pfl-241:equity',  # home equity (personal home value minus mortgage), not business owners equity
    'pfl-246:deductible',  # tax-deductible expenses, not insurance deductible
    'pfl-253:lease-buy',  # residential tenancy lease, not lease-versus-buy
    'pfl-254:lease-buy',  # residential tenancy lease, not lease-versus-buy
    'pfl-264:inflation',  # Lifestyle inflation is rising spending; page is price inflation and points to a distractor
    'pfl-282:equity',  # equity = stocks in asset allocation
    'pfl-330:survey',  # investor risk-tolerance questionnaire, not a survey of a group
    'pfl-442:identity-theft',  # A grandparent scam is an impostor fraud, not identity theft.
    'pfl-461:will',  # power of attorney is a different document from a will
    'pfl-58:co-operative',  # Co-op education programme linked to a page on co-operative businesses
    'sc-bm-138:credit-utilization',  # Capacity utilization of a production line, linked to a credit utilization page.
    'sc-bm-192:seasonality',  # seasonal fee = billing per season, not demand seasonality
    'sc-bm-202:leading-indicator',  # lagging indicator is the opposite of a leading indicator
    'sc-bm-207:leading-indicator',  # lagging indicator is the opposite of a leading indicator
    'sc-bm-236:governance',  # 'Top the board' means a leaderboard, not a board of directors.
    'sc-bm-361:quality-control',  # quality assurance is the contrasted concept, not quality control
    'sc-bm-367:audit',  # Auditor here reviews production quality procedures; page is a financial-records audit
    'sc-bm-369:quality-control',  # quality assurance is the contrasted concept, not quality control
    'sc-bm-450:pitch',  # Stem is a sales pitch to a customer; page is an investor pitch
    'sc-ent-040:pilot',  # drone pilot certificate, not a pilot test
    'sc-ent-416:contract',  # contract lab = outsourced manufacturer, not the legal-agreement idea
    'sc-fin-072:mortgage',  # Down payment on a van; page is a home mortgage
    'sc-fin-188:dividend',  # Patronage dividend from a credit union; page is a share dividend
    'sc-fin-190:compensation',  # Commission is a broker's trading fee; page is commission as employee pay
    'sc-fin-274:stock',  # 'Stocks thousands of bolts' means holds inventory; the page is about shares.
    'sc-fin-355:amortization',  # Amortizing an intangible asset; page is loan amortization
    'sc-ht-030:occupancy',  # occupancy stage of the guest cycle, not occupancy rate
    'sc-ht-039:occupancy',  # 'occupancy' here is the guest-cycle stage, not the occupancy rate
    'sc-ht-048:occupancy',  # 'occupancy' here is the guest-cycle stage, not the occupancy rate
    'sc-ht-112:health-safety',  # 'Physical hazards' in food safety means foreign objects in food, not workplace injury hazards.
    'sc-ht-410:compensation',  # commission paid to travel agencies, not employee compensation
    'sc-ht-413:compensation',  # commission kept by an online travel agency, not employee compensation
    'sc-ht-414:compensation',  # commission kept by an online travel agency, not employee compensation
    'sc-ht-415:compensation',  # agent booking commission paid by hotel, not employee compensation
    'sc-ht-416:compensation',  # commission paid to travel agencies, not employee compensation
    'sc-ht-423:compensation',  # OTA booking commission, not employee compensation
    'sc-mkt-006:diversification',  # Ansoff diversification (new product, new market), linked to investment diversification.
    'sc-mkt-035:diversification',  # Stem means product-market (Ansoff) diversification; the page is about spreading investments.
    'sc-mkt-044:diversification',  # Ansoff diversification vs product development, linked to investment diversification.
    'sc-mkt-106:pitch',  # pitching a story to reporters (publicity), not an investor pitch
    'sc-mkt-248:pitch',  # creators pitching a sponsor, not an investor pitch
    'sc-mkt-254:consumer-protection',  # warranty as a product feature, not consumer protection law
    'sc-mkt-295:health-safety',  # 'Choking hazard' is a product warning label, linked to a workplace health and safety page.
    'sc-mkt-367:stress-management',  # 'stress' here means emphasize, not stress management
    'sc-mkt-392:consumer-protection',  # warranty as a product feature, not consumer protection law
    'sc-mkt-439:royalty',  # 'royalty' here is ad wording for kings and queens, not a licence payment
    'sc-pf-010:lease-buy',  # apartment rental lease linked to a car lease-versus-buy page
    'sc-pf-080:equity',  # equity fund = stock fund
    'sc-pf-084:equity',  # equity fund = stock fund
    'sc-pf-095:equity',  # equity fund = stock fund
    'sc-pf-098:equity',  # equity fund = stock fund
    'sc-pf-099:equity',  # equity fund = stock fund
    'sc-pf-201:deductible',  # 'tax deductible' linked to an insurance deductible page
    'sc-pf-202:deductible',  # tax-deductible contributions linked to an insurance deductible page
    'sc-pf-204:payroll-deductions',  # tax deductions for contributions linked to a payroll deductions page
    'sc-pf-211:beneficiary',  # RESP beneficiary is the student, not a death-benefit beneficiary
    'sc-pf-215:beneficiary',  # RESP beneficiary receives education payments, not death benefit
    'sc-pf-259:mortgage',  # down payment is not a mortgage
    'sc-pf-275:mortgage',  # down payment is not a mortgage
    'sc-pf-355:will',  # power of attorney is contrasted with a will
    'sc-pf-358:will',  # power of attorney is contrasted with a will
    'sc-pf-365:will',  # power of attorney is contrasted with an executor
    'sc-pf-369:will',  # power of attorney is contrasted with estate role
    'sc-pf-419:quality-control',  # product defect under a warranty, not quality control
    'mkt-23:variable-costs',  # diagram pass: 'Cost per unit' here is the product's full unit cost for a markup price, not variable cost per unit.
}
