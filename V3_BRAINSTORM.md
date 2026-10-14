# Glass v3 — feature brainstorm

Ideas for 3.0, kept apart from `CLAUDE.md` on purpose. The brief records what was decided and
built. This file holds what might be. When an idea is chosen, it moves to `CLAUDE.md` §14 with
its decisions, and its entry here is marked **Moved** rather than deleted.

Every idea still has to fit `CLAUDE.md` §2: no account, no remote API, no system-drawn controls,
iOS 16.4 on an iPhone 8, and no claim that anything is official DECA material.

| # | Idea | Status |
|---|---|---|
| 1 | Built-in calculator | Idea |
| 2 | Study pages | Idea |

---

## 1. Built-in calculator

**The problem.** About **940 questions are tagged `calculation`** (587 in the scenario bank and
about 350 in the Swift files). On a phone, a student working one out has to leave Glass for the
system Calculator and come back. That costs their place and, in a timed cluster exam, their time.

**The shape.** A calculator panel that opens from the question screen and leaves the question on
screen above it. The question and any chart have to stay readable while the student types, so it
is a bottom panel, not a full-screen cover. On an iPhone 8 that leaves about 300pt for the stem
above a keypad of about 320pt.

**What it should do.** Behave like the basic calculator a student brings on exam day, not like a
financial one. Practice should build the habits they use in the exam room. That means:

- Four functions, %, ±, backspace, and memory keys (M+, M−, MR, MC).
- A short tape of the last few lines, so a two-step answer can be checked.
- `Decimal` arithmetic rather than `Double`, so 0.1 + 0.2 shows 0.3. Most of these questions are
  about money, and a stray 0.30000000000000004 looks like a bug in the question.
- One defined behaviour for the % key. Calculators disagree on what 100 + 10% gives (110 on most
  basic models, 10 on some). Pick the common basic-calculator behaviour and write it down.

**Where it opens.**
- Practice sessions: a key in the session header, on every question. Showing it only on
  `calculation` questions would tell the student which questions need maths, which is a hint.
- Cluster exams: only if the real exam allows a calculator (see open questions). The mock exam
  should follow the real rules.
- A standalone entry is not needed. The system Calculator already covers that.

**Design notes.**
- The keypad is custom by definition, so it follows §5's control rules and `PressableButtonStyle`.
  Key haptics follow `HapticStrength`. Keys make no sound.
- The tape and memory last for the session and are not saved. No Core Data change.
- VoiceOver reads the display after each key, and a rotor or swipe reads the tape.
- At accessibility text sizes the keypad cannot grow with the text without hiding the question.
  Use larger key labels behind `isAccessibilitySize` and let the panel scroll.
- **Never link the result to the answer choices.** Highlighting the choice that matches the
  display would mark the question for the student.

**Open questions.**
- Does DECA Ontario allow a calculator on cluster exams, and what kind? This needs an advisor's
  answer, like the catalogue questions in `CLAUDE.md` §9 item 4.
- Should the panel remember its open or closed state across questions in a session?
- Should a formula sheet (see 2) be reachable from the calculator panel?

**Size.** Small to medium. It is one component and two entry points, and needs no new content and
no schema change.

---

## 2. Study pages

**The problem.** Glass tests well and teaches only through rationales. A student who keeps missing
an indicator gets more questions on it, but nothing to read first. Progress names the weak
indicator, and then the only thing to do about it is practise it.

**The shape.** One short reading page per performance indicator. Every question already carries
its indicator codes, so every page can be reached from the work that showed it was needed:

- After a wrong answer, a "Read about this" link under the rationale.
- From each row of Progress's weakest indicators, beside the practise action.
- From the Library, as a browsable list by cluster and instructional area.
- From a roleplay's indicator list.

**What a page holds.** It should be short enough to read in about two minutes:

- What the indicator means, in plain words.
- One worked example, written for the page and not taken from the bank, so reading a page never
  gives away a question the student has not reached yet.
- The formula, where there is one, with a link that opens the calculator (see 1).
- Common mistakes. The bank's per-option rationales already name the specific errors students
  make on each indicator, so these can be drafted from the bank's own wrong-answer reasoning.
- Related indicators.
- A practise button that starts a session on this indicator, which `PerformanceIndicatorBar`
  already does.

**A formula sheet** could be a special page that collects every formula in one place (markup,
margin, break-even, ROI, simple and compound interest). It would join the two features together.

**How it would be built.**
- Read-only bundled JSON, loaded straight from the bundle the way the widget facts are. No
  Core Data rows, so no `seedVersion` bump and no migration.
- Authored in batches under `Scripts/` with its own validator (`check_pages.py`), the way the
  question bank is. The validator checks that every code exists in `SeedIndicators.swift`
  (`CLAUDE.md` §8.48), every page has each section, lengths sit in a set window, and every formula
  has a worked check run by an interpreter (§8.47).
- "Read" marks and page bookmarks are new state for each student. A set of IDs in `UserSettings`
  avoids a model change. A Core Data entity would mean a lightweight migration, and the upgrade
  path has never been tested on a device.
- Every page carries the sample-material disclaimer (§2.5). These are original study notes, not
  DECA material.
- Optional: "Explain this another way" through the existing AI funnel. Pages must stand on their
  own without AI (§2.3).

**Count the indicators before planning the work.** The brief says 113 performance indicators, but
`SeedIndicators.swift` holds **159** distinct codes. One of those figures is out of date, and the
real one sets the size of this job.

**Size.** Large, because it is mostly content. At about 250 words a page, 159 pages is around
40,000 words. It could ship in stages: first the indicators with the most questions, or the
`calculation` indicators together with the formula sheet.

**Open questions.**
- Pages per indicator, or per instructional area (FI, MK, EC…) with indicators as sections? Per
  indicator matches how questions are tagged. Per area is fewer pages and reads better.
- Should Library search come back once there are pages to search? It was removed in the 2.0 audit
  because it threw away what was typed, not because search was unwanted.
- Should a page count toward the daily goal, or earn coins? Coins for reading are easy to farm by
  scrolling, which is a reason not to.

---

## Parking lot

Ideas noted but not yet written up go here.
