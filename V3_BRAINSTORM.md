# Glass v3 — feature brainstorm

Ideas for 3.0, kept apart from `CLAUDE.md` on purpose. The brief records what was decided and
built. This file holds what might be. When an idea is chosen, it moves to `CLAUDE.md` §14 with
its decisions, and its entry here is marked **Moved** rather than deleted.

Every idea still has to fit `CLAUDE.md` §2: no account, no remote API, no system-drawn controls,
iOS 16.4 on an iPhone 8, and no claim that anything is official DECA material.

| # | Idea | Status |
|---|---|---|
| 1 | Built-in scientific calculator | **Moved** to `CLAUDE.md` §14: built |
| 2 | Concept pages, linked from keywords in questions, with diagrams where needed | **Moved** to `CLAUDE.md` §14: built |
| 3 | Concept feed: swipe through concepts one screen at a time | **Moved** to `CLAUDE.md` §14: built |
| 4 | Competition date, with a countdown | **Moved** to `CLAUDE.md` §16: built |
| 5 | Save a cluster exam in progress | **Moved** to `CLAUDE.md` §16: built |
| 6 | Protect new streaks | **Moved** to `CLAUDE.md` §16: built |
| 7 | Retry missed questions from the session summary | **Moved** to `CLAUDE.md` §16: built |
| 8 | Practise roleplays out loud | **Moved** to `CLAUDE.md` §16: built |
| 9 | Same exam as a friend, by code | **Moved** to `CLAUDE.md` §16: built |
| 10 | Leaderboard, including one that resets weekly | Not recommended; try a weekly race against yourself, then 9 |
| 11 | Help with written events | **Moved** to `CLAUDE.md` §16: built |
| 12 | Mark an answer as a guess | **Moved** to `CLAUDE.md` §16: built |
| 13 | Formula sheet and drill | **Moved** to `CLAUDE.md` §16: built |
| 14 | Exam pacing | **Moved** to `CLAUDE.md` §16: built |
| 15 | Listen to concepts | **Moved** to `CLAUDE.md` §16: built |

---

## 1. Built-in scientific calculator

**Confirmed:** DECA Ontario allows calculators on cluster exams, **scientific ones only**. So
Glass's calculator is a scientific one. Practice should match the calculator the student brings
to the exam room, and a scientific calculator covers what the bank asks for, such as compound
interest (1.05¹⁰).

**The problem.** About **940 questions are tagged `calculation`** (587 in the scenario bank and
about 350 in the Swift files). On a phone, a student working one out has to leave Glass for the
system Calculator and come back. That costs their place, and in a timed cluster exam it costs time.

**The shape.** A calculator panel that slides up from the bottom and keeps the question on screen
above it. The stem and any chart have to stay readable while the student types.

**What it should do.** Behave like a standard school scientific calculator, not a financial or
graphing one:

- Order of operations and parentheses, entered as a full expression. The display shows the whole
  line as typed (`1500 × (1 + 0.04)^3`), so the student can check it before pressing =, the way
  modern scientific calculators do.
- Basic keys: digits, the four operations, =, %, ±, backspace and clear.
- Scientific keys: x², √, xʸ, 1/x, parentheses, and memory (M+, M−, MR, MC). Log, ln and eˣ are
  cheap to add and match the real device, but the bank rarely needs them.
- A short history of recent lines, so a two-step answer can be checked.
- `Decimal` arithmetic rather than `Double`, so 0.1 + 0.2 shows 0.3. Most of these questions are
  about money, and 0.30000000000000004 looks like a bug in the question.
- One documented behaviour for %, since calculators disagree on what it does.

**Fitting the keys on an iPhone 8.** A full scientific keypad is about 35 keys, and the question
must stay visible. Two options:

- **Two layers:** a basic keypad, and a `2nd`/`Sci` key that swaps in the scientific row. This is
  the smallest layout and is how phone calculators handle it.
- **One extra row** of the five most-used scientific keys (`(` `)` `x²` `√` `xʸ`) above a basic
  keypad, with the rest behind a layer. The keys the bank actually uses would then never be hidden.

The second is likely better. Choose by measuring how much of the stem stays visible on a 667pt
screen with each layout.

**Where it opens.**
- **Practice sessions:** a key in the session header, on every question. Showing it only on
  `calculation` questions would tell the student which questions need maths.
- **Cluster exams:** yes, because the real exam allows one.
- A standalone entry is not needed. The system Calculator already covers that.

**Design notes.**
- The keypad is custom by definition, so it follows §5's control rules and `PressableButtonStyle`.
  Key haptics follow `HapticStrength`. Keys make no sound.
- History and memory last for the session and are not saved. No Core Data change.
- VoiceOver reads the expression and result after each key.
- At accessibility text sizes, use larger key labels behind `isAccessibilitySize` and let the panel
  scroll, rather than letting the keypad push the question off the screen.
- **Never link the result to the answer choices.** Highlighting the choice that matches the
  display would mark the question for the student.
- A formula concept page (see 2) could offer "Open calculator" with the formula ready to fill in.

**Size.** Medium. The expression parser and the keypad layout are most of the work. It needs no
new content and no schema change.

---

## 2. Concept pages, linked from keywords in questions

**Decided shape:** pages are for **concepts**, not for performance indicators. Each page is a short,
very simple explanation of one idea, such as "markup", "break-even point" or "active listening".
Students reach them by **tapping a keyword in a question**.

**The problem.** Glass tests well and teaches only through rationales. A student who meets a term
they don't know has no way to find out what it means without leaving the question.

**What a page holds.** It should be readable in under a minute, at about 60–120 words:

- The term, and a one-sentence definition.
- Two to four sentences explaining it plainly.
- One small example, written for the page and not taken from the bank, so a page never gives away
  a question the student has not reached yet.
- The formula, where there is one, with "Open calculator" (see 1).
- **A diagram, only where it explains better than words** (see below).
- Related concepts as tappable chips.

**No "Practise this" button, by decision.** It would make the page a launch point for a session,
with its own options and its own way back, and the page stops being a quick thing to read and
close. A page explains. Practice stays where it already is.

**Diagrams, where a concept needs one.** Some concepts are a picture before they are a sentence:
break-even, supply and demand, the product life cycle, the BCG matrix. Most are not, and a page
with nothing to draw has no diagram rather than a decorative one.

- **Reuse the question-figure system.** Charts in the bank are already data rather than images
  (`Models/QuestionFigure.swift`, `Components/QuestionFigureView.swift`, `Scripts/figures.py`),
  drawn natively in the app's palette. That means they follow light and dark mode and the
  student's theme, stay sharp at any size, and cost almost nothing in bundle size. It already has
  eight kinds: control, pareto, bar, histogram, line, break-even, supply and demand, and table.
- **Concept pages need a few kinds it doesn't have yet.** Likely candidates: a 2×2 matrix (BCG,
  SWOT, Eisenhower), a curve with labelled stages (product life cycle), a pyramid (Maslow), a cycle
  or flow of labelled steps (the selling process, the marketing mix as four parts), and a simple
  labelled timeline. Each new kind is drawn once and reused by every concept that needs it.
- **Concept diagrams teach, so they are annotated.** Question figures are bare on purpose, since
  the student has to read them. A concept diagram should label the thing being explained: the
  break-even point named where the lines cross, the profit and loss regions shaded.
- **No raster images** unless something truly cannot be drawn. A PNG cannot follow the theme or
  dark mode, and §5a's vector `CardArt` replaced generated images for exactly that reason.
- Every diagram needs a VoiceOver description that says what it shows, not just "Diagram".
- The diagram must fit the half-height sheet without pushing the explanation off screen. The
  validator should check each diagram kind's drawn height.
- `check_concepts.py` checks each diagram's data the way `figures.py` does for questions: labels
  present and values that add up. A break-even diagram's crossing point must equal the break-even
  figure in the text.

**How keyword links work.**
- Linked words in the question stem are styled as links (accent colour with an underline).
  Tapping one opens the concept as a half-height sheet over the question, so the student keeps
  their place. `presentationDetents` is iOS 16, and sheets stay native under §5.
- SwiftUI `Text` takes an `AttributedString` with `.link` attributes and an `OpenURLAction` in the
  environment, all iOS 15. A link like `decastudy://concept/markup` opens the sheet. VoiceOver
  already lists `Text` links in its Links rotor.
- **Links are worked out when the content is built, not on the phone.** A script matches concept
  names and their alternate forms against every stem and writes the ranges to a JSON file. That
  lets a person review the matches, and stops "margin" in "the margin of the page" from linking
  to profit margin. The phone only reads the ranges.
- After answering, links can also appear in the rationales, which is where a student most often
  meets a term they didn't know.

**The answer-leak rule. This is the one part that must be right.** If a question asks "What is a
cash cow?" and "cash cow" links to a page defining it, the link gives the answer away. So:

- Link words in the **stem only**, never in the answer choices, before answering.
- **Don't link a concept before answering if the question tests it.** One way: treat a concept as
  tested when its name or an alternate form appears in the correct choice or the rationale, and
  hold its link until the question is answered.
- The content validator fails any question with a concept linked before answering that is also in
  its correct choice. That turns the rule into a check that blocks a bad build, not a habit.
- **Cluster exams have no keyword links** while the exam runs, because the real exam has no
  glossary. They come back on the review screen.

**Content.**
- The bank already names its topics: the scenario bank carries **1,367 distinct tags**, led by
  calculation, feedback, teamwork, emotional intelligence, communication, conflict, inflation and
  pricing. Merging duplicates and dropping tags that are not concepts (`calculation` itself) gives
  a first concept list, likely a few hundred concepts.
- Read-only bundled JSON, loaded straight from the bundle like the widget facts. No Core Data rows,
  no `seedVersion` bump, no migration.
- Authored in batches under `Scripts/` with its own validator, `check_concepts.py`. It checks:
  - IDs are unique and alternate forms don't collide between concepts.
  - Every concept is linked from at least a few questions. An unlinked concept is unreachable
    except through the feed.
  - Length stays in its window, every formula has a worked check run by an interpreter (§8.47),
    and no Ontario-only content creeps back in (§6).
  - The answer-leak rule above holds.
- Each concept lists its performance indicators. Nothing uses them yet, but they cost nothing to
  record and make the concepts searchable by indicator later.
- Pages carry the sample-material disclaimer (§2.5). They are original study notes, not DECA
  material.
- Optional: "Explain another way" through the existing AI funnel. Pages must make sense without AI
  (§2.3).

**Other entry points:** Progress's weakest areas, the Library, and a roleplay's brief.

**Size.** Large, mostly content and the linking script. It could ship in stages, starting with the
concepts behind the most questions, or with the formula concepts alongside the calculator.

---

## 3. Concept feed

**Decided shape:** a full-screen feed of concepts, one per screen, moved through by swiping
vertically, like TikTok. It uses the same concept content as 2, laid out as a card that fills the
screen.

**Why it works here.** A concept card is short enough to read in the time it takes to decide to
swipe. It suits the moments a student opens Glass without time for a ten-question session: on a
bus, or between classes.

**What a card holds:** the term large, the definition, the plain explanation and the example, plus
the concept's diagram when it has one. A full-screen card has more room for a diagram than the
sheet does. One action at the edge of the screen: **Save** (keep it for later). There is no
"Practise this", for the same reason as the pages (see 2).

**What the feed shows, and in what order.**
- A student's own **weak concepts** first, taken from the questions they have missed and those
  questions' concept links.
- Then concepts they haven't seen, in their cluster or track (§4: selection reads
  `settings.selectionCluster`, so a combined-exam student gets all six).
- Then concepts due to come back. A light version of the existing spaced-repetition idea works
  here: a "Show me again" marks a concept to return sooner.
- **Every few cards, a quick check:** one real question from the bank that uses a concept just
  shown. Its correct answer comes from the bank (§2.4). This is what keeps the feed studying rather
  than scrolling.
- Filters: cluster, saved concepts only.

**It must end.** Glass is meant to feel calm and adult, and an endless feed is the opposite of
that. A feed runs in sets, say 15 cards, and stops on a short summary: how many concepts were seen,
how many quick checks were right, and a button to go again. Going again is one tap, but the stop is
there.

**Technical notes.**
- iOS 16 has no paging `ScrollView` (`scrollTargetBehavior(.paging)` is iOS 17). Options: a
  `TabView` with `.page` style rotated 90°, a known workaround with accessibility quirks, or a
  custom vertical pager built on `DragGesture` with springs from `Motion`. The custom pager fits
  §5 and gives full control of the snap. Settle it by trying both.
- Reduce Motion: cards cross-fade instead of sliding.
- VoiceOver: each card is one element with "Next concept" and "Previous concept" custom actions,
  because a swipe means something else under VoiceOver.
- Seen, saved and "show me again" concept IDs need per-student state. A set in `UserSettings`
  avoids a model change. A Core Data entity is cleaner for spaced timing, but it is a migration,
  and the upgrade path has never been tested on a device.

**Naming.** In the app, plain words such as "Concepts" or "Learn concepts" (§3). "TikTok" is a
description for this file only.

**Where it lives.**
- A card on Study's grid. The grid is eight cards because an odd count leaves a gap, so this either
  replaces a card or the grid goes to ten.
- Concept pages could offer "Keep going" into the feed, starting from that concept.

**Open questions.**
- Does a finished feed set count toward the daily goal, or earn coins? Coins per card are easy to
  farm by swiping without reading, so if anything pays, it should be the quick checks.
- Is the set length fixed, or a setting?

**Size.** Medium, once the concept content from 2 exists. The pager and the ordering are the work.

---

## Retention and experience ideas (30 December 2026)

Suggested after reading the code, and built on `deep-blue` except the leaderboard. Glass already has 36 achievements,
coins and a Shop, so these give students a reason to come back and protect their work rather than
adding more rewards.

## 4. Competition date

**Moved** to `CLAUDE.md` §16: built.

**The problem.** Glass never asks when the student competes, so every day looks the same.

**The shape.** Ask in onboarding and in Settings, with "I don't know yet" as a real answer. Study
shows "23 days to regionals". In the last two weeks it suggests a cluster exam or Exam Cram.

- The daily reminder can carry the countdown. Reminders are already one dated request per day
  (`NotificationService`), so the number is right on the day it arrives. The date has to be part of
  the `plan` string there, or changing it will not reschedule anything.
- Ask again after the date passes: did you advance, and when is the next one?
- The student enters the date. Glass does not ship a list of official dates that can go out of date.

## 5. Save a cluster exam in progress

**Moved** to `CLAUDE.md` §16: built.

**The problem.** `MockExamRunner` keeps the exam in memory only. If iOS closes Glass at question 80
of 100, every answer is lost. Leaving on purpose discards them too.

**The shape.** Save after each answer and offer "Resume exam" on the cluster exam screen.

- Save the question ids in order, each question's choice order, the answers, the flags and the time
  left. The choice order matters: answers are stored against the shuffled slots (§8.37).
- A small file is enough, so there is no Core Data change.
- **Open question:** does the clock keep running while Glass is closed? The real exam's would.

## 6. Protect new streaks

**Moved** to `CLAUDE.md` §16: built.

**The problem.** The first freeze is earned at day 10, so a new student who misses day 3 goes back to
zero. The number of freezes held only appears in the celebration when one is earned.

**The shape.** Start everyone with one freeze, and show how many are held beside the streak. Decide
what existing students get when they update.

## 7. Retry missed questions from the session summary

**Moved** to `CLAUDE.md` §16: built.

**The problem.** After a session with mistakes, the summary's main button opens the Mistake Notebook,
which is another screen to work through.

**The shape.** The button becomes "Try the 3 you missed" and starts that session straight away. This
is the student's own choice, so it skips the 15-minute rest (§4). Decide whether a correct answer
seconds after reading the explanation should count as fully as one the next day. It probably should not.

## 8. Practise roleplays out loud

**Moved** to `CLAUDE.md` §16: built.

**The problem.** Roleplay practice is typed notes and a timer. The real event is spoken.

**The shape.** The student records themselves, plays it back, and scores it against the rubric.

- Recordings stay on the phone and can be deleted. They need a storage limit.
- It needs microphone permission and a privacy notice update, which asks every student to accept
  the notice again.
- Playback and self-scoring come first. Transcription is a separate decision.

## 9. Same exam as a friend, by code

**Moved** to `CLAUDE.md` §16: built.

**The shape.** A short code builds the same exam on two phones, so friends or a chapter can sit it and
compare scores. No account and no server.

- `SplitMix64` in `ChoiceOrder.swift` already gives a repeatable shuffle. `buildExam` would need to
  use it, because it currently calls the system's random `shuffled()`.
- The code has to carry the question bank version, and refuse to run if the two phones differ.
  Questions a student added or edited have to be left out.
- Scores are shared by the students themselves, for example as an image.

## 10. Leaderboard: not recommended

- **It breaks a written promise.** A global board needs a server and some form of identity. §2.1
  rules both out, and §9a told App Review that the model download is the only outbound request. Game
  Center avoids running a server but still needs an Apple sign-in and sends scores off the phone.
- **It rewards the wrong thing.** Ranking by questions answered or coins rewards tapping quickly.
  `GLASSUNLOCK` also hands out coins, so a coin ranking would mean nothing.
- **It suits the students who need it least.** The top few enjoy it. A beginner sees a rank they
  cannot reach, which goes against §6a's rule about never being harsh with the student.
- **It needs a crowd.** With few students in a cluster, the board looks empty.

**A weekly reset helps with one of these.** Nobody stays unreachable, and Monday gives everyone a
reason to come back. The other three stay. Game Center supports boards that reset on a schedule, so
it is the route to check first if this is ever built.

**Do this first: a weekly race against yourself.** "Last week 64 questions, this week 41, two days
left." It resets every Monday, works offline and with one student, and reads `CDDailyProgress`,
which every install already has. It should count days studied or correct answers, not taps.

Number 9 gives friendly competition with other people. If a board is still wanted after both, the
version to try is opt-in, among one chapter, and reset every week.

## 11. Help with written events

**Moved** to `CLAUDE.md` §16: built.

**The problem.** 22 of the 49 events have a written part and a presentation at provincials. The only
place Glass uses that fact is a line in `EventPicker`. For 19 of the 22, Study also hides Roleplay and
Quick Think (PSE, FCE and HTPS keep them), so those students mostly get exam practice.

**The shape.** For each type of project:

- an outline and a checklist
- a presentation timer
- practice judge questions, such as "How did you choose this target market?"

**Before building:** ask the chapter how many members are in these events. Check every outline against
this season's guidelines. It is original study material and carries the sample disclaimer (§2.5).

**Size.** Large, and mostly content.

## 12. Mark an answer as a guess

**Moved** to `CLAUDE.md` §16: built.

**The problem.** A lucky guess counts as learned. `SpacedRepetitionService` puts any first correct
answer a day away, whether or not the student knew it.

**The shape.** An optional "I guessed" mark on a practice answer. A correct guess comes back sooner, and
the summary says "8 right, 3 of them guesses".

- It must stay optional and take one tap, or it slows every question down.
- **Open questions:** does a correct guess still count fully toward mastery and coins? Is the mark
  stored, which is a Core Data change, or only used to set the next review date?

## 13. Formula sheet and drill

**Moved** to `CLAUDE.md` §16: built.

**The problem.** 64 of the 150 concept pages have a formula, but no screen lists them together.

**The shape.** A Formulas page in the Library, grouped by area, where each formula opens its concept
page. A short drill asks "Which formula gives you break-even?".

- The formulas are already in `Concepts.json`, so the page needs no new content.
- The drill's wrong options can be other formulas from the same area. Check that none of them is also
  a correct way to write the answer.
- Practice and the Library only. Cluster exams get no formula sheet, as they get no concept links.

## 14. Exam pacing

**Moved** to `CLAUDE.md` §16: built.

**The problem.** The exam review shows total time only. A full exam is 100 questions in 70 minutes, or
42 seconds each, and a student cannot see where the time went.

**The shape.** The review says "You spent 3 minutes on question 14 and rushed the last 20".

- `MockExamRunner` has to add up time per question across visits, since students go back to flagged ones.
- Build it with 5, because both change what the exam keeps while it runs.
- Decide whether exam history needs it. Showing it only right after the exam avoids a Core Data change.

## 15. Listen to concepts

**Moved** to `CLAUDE.md` §16: built.

**The shape.** Play concept pages out loud, for the bus or a walk, using the iPhone's built-in voice
(`AVSpeechSynthesizer`). It works offline and needs no recordings.

- Formulas and symbols need spoken versions. Diagrams can use the VoiceOver summaries they already have.
- Playing with the screen locked needs the background audio mode and a different audio session from the
  `.ambient` one `SoundEffects` uses.

## Smaller fixes

**Moved** to `CLAUDE.md` §16: both built.

- **Review count:** `sr.dueCount()` counts every cluster, but the session it starts prefers the
  current one. After switching clusters, "20 due" and the session do not match.
- **App Store rating:** Glass never asks for one. Ask after a 7-day streak or a personal best on an
  exam, and never after a bad result.

**Measuring any of this:** note retention in App Store Connect before shipping. It covers only
students who share analytics with developers, and needs no tracking in Glass.

---

## Parking lot

Ideas noted but not yet written up go here.
