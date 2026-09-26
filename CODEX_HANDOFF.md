# Handoff: finish the scenario bank and retire the template questions

For Codex. Written 26 September 2026 by Claude, which built everything up to
this point and will review your work after you finish. Read this whole file
before you change anything, then read `CLAUDE.md` (the project brief; it is
long, and §2, §3, §4, §8.36, §8.45, §8.47, §8.48 and §11 matter most here).

Work on the branch `content-v2`. Do not push, do not tag, do not switch
branches. Commit at the stopping points listed below.

---

## 1. What this project is, in two paragraphs

Glass is an offline iOS study app for high-school students preparing for DECA
competitions in Ontario (Swift, SwiftUI, iOS 16.4, iPhone only). Version 1.0 is
live with 600 questions. Version 2.0 is not yet submitted. 2.0 had grown the
bank to 15,000 questions, but 12,000 of those were **template questions**
(`LCVI DECA Study App/Data/Generated/ExpandedQuestions.json`): 480 facts
reworded 25 ways each, with "easy" and "hard" versions of the same item. The
user decided to replace them.

The replacement is the **scenario bank**: 4,500 new questions, written
individually in batches, **750 per cluster** across the six clusters. Together
with the 3,000 individually written questions already in Swift
(`Data/Questions/*.swift`, 500 per cluster), the app will ship **7,500
distinct questions, 1,250 per cluster**. Five of the six clusters are done.
Your job is the sixth, then switching the app over.

## 2. Where things stand

Run these first, and expect exactly this state:

```bash
git status --short && git log --oneline -10
python3 Scripts/build_bank.py --progress
```

| Cluster | Scenario (500) | General (250) | Status |
|---|---|---|---|
| marketing | 500 | 250 | done, committed |
| finance | 500 | 250 | done, committed |
| hospitality | 500 | 250 | done, committed |
| businessManagement | 500 | 250 | done, committed |
| entrepreneurship | 500 | 250 | done, committed (Claude finished its review pass) |
| **personalFinancialLiteracy** | **0** | **0** | **yours** |

Every finished cluster went through: a writer, `build_bank.py --check` until
clean, a **blind solver** (a second agent answering every question without
the key), and a fix pass on anything the solver disagreed with or flagged.
You probably cannot run a separate blind solver. That is fine: Claude will run
one over your batches when you are done. Your job is to make them right the
first time.

## 3. Task A: write the Personal Financial Literacy cluster (29 batches, 750 questions)

### 3.1 The plan

```bash
python3 Scripts/bank_plan.py personalFinancialLiteracy pf personalfinancialliteracy \
  "personal finance worlds (a student's first job, a family budget, a bank account, buying a first car, a new renter, a young couple saving for a home)"
```

That prints 29 batch specs. Each has `file`, `kind`, `count`, `focus`, `pis`,
`start` (the first key number) and `charts`. Summary:

- **20 scenario batches**, `Scripts/bank/scenario_personalfinancialliteracy_b01.py`
  to `b20.py`, 25 questions each, keys `sc-pf-001` to `sc-pf-500` (b01 is
  001–025, b02 is 026–050, and so on). Each covers one family from
  `QUESTION_FAMILIES["personalFinancialLiteracy"]` in `Scripts/content_catalog.py`.
  That family's topic, indicator code and four concepts with definitions are
  the ground truth. Use the family's indicator in `pis`.
- **9 general batches**, `Scripts/bank/general_personalfinancialliteracy_b01.py`
  to `b09.py`, keys `gb-pf-001` to `gb-pf-250`. These cover the shared business
  areas every DECA exam tests, set in personal-finance situations when they are
  scenarios. Use only the indicators listed in the spec. They are defined at
  the end of `LCVI DECA Study App/Data/SeedIndicators.swift` under "Shared
  business areas"; read the statements and test what each says. The spec's
  `charts` number is **exact**: that many questions in the batch must carry a
  chart.

### 3.2 The file format

```python
CLUSTER = "personalFinancialLiteracy"
KIND = "scenario"          # or "general"
QUESTIONS = [
    dict(key="sc-pf-001", style="direct", diff="easy",
         text="Which kind of expense stays the same amount every month?",
         choices=["...", "...", "...", "..."], correct=0,
         explain="...",
         why=["...", "...", "...", "..."],
         tags=["budgeting"], pis=["PF:001"]),
    ...
]
```

Open two finished batches first and match them exactly, for example
`Scripts/bank/scenario_finance_b09.py` (break-even, has calculations) and
`Scripts/bank/general_finance_b05.py` (quality management, has charts).

### 3.3 The rules. Every one of these is enforced or was learned the hard way

**Counts per batch.** For a batch of `n` questions:
- **Difficulty:** `easy = round(0.40 n)`, `hard = round(0.27 n)`, and medium is
  the rest. So 25 means 10 easy, 8 medium, 7 hard; 35 means 14 / 12 / 9; 30
  means 12 / 10 / 8; 15 means 6 / 5 / 4. The user asked for a gentler mix than
  even thirds, and the gate allows 10 points of slack from a third.
- **Style:** `direct = round(0.37 n)` and the rest `scenario`. The gate fails a
  batch outside 25 to 50 percent direct.

**Two styles.**
- `style="direct"`: a plain concept question with no story, such as "Which
  registered account lets a first-time buyer save for a home with tax-free
  withdrawals?" Short stems are fine. Most easy questions should be direct.
  **Avoid the barest textbook forms ("What is a TFSA?")**: the older bank
  already asks many of those, and `--check` rejects any stem that exactly
  matches one of the 3,000 individually written questions.
- `style="scenario"`: how real DECA items read. A fictional first name or a
  fictional business, one or two concrete facts, then the question. At least 60
  characters. No real companies, banks or people.

**Choices.**
- Four choices that read as four answers to the same question: same grammar,
  same register, similar length, **same trailing punctuation** (either all end
  with a full stop or none do).
- Distractors are plausible mistakes a student would really make, never jokes.
  They are the teaching surface.

**Answer length is a tell, and the gate measures it.** Across a batch, the
correct choice must be the longest, 2nd, 3rd and shortest about a quarter of
the time each (within 15 points). Its mean length must be no more than 1.25x
the distractors'. It must never lead the next-longest choice by more than 25
characters.
- **Plan the rank before you write each question.** For example: this one's
  answer will be the shortest, the next one's the 2nd longest.
- If a batch leans, run `python3 Scripts/build_bank.py --targets <file>` for
  the exact lengths needed, and test a rewrite with `python3 Scripts/fit_choice.py`.
- **Never fix a lean by padding a distractor with filler (§8.36).** Give it real
  content, or tighten the answer. Never shorten an answer until it stops being
  fully correct (§11 has two real examples).

**The other fields.**
- **why:** exactly four lines, one per choice in order, each naming the specific
  reason that choice is right or wrong. **Do not type "Correct."**; the build adds
  it.
- **explain:** 1 to 3 sentences that teach the idea, not a restatement of the
  answer.
- **tags:** 1 to 3 short lowercase topics. Never use "concept application".
- **pis:** the indicator code or codes the question tests.

**Arithmetic.**
- Any question with a calculation is tagged `"calculation"` and carries
  `check="<python expression>"` that evaluates to the number in the correct
  choice, or to a boolean that must be `True`.
- The gate evaluates it and compares against the correct choice, within 0.5%
  normally and 5% when the choice says "about" or "roughly".
- Verify every number with Python yourself.
- Make sure no distractor is **also** reachable by a reasonable method. For
  example, if the stem gives both a nominal and a real rate, the answer that uses
  the wrong one must be clearly wrong for the question as asked.

**Charts** (`Scripts/figures.py` has the exact schema).
- Types: `control`, `pareto`, `bar`, `histogram`, `line`, `breakEven`,
  `supplyDemand`, `table`.
- Add `figure=dict(type=..., title=..., summary=..., <fields>)` and
  `figure_check="<expression over the figure's fields that is True because the
  answer is right>"`, for example `"values[6] > ucl"` or
  `"counts[0] == max(counts)"`.
- The summary is what VoiceOver reads, so it must state the values the question
  needs, in at least 40 characters.
- Labels are at most 18 characters, with at most 16 points and at most 8
  categories.
- The stem says "the chart shown" or "the table shown".
- Scenario batches may carry up to 3 charts where a table is the natural way to
  give the numbers, such as a budget, a pay stub or a loan comparison.

**Copy rules** (the brief's §3; the gate enforces the word list).
- No em dashes and no curly quotes.
- None of: not just, additionally, crucial, delve, fostering, intricate,
  pivotal, showcase, tapestry, testament, underscore, vibrant, serves as,
  stands as, boasts, in order to, it is important to note.
- No "not just X, but Y" constructions.
- Plain language for a Grade 10 to 12 reader.

**Personal-finance accuracy traps. Read these twice.** This is the cluster where
a confident, dated or provincial fact is easiest to get wrong.
- **Never state a current contribution limit, tax bracket, tax rate, CPP or EI
  rate, or interest rate as a fact about the real world.** They change every
  year and the app cannot update itself.
  - Put the numbers in the stem as the situation's own ("Suppose Maya's marginal
    tax rate is 30%").
  - Or ask about how the rule works rather than its current value ("An unused
    TFSA contribution room carries forward", not "The 2026 TFSA limit is $X").
- **Canadian, never Ontario-only** (§2.5 and the brief's Ontario cleanup).
  - Cooling-off periods, rent deposits, probate fees, tenancy rules and consumer
    protection details vary by province. Phrase them as "a contract with a
    cooling-off period" or "where the law allows", or pick a different angle.
  - Use Canadian terms and products: TFSA, RRSP, RESP, FHSA, GIC, CPP, EI,
    chequing, the CRA, the Canada Student Grant. Use dollars.
  - Avoid US terms such as 401(k), Roth IRA, FICO-specific score cut-offs and
    Social Security.
- **Credit scores:** Canada's bureaus are Equifax and TransUnion. Describe the
  factors, never a specific scoring formula or cut-off.
- **The family definitions in `content_catalog.py` are the ground truth, but be
  more precise than them where a distractor would otherwise be defensible.**
  Example: a TFSA and an FHSA both give tax-free growth, so a question
  separating them must hinge on what actually differs (the deduction on
  contribution, the home-purchase purpose, the time limit).
- A scenario must make its concept identifiable from facts, not from a
  definition pasted into the stem.
- Vary what each scenario asks: which concept this shows, what the person should
  do next, which choice is an example, why a result happened. Where the family is
  numeric, include a short calculation.
- **Accuracy is the whole job.** Every correct answer must be unambiguously
  correct and every distractor unambiguously wrong for the stem as written. If
  you are unsure of a fact, choose a different angle rather than guessing.

**Don't repeat other clusters' general questions.** For each general batch,
skim the other clusters' batches on the same indicators, for example
`Scripts/bank/general_*_b05.py` for Quality Management, and do not repeat their
questions or angles.

**Originality.** Never copy or paraphrase items from DECA's released exams or
from MBA Research materials.

### 3.4 The loop, per batch

```bash
PYTHONDONTWRITEBYTECODE=1 python3 Scripts/build_bank.py --check Scripts/bank/<file>.py
```

Repeat until it prints `batch is clean`. `PYTHONDONTWRITEBYTECODE=1` matters:
`build_bank.py` imports batches, and a stale `__pycache__` copy can be checked
instead of your latest edit when a save keeps the file size and timestamp
second. Delete `Scripts/bank/__pycache__` if it ever appears, and never commit
it.

Before calling a batch done, **re-read every question as a student would
answer it** without looking at `correct`:
- Is exactly one choice right?
- Could a sharp student argue for a second one? If so, tighten the stem.

This self-check stands in for the blind solver, and the solver has found real
issues in every cluster, mostly stems that left a second choice arguable.

### 3.5 When all 29 are clean

```bash
rm -rf Scripts/bank/__pycache__
PYTHONDONTWRITEBYTECODE=1 python3 Scripts/build_bank.py --build
python3 Scripts/build_bank.py --progress            # expect 4500 of 4500
python3 Scripts/check_questions.py && python3 Scripts/check_roleplays.py && python3 Scripts/check_tips.py && python3 Scripts/check_cluster_quiz.py && python3 Scripts/check_themes.py
```

`--build` also rejects duplicate keys and duplicate stems across the whole
scenario bank. `check_questions.py` rejects stems that duplicate the older
bank. If either finds a duplicate, reword your question, never the older one.

**Commit** the 29 batch files and the two regenerated JSON files
(`Data/Generated/ScenarioQuestions.json`, `Data/Generated/QuestionFigures.json`)
as one commit: "Write the Personal Financial Literacy scenario bank: 750
questions". Put the difficulty split and chart count in the body, following
`git log -5` for the style, and end the message with a `Co-Authored-By` line
naming yourself.

## 4. Task B: retire the template questions (only after Task A is committed and `--progress` reads 4500 of 4500)

1. **Delete** `LCVI DECA Study App/Data/Generated/ExpandedQuestions.json`.
   - The target uses synchronized folders (§4), so deleting the file removes it
     from the bundle. **Never edit `project.pbxproj`.**
   - Keep `ExpandedRoleplays.json` and `ExpandedQuickThink.json`; they are
     still used.
2. **`Scripts/generate_expanded_content.py`**: stop it producing questions
   and keep roleplays and Quick Think.
   - Remove `make_questions()` and the question-only helpers it alone uses
     (`HOSPITALITY_QUESTION_GROUPS` and friends; grep before deleting anything).
   - Remove the question checks in `validate()` (the 12,000 / 2,000 counts).
   - Remove the `ExpandedQuestions.json` write in `main()`.
   - Update the module docstring.
   - **Keep `QUESTION_FAMILIES` in `content_catalog.py`**: `bank_plan.py` and the
     scenario batches depend on it.
   - Run the script afterwards. It must regenerate the roleplay and Quick Think
     JSON **byte-identical** (`git diff --stat` shows no change to those two
     files). If they change, you removed something they needed.
3. **`LCVI DECA Study App/Data/ExpandedContent.swift`**:
   - Drop the `ExpandedQuestions` load.
   - Load `ScenarioQuestions` with `required: true` (the default).
   - Rewrite the doc comment: the scenario bank is now the bundled bank, built by
     `Scripts/build_bank.py`.
   - Keep `QuestionFigures` optional as it is.
4. **`Scripts/check_questions.py`**:
   - It switches to complete mode by itself once `ExpandedQuestions.json` is
     gone, and must pass with **7,500 total, 1,250 per cluster**.
   - Then remove the transitional code: `EXPANDED`, `LEGACY_PER_CLUSTER`,
     `legacy_present` and the partial-bank allowance.
   - The comment near `WRITTEN_PER_CLUSTER` explains the transition; rewrite it
     to describe the final state.
5. **`LCVI DECA Study App/Services/QuestionBankService.swift`**:
   - Raise `seedVersion` from **9 to 10** and add a line to the comment above it
     saying why.
   - **Why this matters:** no 1.0 install ever had the template bank, since 1.0
     shipped 600 questions and 2.0 is unreleased. But the developer's own phone
     has run 2.0 builds, and the bump is what makes `refreshSampleContent()`
     delete the retired template rows there. Read that function: it deletes
     bundled sample rows no longer in the seed, unless bookmarked.
   - Leave the seeding logic itself alone.
6. **What's New**:
   - `LCVI DECA Study App/Data/WhatsNew.swift`: the first item says "15,000
     practice questions" and "grown from 600 to 2,500 questions in every
     cluster". Rewrite it for **7,500 questions, 1,250 per cluster**.
     - Say what is new about them in plain words: many are short real-world
       situations like the ones on the exam, some come with a chart to read, and
       there are now general business questions every exam tests.
     - Keep the roleplay and Quick Think sentence (600 and 1,200 are unchanged).
   - `LCVI DECA Study App/Components/WhatsNewOverlay.swift` line ~70 says
     "Glass now has 15,000 practice questions"; change it to 7,500.
   - **Do not raise `WhatsNew.version`**. It is 1 and 2.0 has not shipped, so
     every 1.0 upgrader still sees it once.
   - Follow the brief's §3 copy rules: plain words, no three-item lists, no "not
     just X, but Y".
7. **Code comments that state the bank size as a current fact** ("15,000
   questions", "every cluster track paid 2,500") in
   `Services/PracticeSessionService.swift`, `Services/MockExamService.swift`,
   `Services/QuestionBankService.swift`, `Views/Practice/PracticeView.swift`,
   `Views/Study/StudyView.swift`, `Views/Settings/QuestionBankManagerView.swift`
   and `Views/Settings/BulkImportView.swift`:
   - Update the numbers to 7,500 / 1,250 where the comment describes the present
     bank.
   - Leave a comment alone where the number is the reason a design choice was made
     and still reads correctly. If in doubt, say "the full bank".
   - Change comments only, no code.
8. **The "one wording per fact" logic** (`QuestionStub.factKey`, used in
   `PracticeSessionService` and `MockExamService`):
   - It was written for the template bank, where 25 questions shared one
     explanation.
   - **Leave it in place.** It keys on the explanation text, so on the new bank
     it only ever skips a true duplicate and costs nothing.
   - Check that no scenario-bank questions share an identical `explanation`, and
     list any pairs in your report.

**Build and verify** (§11; never run the simulator, per §3):

```bash
python3 Scripts/check_questions.py && python3 Scripts/check_roleplays.py && python3 Scripts/check_tips.py && python3 Scripts/check_cluster_quiz.py && python3 Scripts/check_themes.py
xcodebuild -project "LCVI DECA Study App.xcodeproj" -scheme "LCVI DECA Study App" -sdk iphonesimulator -destination 'platform=iOS Simulator,name=iPhone 18 Pro' -configuration Debug clean build 2>&1 | grep -E "error:|warning:|BUILD" | grep -viE "AppIntents|metadata extraction"
xcodebuild -project "LCVI DECA Study App.xcodeproj" -scheme "LCVI DECA Study App" -sdk iphonesimulator -destination 'platform=iOS Simulator,name=iPhone 18 Pro' -configuration Release clean build 2>&1 | grep -E "error:|warning:|BUILD" | grep -viE "AppIntents|metadata extraction"
```

Both builds must say `BUILD SUCCEEDED` with **zero** warnings. If the named
simulator does not exist, list destinations with `xcrun simctl list devices
available` and use any iPhone; building is all that is needed.

Also confirm the built app no longer contains the template file. Find the
`.app` under DerivedData and check `ExpandedQuestions.json` is absent and
`ScenarioQuestions.json` present.

**Commit**: "Retire the template questions: ship the 7,500-question bank".

## 5. Task C: update the brief

`CLAUDE.md` and `MASTER_PROMPT.md` are **identical copies**; edit one, copy it
over the other, and confirm `diff -q CLAUDE.md MASTER_PROMPT.md` prints
nothing.

- **§4, "Seed content"**:
  - Rewrite for the new totals: 7,500 questions, 1,250 per cluster. That is 500
    individually written in Swift under `Data/Questions/`, plus 750 in the
    scenario bank.
  - Describe the scenario bank: 500 scenario-kind questions per cluster (25 for
    each of the 20 catalogue families), and 250 general questions over the shared
    areas (EC, EI, CO, QM, PJ, KM, HR, OP, PD, IM; `SeedIndicators.shared`, home
    cluster `.businessManagement`).
  - Record the style mix (a third direct) and the difficulty mix (about 40 / 33
    / 27).
  - Charts are data (`Scripts/figures.py`, `Models/QuestionFigure.swift`,
    `Components/QuestionFigureView.swift`, `Data/Generated/QuestionFigures.json`).
  - `seedVersion` is 10, and `ExpandedQuestions.json` is gone.
  - Roleplays (600) and Quick Think (1,200) are unchanged.
- **§6, the What's New paragraph**: update the counts it lists.
- **§9a** ("Four of the five counts in the delivered copy are now wrong"): change
  15,000 to 7,500.
- **§13**:
  - In "Not done", the App Store Connect counts become 7,500 questions.
  - The "Content that needs catalogue work" bullet about the 12,000 generated
    questions is resolved. Replace it with one line saying the template bank was
    replaced by the scenario bank, and keep the two other issues in that bullet:
    the 65 stem-completion questions, and pfl-274's Ontario estate tax rationale.
    Those were not part of this work.
- **§11**: add a short subsection on `Scripts/build_bank.py`:
  - `--check`, `--targets`, `--build` and `--progress`.
  - `bank_plan.py`.
  - The style field and its 25–50% direct rule.
  - The duplicate-stem check against the older bank.
  - The writer, blind-solver and fix process.
  - The `PYTHONDONTWRITEBYTECODE` trap.
- Keep the brief's own voice: plain, specific, numbers rather than adjectives.

**Commit**: "Record the 7,500-question bank in the brief".

## 6. What not to do

- Do not edit any finished cluster's batch files. If a duplicate stem forces a
  change, change your new question.
- Do not edit `Data/Questions/*.swift` (the 3,000 older questions) or their
  generated `*Extra.swift` files.
- Do not touch Core Data, `project.pbxproj`, entitlements, the widget, or
  anything under `Views/` other than the comment edits in Task B.7.
- Do not run the iOS Simulator, and do not take screenshots.
- Do not push, tag, rebase, amend, or switch branches.
- Do not raise `WhatsNew.version` or the privacy policy version.

## 7. Your report

When finished, write `CODEX_REPORT.md` at the repo root. **Do not commit it**;
Claude reads it and deletes it. Include:

- The commit hashes you made, one line each.
- For PFL, the difficulty split, the style split, the chart count, and the whole
  bank's length-rank figures from `check_questions.py`.
- **Every question you were not fully sure of**, by key, with one line on the
  doubt. Be generous here; Claude's blind solver will look hardest at these.
- Any fact you chose to phrase around because it varies by province or by year.
- Any explanation texts shared by more than one scenario-bank question (Task B.8).
- The full output of the five validators and the last line of both builds.
- Anything in this handoff that turned out to be wrong or unclear.
