# Glass — Master Prompt / Project Brief

> Paste this at the start of a new chat, or reference it with `@MASTER_PROMPT.md`.
> `CLAUDE.md` is a copy of this file and loads automatically in Claude Code.
>
> It exists because chat compaction loses the non-obvious details — the constraints,
> the decisions already made, and the bugs already paid for. Read it before touching code.

---

## 0. How to use this document

You are continuing work on a **shipped, working iOS app that has been submitted to the App
Store.** This is not a greenfield project and not a mockup. Everything described below is
already built, builds clean in Debug and Release with zero warnings, and runs. Version 1.0
build 1 is delivered and in review.

Before proposing anything, assume the current design is deliberate. Most of it is the result of a
specific request or a specific bug. If something looks wrong, check §8 first — it may already have
been tried and rejected.

**The current design is Deep blue, on branch `deep-blue`: read §15 first.** It replaced the look and
the layout of every screen, so §5, §5a, §6 and §6a describe earlier designs wherever they differ
from §15. Their rules about marking, contrast, coins and copy still hold. **§16 is what was built on
it since, §17 is the redrawn cards, coins and concepts, §18 is motion, §19 is the judge's questions, the exam areas,
the plan and speaking feedback, §20 is how the AI answers quickly, §21 is how its answers are laid out, §22 is what the
downloaded coach is and is not asked to do, §23 is the sounds, and §24 is the round and its dates.**

**Start here for v3:** §14, and the feature brainstorm in `V3_BRAINSTORM.md`.

**Then:** §9 is the punch list — now a v1.1 list, since submission has happened. §9a is
what was actually claimed to App Review, and some of it constrains the code.

**First three commands of any session**, before proposing anything:

```bash
git status --short && git log --oneline -8
python3 Scripts/check_questions.py && python3 Scripts/check_roleplays.py && python3 Scripts/check_tips.py && python3 Scripts/check_cluster_quiz.py && python3 Scripts/check_themes.py && python3 Scripts/build_concepts.py --verify
xcodebuild -project "LCVI DECA Study App.xcodeproj" -scheme "LCVI DECA Study App" -sdk iphonesimulator -destination 'platform=iOS Simulator,name=iPhone 18 Pro' -configuration Debug clean build 2>&1 | grep -E "error:|warning:|BUILD" | grep -viE "AppIntents|metadata extraction"
```

Branches may be ahead of their remotes; §10 has the inventory and what each branch is for.

---

## 1. What the app is

**Glass** — an offline-first DECA Ontario study app for high-school students.

- Swift + SwiftUI, **iOS 16.4** deployment target. It was 16.0; llama.cpp's XCFramework is
  built for 16.4 and binds at launch, so a 16.0 target would have failed to start on 16.0–16.3.
  The iPhone 8 requirement survives — that device runs iOS 16.7.
- **iPhone only, closed at two levels.** Nothing in the design system is iPad-adapted — every
  screen is hand-tuned iPhone geometry (the `DayArc` well, the tab bar's 10pt home-indicator
  clearance, the Area Inktrap ladder), with no size-class handling and no width cap, so any larger
  canvas is a stretched layout rather than an adapted one.
  1. `TARGETED_DEVICE_FAMILY = 1` on **both** the app and widget targets. This is what stops the
     App Store listing it as "Works on iPad".
  2. On the app target only (extensions inherit destinations from their container):
     `SUPPORTED_PLATFORMS = "iphoneos iphonesimulator"`, `SUPPORTS_MACCATALYST = NO`,
     `SUPPORTS_MAC_DESIGNED_FOR_IPHONE_IPAD = NO`, `SUPPORTS_XR_DESIGNED_FOR_IPHONE_IPAD = NO`.

  **These are separate settings and the first does not imply the second** — device family alone
  still leaves Mac Catalyst, "Designed for iPad" on Apple silicon, and the visionOS
  compatibility destination on the table. No watchOS target exists at all.
  The built app's `Info.plist` is the source of truth — `UIDeviceFamily` should read `[1]` in
  both the app and `DECAStudyWidget.appex`:
  `/usr/libexec/PlistBuddy -c "Print :UIDeviceFamily" <path>/Info.plist`.
- **Today · Concepts · You** on the `deep-blue` branch (§15). It was four panes, Study · Progress ·
  Shop · Settings, and Shop and Settings are now pushed from You
- Feel: premium, calm, adult. Explicitly **not** a children's quiz game. Strong motion, haptics,
  full light/dark, full accessibility.
- Bundle ID `com.shailpatel.LCVI-DECA-Study-NewApp`, app group
  `group.com.shailpatel.LCVI-DECA-Study-NewApp` (renamed from `…-App` during App Store Connect
  setup — entitlements, code constants and the developer portal must all agree on this exact
  string), `PRODUCT_NAME = Glass`, Swift 5.0. 1.0 (build 1) and 2.0 (build 2) were the store releases;
  the project is now **3.0 build 3**, in development on branch `v3` (§14).
- The Xcode project folder is still named "LCVI DECA Study App" — only the product was renamed.

**Repositories**
- `https://github.com/Iam-invisible/Glass-DECA-App` — main development repo
- `https://github.com/Iam-invisible/Glass-DECA-versions` — version archive, one branch per
  milestone, `main` is a README index

---

## 2. Non-negotiable constraints

1. **No sign-in. No account. No remote APIs. No personal data collection. No internet
   requirement.** All data lives locally. The single exception is the optional local-model
   download (§7), which is opt-in and Wi-Fi-only.
2. **Core Data, not SwiftData** — SwiftData needs iOS 17; this app supports iOS 16 / iPhone 8.
3. **Apple Foundation Models is strictly optional.** Availability-checked, never breaks the app
   when unavailable. Every feature degrades to a working offline path.
4. **The AI must never decide the official correct answer.** Correct answers always come from the
   local question bank. AI is used only for explanation, coaching and feedback.
5. **Never claim the sample questions are official DECA Ontario questions.** They are original
   practice items and must be labelled as sample practice questions. The same applies to the event
   catalogue (§6). `SeedQuestions.swift` carries this disclaimer in its header — keep it there.
6. **Never use system-drawn controls.** iOS 16 and iOS 26 draw them differently. See §5.

---

## 3. How the user wants you to work

- **Do not run, screenshot, or record the iOS Simulator.** The user checks the app on their own
  phone. Simulator sessions burn their usage limit. Verify with `xcodebuild` only.
- **Grep for `warning:` as well as `error:`,** and use `clean build` — incremental builds do not
  re-emit warnings for untouched files. The target sets
  `SWIFT_DEFAULT_ACTOR_ISOLATION = MainActor`, so concurrency warnings appear easily and are
  errors under Swift 6.
- **Just implement it.** Don't ask for confirmation on ordinary design/implementation calls.
- **Tell them when their idea would make things worse, and bring numbers.** Precedent: they asked
  to replace every SF Symbol with icons from reicon.dev; measurement showed that set mixes three
  construction styles (59% fill-24, 35% stroke-24, 4% stroke-18), so the tab bar would have been
  three filled icons and three outlines. Reported with the numbers, and they replied "keep the SF
  symbols its okay."
- **Commit at every good stopping point** and say what was verified and what wasn't. The user
  relies on tags to roll back — see §10.
- The user cannot see your reasoning. Report outcomes plainly.
- **Write UI copy plainly. No poetry.** This was asked for explicitly after the onboarding and
  the walkthrough drifted into a register that sounded good and told a student nothing —
  "Your corner crew" for a reminder toggle, "freezes protect it when life happens" for a rule
  the student then had to work out themselves. Headings name the action; body text says what
  the control does and what changes as a result. The one exception is the intro prologue's
  three lines, which are a title sequence and were kept deliberately.
- **Two constructions are banned outright, in UI copy and store copy alike:** "not just X, but Y",
  and the three-item list. Both were called out by name and both had to be rewritten out of a
  finished App Store description, so they are a standing rule rather than one edit. When a
  sentence wants a triple, cut it to two or split it. Applies to §9a's store copy as much as to
  the app.

---

## 4. Architecture facts you can't infer from a quick skim

- **`PBXFileSystemSynchronizedRootGroup`** — the target uses synchronized folders. Any file
  dropped into the target directory compiles automatically. **Never hand-edit `project.pbxproj`
  to add sources or resources.** (This is also why llama.cpp can't be added from outside Xcode.)
- **The Core Data model is built programmatically** in `Models/Persistence.swift` — there is **no
  `.xcdatamodeld` file**. 13 entities related by **UUID foreign keys rather than Core Data
  relationships**: `CDQuestion`, `CDPracticeSession`, `CDPracticeAnswer`, `CDMockAttempt`,
  `CDMockResult`, `CDMistake`, `CDSRRecord`, `CDPIMastery`, `CDDailyProgress`, `CDRoleplayPrompt`,
  `CDRoleplayResponse`, `CDQuickThinkSession`, `CDAchievementRecord`.
- **Stable IDs**: seed content uses `UUID.stable("question-\(key)")` (`Data/StableID.swift`) so
  re-seeding never duplicates rows.
- **`StudyTrack` sits above `DECACluster`, and the split is load-bearing.** A cluster is a
  *content key* — six question files, six roleplay files, six Quick Think files, six widget-fact
  files, a `cluster` on every seeded row, and three validators that count per cluster. The
  combined exam Ontario introduced is not a seventh category; it is all six at once. So
  `StudyTrack` (`Models/Domain.swift`) is `.cluster(DECACluster)` or `.businessCore`, and it
  resolves to **`selectionCluster`: a real cluster for six of the seven, `nil` for the combined
  exam.** `nil` already meant "draw on everything" in every selection funnel the app had —
  `SessionOptions.cluster`, `bank.roleplays(for:)`, `bank.bookmarkedQuestions(cluster:)`,
  `indicators.stats/weakest/suggested/weakIndicatorCodes` and `mistakes.openQuestionIDs` are all
  optional and all treat it that way. The track only lets the student's own choice *be* that nil.

  **The rule, and it is the whole thing: selection reads `settings.selectionCluster`, display
  reads `settings.track`.** `settings.cluster` still exists and still returns a real cluster —
  it is the import default, the bank manager's new-question default, and the value a student
  returns to when they switch off the combined exam. Passing it to a *selection* funnel is the
  one bug this design exists to prevent, because it silently narrows a combined-exam student back
  to one cluster and nothing about the screen says so. Two of those shipped in the first pass of
  this change (`AppStore.refresh`'s bookmark count and weakest indicator) and were caught by
  grepping every remaining `settings.cluster`. Do that grep after touching this.

  Persisted as a separate `studiesBusinessCore` flag rather than a sentinel inside `clusterRaw`,
  so `cluster` never stops being a real cluster. `CDMockAttempt.cluster` stores
  `StudyTrack.storageID`, which is the cluster raw value for six of them — so mock history
  written before this existed still reads back as the cluster it was (`CDMockAttempt.trackValue`).

  **The tracks have moved on from the two described above.** The combined case is now two —
  `.businessAdministrationCore` (the Principles exam) and `.ontarioPrepared` — plus
  **`.undecided`**, for a student who has not picked a cluster. All three have a nil
  `selectionCluster`, so everything above applies to them unchanged. `.undecided` is left out of
  `allTracks` because it is not an exam anyone writes; pickers add it as their last row
  ("I haven't decided yet"), and `StudyTrack.pickerTitle` is what gives it that wording.
- **Choices are shuffled per presentation** (`Models/ChoiceOrder.swift`). The bank's order is
  canonical and never moves; `presented(salt:)` deals a throwaway copy carrying the map back.
  Shuffled in exactly two places — `PracticeRunner.init` (every practice route arrives as a
  `BuiltSession`) and `MockExamService.buildExam` — and converted back in exactly two —
  `AppStore.recordAnswer` and `saveAttempt`. No schema change, and review screens re-fetch from
  the bank so they read canonical. See §8.37.
- **`AppStore`** (`Services/AppStore.swift`) is the single coordination point injected as
  `@EnvironmentObject`. Services are plain types it owns.
- **A question rests for 15 minutes after it is answered, and that number is the scheduler's own.**
  Reported as repeated questions when Practise is pressed twice, and it was two faults compounding
  in `PracticeSessionService.buildDaily`.

  `SpacedRepetitionService` puts a wrong answer's `nextReviewAt` 15 minutes out — that is what
  "wrong answers come back the same study day" means in practice. The daily mix then overrode it:
  a quarter of every session came straight from `mistakes.openQuestionIDs`, which is sorted
  **most recently missed first** and has no clock in it at all, so the questions a student had
  just got wrong were the *first* ones the next session served.

  Compounding it, `take`'s inner guard was a **`break` where it needed a `continue`** — so one id
  outside the session's pool ended the whole step. `dueQuestionIDs()` is not cluster-filtered, so
  on any cluster-bound session the review step usually died at its first out-of-cluster id and its
  40% fell through to the mistake step, which is the one that was repeating.

  `reuseCooldown` matches the scheduler's window, so one rule decides when something returns and
  the two halves agree by construction: a wrong answer becomes due at the same moment it stops
  resting. Three more things hold it together. The mistake step is taken **oldest missed first**,
  so the notebook cycles rather than replaying today's errors every time. The backfill runs twice
  — rested first, then, only if the bank cannot fill a session any other way, least-recently-seen
  with the cooldown waived, because **a short session is worse than a repeat**. And Exam Cram
  takes the same idea as a **−6 ranking penalty rather than a filter**, chosen against the +5 it
  gives a missed question, because cram ranks rather than selects and must never come up short.

  Simulated over 400 back-to-back pairs, repeats in the second session go **2.50 of 10 → 0.00**,
  and sessions carrying at least one repeat go **96.8% → 0%** with no session ever coming up
  short. Swept across the gap, the boundary is exactly where it was designed to be: 0.00 at every
  interval up to 14 minutes and ~1.6 from 16 minutes on. **The gradual half is not a trade** —
  over fourteen sessions 20 minutes apart, missed questions come back *sooner and more reliably*
  than before (mean gap 1.30 → 1.13 sessions, and 1,557 → 714 left never returning), because the
  `continue` fix gives the review step back its share and oldest-first stops the newest mistakes
  crowding out the rest of the notebook.
- **Launch flow** in `RootView`, in order: `IntroView` → **privacy consent gate** (shown while
  `!settings.hasAcceptedCurrentPrivacyPolicy`) → `OnboardingView` → `main`. The gate sits after
  the intro so its choreography is never interrupted, and before onboarding because onboarding's
  first act has the student answering a real question, which is using the app.
- **Navigation intents** live on `AppStore`: `requestedTab`, `wantsQuestionBank`,
  `wantsMistakeNotebook`, `wantsMockExam`, `showGuide`, `guideFocus`. Consumed with a
  **reset-then-act** pattern — flip local state *after* mount, because a `navigationDestination`
  already true at first render does not push reliably on iOS 16.
- **Four panes.** `Study` absorbed the old Today + Practice launchers. Mock Exams, Roleplay and
  the Library (the old Practice tab's browse section) keep their entire screens and are **pushed
  from Study's tiles**. `Shop` was added later (§6a). Nothing was deleted in either restructure —
  the map was redrawn.
- **Two overlay layers use the same host-claiming trick**, and they must stay in step.
  `CelebrationLayer` and `BunnyLayer` both exist because a `fullScreenCover` draws above anything
  the root can (§8.4): each full-screen flow calls `.celebrationLayer(isFullScreen: true)` **and**
  `.bunnyLayer(isFullScreen: true)`, and the root stands down while `store.fullScreenLayers > 0`.
  The host sets are currently identical — four flows — and a new full-screen flow should claim
  both or neither.
- **Foundation Models** is gated by `#if canImport(FoundationModels)` **and**
  `if #available(iOS 26.0, *)`.
- **Five required AI status strings** shown in Settings (exact text, in
  `FoundationModelFeedbackService.swift`): "AI Feedback Available", "Apple Intelligence Not
  Enabled", "This Device Does Not Support AI Feedback", "Local Model Still Downloading", "AI
  Feedback Temporarily Unavailable".
- **Seed content**: **7,500** sample questions, exactly **1,250 per cluster**, each carrying a
  rationale for every option, plus **600 roleplays**, **1,200 Quick Think prompts**, 113
  performance indicators and six clusters. Each cluster has 500 individually written Swift
  questions under `Data/Questions/` and 750 in `Data/Generated/ScenarioQuestions.json`:
  500 scenario-kind questions (25 for each of the 20 catalogue families) and 250 general
  questions. The general set covers shared areas EC, EI, CO, QM, PJ, KM, HR, OP, PD and IM
  from `SeedIndicators.shared`, whose home cluster is `.businessManagement`.
  About a third of the new questions ask directly; the rest use situations. Difficulty is
  about 40% easy, 33% medium and 27% hard. Charts are data in `Scripts/figures.py`,
  `Models/QuestionFigure.swift`, `Components/QuestionFigureView.swift` and
  `Data/Generated/QuestionFigures.json`. `Scripts/build_bank.py` builds the scenario and
  figure JSON. `ExpandedQuestions.json` is gone. `Scripts/generate_expanded_content.py` still
  builds the 529 expanded roleplays and 1,110 expanded Quick Think prompts; together with the
  Swift content those remain 600 and 1,200. `Scripts/check_questions.py` and
  `Scripts/check_roleplays.py` enforce exact totals, event matches, difficulty balance, IDs,
  rationales, indicators and answer shape. `QuestionBankService.seedVersion` is **10**, so a
  bundled-content refresh removes retired template rows while retaining bookmarks (§13).
  The seed pass runs only on a version bump or an empty store, never on an ordinary launch.
  First-run question inserts save every 500 rows so the context stays bounded.
  The parent `SeedQuestions.swift` / `SeedRoleplays.swift` files hold the aggregate and builder.
  Both builders are **internal, not private** — the cluster files are extensions in their
  own files, and a `private` helper is invisible to them.
- **`refreshSampleContent()`** exists because `seedIfNeeded` only ever *inserts*: the stable
  IDs that stop duplicates also stop updates, so a corrected explanation would never reach
  an existing install. It runs on a seed-version bump, rewrites rows still flagged
  `isSample`, and preserves bookmarks.
- **Widget** (`DECAStudyWidget/`) reads a snapshot written by `WidgetDataService` through the
  shared app group, and bundles its own copies of the app's fonts. **It is a second copy of the
  app's design system and it drifts** — §8.60 is the record of three of this brief's own fixes
  still sitting unapplied in it long after the app had them. Its text is now the app's own
  `WidgetPalette` roles rather than `.primary`/`.secondary`, its hairlines follow the ink, and its
  tiles are at `Metrics.controlRadius`. The lock-screen families are the exception and keep the
  system colours: those render as a vibrancy mask, where a fixed colour comes out as a grey slab. `WidgetSnapshot` is
  **duplicated in both targets** — the extension cannot import the app. The *coding surface* is
  what has to stay in step (same properties, same order, same `CodingKeys`); the two copies do
  differ in helpers and sample values, so diff the keys, not the file. Its decoder is hand-written
  with `decodeIfPresent` so a payload from an older build still decodes rather than throwing and
  blanking every widget.
- **The daily-fact widgets own their content and their timeline.** `DECAStudyWidget/Tips/` holds
  ~100 study facts per cluster (605 total), in the widget target only — the app never reads them.
  That is deliberate: if the app picked the line and wrote it into the snapshot, the widget could
  not build a timeline past today on a phone the app had not been opened on, which is exactly the
  phone the widget is for. So `TipProvider` builds a week of entries instead of the single entry
  every other widget uses.
  The line is chosen by a **seeded permutation**, not a seeded pick: `tipSalt` (per install,
  generated once in `UserSettings`, never sent anywhere) plus the cluster key seeds a shuffle, and
  the day index walks it. Hashing the day straight to an index would repeat a fact long before the
  list ran out; this shows all 100 first, in an order that is this install's own. Property-tested
  over every cluster: stable within a day, a full cycle before any repeat, and no two of 200
  simulated installs sharing a first week.
- **Deep links** are `decastudy://` and the switch in `LCVI_DECA_Study_AppApp.swift` is the only
  reader: `practice`, `cram`, `review`, `mistakes`, `quickthink`. Keep in step with `WidgetLink`.
- **Files worth knowing about**: `Models/InputSanitizer.swift` (§8.26),
  `Data/PrivacyPolicy.swift` (notice as structured data, plus `version` and `hostedURL`),
  `Components/PrivacyPolicyBody.swift` (shared by the gate and Settings so the two cannot
  disagree), `Services/LlamaCoachEngine.swift`, and `Scripts/check_questions.py` /
  `Scripts/check_roleplays.py` (§11).
- **Added by the accessibility pass** (§5b): `Core/Accessibility.swift` — the AX gate and its
  five helpers, which is where any new layout that has to survive accessibility text sizes should
  start; `Components/CoinFace.swift` — the struck coin, used by the wallet pill and the coins in
  flight; `Components/ThinkingMatrix.swift` — the AI loading matrix and `AIThinkingRow`, which is
  the component every AI wait goes through.
- - **`Components/LiquidReveal.swift` holds a finished AI answer and bursts it out of the
  matrix**, and it is the one place in the app where an answer is deliberately **late**. §5b's
  ripple is a pure function of absolute time, so `ThinkingMatrix.nextCore(after:)` computes the
  exact frame the wave is reborn at the centre; the answer waits for it, up to a full 0.82s cycle
  and 0.41s on average. Then the 21 dots gather into the core over `coreRise` — 0.279s, which is
  how long the centre takes to light, so they arrive as it does — and the mass flies out along
  each dot's own ray and floods the content over 0.42s.

  **The liquid is metaballs and it is Core Graphics.** The mask is a `Canvas` that blurs a layer
  of circles and then `alphaThreshold`s it, which is what draws necks between overlapping discs
  instead of a pile of circles. `GraphicsContext` is **iOS 15**, so it clears the 16.4 floor where
  `colorEffect` (17) does not, and §5's no-Metal rule is untouched — a `.metal` file is a build
  failure on this install. Affordable because it is transient, the same licence `ReformField`
  takes (§6). **The `TimelineView` is inside the mask, not around the body**, so the answer lays
  out once and only the mask redraws; wrapping `AIProse` in a per-frame timeline would re-flow a
  page of text sixty times a second on an A11.

  **One trap paid for, and it would have shipped as a flicker.** The obvious blur is a ramp that
  widens as the dots gather, on the reasoning that a wider blur is what necks them. It does, and
  then it erases them: `alphaThreshold(min: 0.5)` draws nothing under a half, and a blur wide
  against its own disc flattens the peak below it — modelled, a 7pt blur on the 3.91pt gathered
  blob peaks at **0.145**, so the mask went *completely empty* at the exact moment of most
  compression. The blur is a fraction of the blob instead (0.35, capped at 8), which holds the
  peak at 0.98 at every scale, and the merge is carried by geometry the way a metaball actually
  works — the dots are 4.18pt apart with radii summing to 1.79 at rest and 3.30 a quarter of the
  way in, so they neck on their own.

  Reduce Motion and **VoiceOver** both skip the hold outright; a screen reader gains nothing from
  a burst and must not wait behind one.

  **Superseded: the answer now oozes out as glass lit by white liquid light, after iOS 27's
  Siri.** Asked for three times, and each rejected version is worth knowing so it is not rebuilt:
  the iPad Siri **rainbow edge glow** (`2e80734`), then a **dark glass ball** that formed, pulsed
  and opened in Siri's old pink, purple, blue and gold (`6c43258`, light glass `b2f452f`). The
  third report named both faults: it came out "like a ball then reveal", and the colours were "the
  pink yellow blue thing the old siri had". iOS 27's glow is the WWDC26 art's — **bright white light
  with faint hints of colour** on dark glass — and that is what this is. **Every paragraph above
  about metaballs, `alphaThreshold` and the burst mask describes an older version.**

  **No ball.** The dots melt in place and the liquid comes out of them at once. `DropShape` casts
  160 rays to the outline and every point of the edge travels on its own curve: 0.75s to the
  nearest wall and up to 1.3s to the farthest, starting up to 0.12s later with distance, and
  running up to 0.2s ahead of or behind the rest in **slow lobes** — 2, 3 and 5 round the edge,
  drifting, because higher counts make spikes. That is the ooze: the edge advances in broad
  fingers that merge. The curve is 70% smootherstep and **30% straight line**, so it creeps from
  the first frame; pure smootherstep has zero speed at the start and read as a blob waiting.

  **The stagger was simulated before it shipped, and the first value failed.** At 0.45 the answer
  was under 1% covered for the first 0.4s — the ball-then-reveal, arrived at from the other
  direction. At 0.12 it is 1% at 0.2s, 5% at 0.4s, 19–26% at 0.6s and full at **1.25–1.3s** in all
  three layouts, with the fastest part of the edge up to 0.71 of the way ahead of the slowest at
  mid-flow and every finger merged by the end.

  **The light is the edge.** A 1.3pt line with a slow sheen, a 5pt glow round it, and light soaked
  34pt into the glass behind it (a blurred stroke of the edge clipped inside, so it follows every
  lobe), all strongest while the liquid moves.

  **Then it was made 25% faster and the light brighter with more spill** — "not like just a
  border", because a 34pt band inside the edge and a 5pt glow on it read as an outline. Every beat
  was scaled by 0.75 together, since the ooze is ratios and survives a uniform scale: filled at
  **0.95–1.0s** (re-simulated), clear at 1.95s. The light now has four parts, all strongest while
  the liquid moves: a faint **wash** through the whole body, light **soaked** 80pt in from the edge
  (a blurred stroke clipped inside, so it follows every lobe), a **spill** out onto the page
  (the same stroke unclipped, blur 18, which is why the canvas bleed is 48pt), and a bright 8pt
  **halo** under a 1.6pt line. The figures in the paragraphs just above are the slower version's.

  **Then 20% faster again**, same method: every beat scaled by 0.8 together, so the timings are
  now 0.6 of the first oozing version. Re-simulated: filled at **0.75–0.80s**, clear at **1.56s**,
  and the fingers keep their shape (the fastest part of the edge still runs up to 0.55–0.70 ahead of
  the slowest). The 0.95–1.0s and 1.95s figures above are superseded. **Then 10% faster once more** (0.54 of the
  first oozing version): filled at about **0.7s**, clear at **1.4s**.

  **Then it was made to come out of the button, not the loading animation**, asked for in those
  words. The liquid's first frame is now the button's own capsule, drawn exactly over it, and it
  flows into the answer's outline from there. Four things changed with it:

  - **The button stays on screen through the wait.** Practice, roleplay tips and judge feedback
    used to swap their `AIActionButton` for an `AIThinkingRow`, so there was nothing to flow out
    of. `AIActionButton` gained `isBusy` (the matrix in place of its symbol, as `PrimaryButton`
    does), and those three sites wait on `AIBusyButton` instead.
  - **Where the button is travels by preference and back by environment.** `aiRevealSource()`
    marks the button, `aiRevealSpace()` wraps the button and the reveal, measures the button in a
    named space (so scrolling moves nothing and re-renders nothing) and hands its frame down; the
    reveal takes it relative to itself when it starts. Every site marks one, and `BurstOrigin` is
    now only the fallback for a site that forgets.
  - **No hold.** The reveal used to wait for the matrix's ripple to return to its centre, because
    it came out of the dots. It starts the frame the answer lands now, and `onHold` is only ever
    told `false`.
  - **The lobes are a bulge, not a timing difference, because the timing version folded.** Button
    and outline are paired point for point by angle from each one's own centre, which lets a button
    above the answer flow into it. With lobes as start-time offsets, neighbouring points on nearly
    parallel paths could overtake each other: simulated with a button inside a card over a tall
    answer, the edge crossed itself three times. The lobes now push the edge out along its own
    normal (up to 14pt, and never more than a quarter of how far a point has come, so the button's
    outline is exact on the first frame). Re-simulated across the four real layouts plus a 60pt
    button over a 1,200pt answer: **no crossings**, filled at 0.63–0.73s.

  **Then the morph was replaced by a transfer of light**, reported as "a little bit weird". It
  was: a button being pulled point by point out of shape reads as the button deforming, not as
  something coming out of it. Now the button **lights** (0–0.12s), the light **leaves it as a soft
  wave** that crosses the answer in 0.62s on a cubic ease-out, the answer **fades in behind the
  wave** through an 18pt feathered edge, the outline **lights where the wave reaches it**, a
  highlight runs once round (0.70–1.24s), and it fades (1.03–1.40s). The wave is the button grown
  outward — every point within a distance of a rounded rectangle is another rounded rectangle,
  radius plus distance — so `LightFront` is one exact `Path` per frame and there is nothing left
  that can fold. No glass body, no lobes, no ooze; `DropShape` and the glass colour are gone.
  `aiRevealSource()`, `aiRevealSpace()`, the busy buttons and the no-hold start are unchanged. Once it has filled, **a bright highlight runs once
  round the edge** (1.3–2.3s) and the glass clears (1.9–2.6s). Dark mode is dark glass with white
  light. Light mode is frosted light glass casting a soft shadow, with the light in `royal` and
  `sky`, because white light does nothing on a white card. No refraction: that needs a shader.
  `LightEdge` still says which outline: `.card`, `.cards` or `.text`.

  **It is on all five AI waits, and the last two needed two things the first three did not.**
  Progress's study advice and Quick Think's feedback keep their matrix **inside a busy
  `PrimaryButton`** with the answer in a separate block below it, so there is no shared place to
  burst from. `BurstOrigin.unit` puts the origin at a fraction of the answer's own box —
  `LiquidBurst.underButton` is its top edge at 0.35 of the width, which is roughly where a
  centred button puts its dot field and is approximate on purpose, because the title's length
  moves it. And `onHold` reports the hold back to the caller, which ORs it into `isBusy`: without
  that the button returns to rest the moment the model finishes and the liquid arrives out of
  nothing, a second before the matrix it is supposed to be coming out of has gone.

  **`requestAdvice` now clears `aiAdvice` before it asks.** The reveal starts its hold when
  `isReady` goes false→true, so advice that is never cleared means the *second* request and every
  one after it swaps its text in with no burst at all — the one place in the app with a "Get new
  advice" button was the one place this could bite.

**`Components/AIProse.swift` draws everything the model writes**, and it is half of a design
  whose other half is in the prompts. The prompt asks for labelled lines, numbered steps or short
  bullets; this turns them into a semibold lead-in, a real list, or a paragraph break, at 1.55 em
  of line height. **Read it before editing an AI prompt** — a prompt that goes back to asking for
  "flowing prose, no bullets" does not break the renderer, it just hands it a slab again (§8.56).
  It fails open by design: anything unrecognised is a paragraph, so nothing can render blank.

---

## 5. Design system

> ⚠️ **Most of this section describes the Area Inktrap / neutral-monochrome
> theme and is superseded.** The shipped theme is Instrument Serif + Manrope on
> a five-colour blue palette — `Core/DesignSystem.swift` is the source of truth for
> type and colour, and **§5a** records the DECA identity work on top of it.
> What is still accurate here: the `Font.custom` rules and traps, the spacing
> hierarchy, `TiltCard`, Motion, the ambience (grain as a mask, no Metal),
> audio, the intro scenes and the custom-controls rule.


**Typography** — `Core/DesignSystem.swift`, fonts in `LCVI DECA Study App/Fonts/`, registered via
`UIAppFonts` in `Config/App-Info.plist`. The widget bundles its own copies in
`DECAStudyWidget/Fonts/` registered in `Config/DECAStudyWidget-Info.plist`.

- **One family: Area Inktrap** (Extralight 200 / Regular 400 / Medium 500 / SemiBold 600), a
  geometric grotesque with ink traps. It replaced a two-family system — Michroma display over
  Manrope text — because the reference design sets every level in one face and separates heading
  from body by weight and size alone, and that is what makes it read as one surface rather than a
  document with titles on it.
- **Headings are thin, and that is a departure from the reference rather than a match to it.**
  Measured, the reference's title stem is 0.171 of its cap span and Area Black is 0.182, so Black
  *was* the closest cut and shipped first. Thin headings are a taste decision taken on top of that
  measurement — recorded here so nobody re-derives it and "corrects" the weight back.
  Extralight rather than Thin or Hairline because **this family's thin end is compressed**:
  Hairline 0.052, Thin 0.054, Extralight 0.059 — a 14% spread, against 117% from Regular to Black.
  All three look alike, so the real choice is "thin or not", and 200 is the one that survives dark
  mode and small sizes. Black is no longer shipped in either target.
- **Only the two largest levels are thin.** 36 and 24 are Extralight; 20 and 18 are Medium. A thin
  heading only reads as deliberate when it is large — at 18pt Extralight is indistinguishable from
  the Regular body beneath it, which is a hierarchy that has stopped working rather than a light
  one. Thin headings also carry `.tracking(0.6)`: at Black the counters were the widest thing about
  a word, at Extralight the strokes are hairlines and the word closes into a grey band without it.
- **⚠️ It is not licensed for the App Store.** © Matthieu Salvaggio / Blaze Type, "all rights
  reserved", `fsType = 4` (preview and print embedding only), under an Adobe Fonts EULA
  (`typekit.com/eulas/…`). A desktop/Adobe Fonts licence does not cover embedding in a distributed
  binary. Fine for local builds; **an App Store build needs an app licence from Blaze Type first.**
  See §9.
- **The ladder was re-derived from Area's own widths.** Area Black averages 0.580 em per lowercase
  letter against Michroma's 0.719 — 19% narrower — while the x-heights are within 0.7% (0.558 vs
  0.562). Apparent size is preserved at the same point size and every level gained ~23% of width
  back, which paid for **36 / 24 / 20 / 18** where Michroma had been cut to 32/22/19/16 to fit.
  Each is pinned to the string that constrains it: the four shipped header states hold one line on
  an iPhone 8's 339pt at 134% Dynamic Type (worst is "Nearly there" at 304.5pt; 40pt would put it
  at 338.4 against 339, which is not a margin), and "Mock Exams" is 114.9pt against a 138pt tile
  box. **Any future display face needs this re-derived again, never inherited.**
- Text sizes did *not* move: Area Regular is 0.561 em against Manrope's 0.543 and 2% taller in the
  x-height, so nothing reflowed.
- **Script: Sacramento** — intro wordmark only. Never set UI text in it.
- **Michroma survives for exactly one thing: `AppType.wordmark`,** the traced "Glass" in
  `IntroClassicView`. That letterform is the app's mark, so it deliberately did not move when the
  interface typeface did. `Michroma-Bold.ttf` — the generated bold — is gone; Area has real weights.
- Roles: `.appLargeTitle` (36) and `.appTitle` (24) in Extralight, `.appSectionTitle` (20) and
  `.appTileTitle` (18) in Medium, plus `.appHeadline`, `.appBody`, `.appBodyMedium`, `.appCallout`, `.appFootnote`,
  `.appCaption`, `.appCaptionBold`, `.appQuestion`, `appSans(_:weight:)`, `numeric(_:weight:)` and
  `appDisplay(_:)`.
- The day's remaining count on Study is the one number set in the display weight — it is the
  screen's title as much as it is a figure. Unlike Michroma, Area Black ships `tnum`, so
  `monospacedDigit()` genuinely holds it still as a counting animation rolls; the 2.9pt of drift
  at 60pt that the arc's geometry had to tolerate is gone.
- OFL licences ship for the OFL faces (Michroma, Sacramento). Keep them. Area has no licence file
  in the download — see the warning above.

**Colour — neutral monochrome** (`Palette`, `Core/DesignSystem.swift`). Light/dark pairs.

**The greys are dead neutral, R = G = B at every step**, sampled off the reference rather than
eyeballed: canvas `#F2F2F2` / `#000000`, card `#FDFDFD` / `#252525`, raised `#FFFFFF` / `#2E2E2E`,
sunken `#E4E4E4` / `#1A1A1A`, text `#000000` / `#FDFDFD`, secondary `#818181` / `#8A8A8A`.
This replaced a blue-grey palette (`#F4F6FA` / `#0D1219`), which could not sit in a monochrome
layout — against true black, a navy surface reads as a colour nobody chose. A warm-paper palette
was built and reverted earlier still; `git show 2d9d758` has it.

**Dark mode is true black, and that is what makes one elevation rule serve both schemes.** In
light a card is lighter than its ground and a shadow seats it; in dark a card is lighter than its
ground and the shadow contributes nothing, so the fill step carries it alone. Same direction, one
palette, no second set of rules.

**Colour is spent on four things and nothing else:**
- `success` / `danger` — correct and wrong. Never themeable; a study app has to mark work.
- `accent` — the student's, themeable from the Shop. `Palette.accentTheme` is a `var` set at
  launch from settings; `accent`/`accentSoft` are computed from it.
- `emphasis` / `emphasisSoft` — **the role that used to be gold**: bookmarks, flags, banked
  freezes, a running timer, a flagged exam cell. `emphasis` is full text contrast;
  `emphasisSoft` is one neutral step below `cardSunken` (`#D6D6D6` / `#333333`).

**`emphasis` must never be aliased onto the accent**, however tidy that looks. It was, briefly,
and it collapsed a dozen live conditionals that distinguish exactly those two things — flagged vs
answered in the mock-exam navigator, running vs stopped timers, `MasteryBand.developing` vs
`.proficient`, a gold achievement vs an ordinary one. Each would have drawn both branches in one
colour: not a duller screen, a screen that stops telling the truth.

**Cluster tints are gone** — `DECACluster.tint` returns the accent for all six. Category is
carried by icon and name. This also retired three collisions that had survived the warm-palette
revert: marketing's tint *was* the accent byte-for-byte, hospitality's dark tint *was* the streak
gold, and personal finance sat 7.1% from the correct-answer green.

The day arc works in `emphasis`, takes the accent when the questions goal is met and turns
`success` when everything is done — so the accent is left almost entirely to the streak, which is
the app's answer to the reference's one coloured XP figure.

The palette is duplicated in three more places that do not import the app and must be changed
in the same commit: `DECAStudyWidget/WidgetShared.swift` (its `emphasis` mirrors the app's),
`web/app.css` plus the `CLUSTERS` list in `web/app.js`, and the hosted privacy page on `gh-pages`
— **that fourth copy is still blue-grey**, because it lives on a published branch nothing has
pushed to.

**There are no card borders.** `strokeGlint` is gone with the gradient border it drew. Elevation
is fill plus a wide soft shadow (radius 18 at 6%, not radius 10 at 5% — a tight shadow under a
24pt radius looks like a drop shadow, a wide one looks like the card is off the page). An outline
now means **a state has been chosen**: a marked answer, a selected cluster, an in-use shop item, a
field refusing input. `Palette.stroke` survives for dividers and the few controls that need an edge.

**Spacing** — `Metrics`: gutter 20, cardRadius 24, controlRadius 16, rowMinHeight 56,
**headerGap 10, stackSpacing 14, sectionSpacing 32**.

The last three are a hierarchy, not three numbers: `headerGap` binds a `SectionHeader` to what it
names, `stackSpacing` separates peers inside a group, `sectionSpacing` separates groups. **Keep
header < peer < section.** A screen that uses one gap everywhere is the failure mode — the eye has
nothing to group by and a heading floats as far from its own content as from the section above.

**Cards group lists; single figures float.** Study's day hero and Progress's calendar are off
their cards; the sections that are lists of rows kept theirs. Progress's today list *gained* one —
it is a list of rows, and it had been three separate rounded rectangles for one short checklist.

**`TiltCard`** (`Components/TiltCard.swift`) gives a view the weight of a physical card: it leans
toward the touch with a specular highlight tracking it. Two stacked rotations rather than one about
a combined axis, which reads as a wobble. It has two activations and the choice is not cosmetic —
`.touch` leans on contact and is only safe where the card owns the screen, because a zero-distance
drag claims the touch. **`.press` is not scroll-safe either** (§8.72): it picks up after 0.16s, so
a list made of them cannot be scrolled. Its one caller, the achievements list, is now plain
buttons, and `.press` has no callers left. It
measures itself from a background probe rather than wrapping in a `GeometryReader`, which as a root
would expand to fill and break any caller that is not a fixed size. On the celebration badge
`onTap` has to be passed through, since the overlay dismisses on tap and the gesture would
otherwise make the one thing in the middle of the screen the one thing that cannot dismiss it.

**Motion** — `Core/Motion.swift`: `Motion.page/.snappy/.gentle/.bouncy/.quick/.reveal/.pop`,
`PageShift`, `AnyTransition.page(direction:)`, `CountingNumber`, `AppearTransition`,
`appearIn(_:)` (index stagger, 65 ms apart), **`appearBeat(_:)`** (authored delay in seconds,
for choreographed scenes) and **`shimmering(_:)`** — a band of light crossing a view on a loop,
for work with no progress to report. Masked by its own content, which lights the glyphs rather
than the gaps and keeps the sweep from parking beside the view (§8.14); it pauses between passes
so it reads as attention on something present rather than as a loading skeleton. Tab changes set
`direction` **before** committing the tab.

**`Motion.bubble` (0.32 / 0.46) sits below that floor on purpose, and the rule
that keeps it safe is area, not importance.** At 0.46 a second bounce is
visible; on anything with area that reads as the UI wobbling, but on a 34pt
letter disc or a 19pt figure it reads as the thing being pleased with itself.
Nothing that moves a card, a row or a screen may use it — `pop` is the ceiling
for those.

**The ambient ground parallaxes with the scroll**, which is what stops the page
reading as flat. `appCanvas()` reads the `ScrollOffsetKey` preference the status
bar scrim already publishes — preferences travel *up*, so no screen passes
anything down and a screen with no probe simply sits at 0 — and feeds it to
`AmbientTexture`. Two rates, 0.20 and 0.09, so the pools separate as you scroll;
that separation is the whole depth cue. Measured on device by cross-correlating
the left gutter between two scroll positions: the ground moved **84pt against a
~460pt page travel**, and the residual drops 2.4x when that shift is allowed,
so it genuinely translated rather than merely changed.

Three things about it are load-bearing. The pools travel **with** the content,
never against — against reads as the background sliding, which the eye reports
as a bug in the scroll. There is **no animation on the parallax offset**: it has
to track the finger frame for frame, and a spring makes the background lag the
content so the page feels like two things stuck together. It is also a **separate
`offset` from the pools' slow drift**, outside the drift's `.animation`, and that
is load-bearing (§8.69). And the **grain does
not move at all** — it is texture on the glass the page sits behind, and glass
that slides with the scenery stops reading as glass.

**`BloomRing`** is a ring that expands out of a view and fades, mounted by a
state change rather than driven by a binding. It strokes rather than fills,
because a filled bloom dims the very thing being confirmed. Note when verifying
one: at 0.55s it is **shorter than the tap-plus-screenshot latency**, so a
capture taken "immediately" lands after it has finished and looks like nothing
is happening. Stretch the duration temporarily, catch it, revert.

**Damping came down across the board** — 0.78 → 0.64, 0.85 → 0.72, 0.6 → 0.52 — so things land
with a visible overshoot instead of easing flat into place. A spring at 0.8+ is technically a
spring and reads as a fade; under about 0.7 the eye actually sees the thing arrive. **0.5 is the
floor**: below it a second bounce appears and the UI wobbles rather than lands. `page` is the
exception at 0.8 — it moves a whole screen dozens of times a session, which is precisely where
overshoot reads as cheap. `pop` (0.3/0.5) is the loosest, for a single element landing.

`PressableButtonStyle` went 0.7 → 0.52 on the same reasoning: the press is instant either way, so
that damping governs the *release*, and at 0.7 there was nothing to see.

**Ambience — `AmbientTexture` + `GrainOverlay`.** Two blurred neutral pools at 4–5% of
`textPrimary` behind the page, and film grain over the top.

**Neither uses Metal, deliberately.** The shader version of this was removed once and must not
come back: compiling a `.metal` file needs Xcode's Metal Toolchain component, which is absent on
some installs — including this one — and a missing component is a *build failure*, not a degraded
feature. Everything here is Core Graphics and SwiftUI.

The grain is a 128×128 noise texture generated once per launch and tiled by the GPU; the pools are
static blurred circles whose raster Core Animation caches. One draw call each, which is what makes
this affordable on an iPhone 8 where the shader was an open question.

**The grain is a mask, not a blend mode, and that is the whole trick.** The obvious recipe —
tiling noise with `.blendMode(.overlay)` — is wrong for this palette: overlay compresses hard at
both ends of the range and every surface here is near-white or pure black, so it moved the ground
by **under one level of 255** and was invisible on device. Instead the texture drives
`luminanceToAlpha()` as a mask over a `textPrimary` fill: black specks on paper, white specks on
black, from one texture, no blend mode. Measured on device it gives ~14 levels of variation.

Applied by **`appCanvas()` as an overlay**, not at the root. Behind the content it only textured
the gaps between cards; over the top it lands on the cards too. It has to live here rather than in
`RootView` because a root overlay cannot reach a `fullScreenCover` — a practice session is
presented above it and would have been the one untextured screen. `IntroBackdrop` and
`PracticeSessionView` add their own, since neither goes through `appCanvas()`.

One cost worth knowing: white grain at 9% lifts dark mode's pure black to about #0C0C0C, so the
true-black OLED saving is partly given up. That is the price of the texture, and it is a one-line
change in `GrainOverlay` if it is ever not worth paying.

**Audio** — `Core/SoundEffects.swift`. Session is `.ambient` + `.mixWithOthers`. Volumes were
level-matched by A-weighted loudness, not peak:

| Cue | File | Volume |
|---|---|---|
| `.correct` | `answer-correct.m4a` | 1.00 |
| `.wrong` | `answer-wrong.wav` | 0.45 |
| `.celebration` | `badge-celebration.m4a` | 0.60 |
| `.intro` | `app-intro.m4a` | 1.00 |

**Sound packs are synthesised, not recorded, and level-matched to the default.** Eight packs:
Default, Chime, and six built by `Scripts/make_sound_packs.py` — **Glass, Marimba, Kalimba, Harp,
Keys, Quiet** — each a correct, wrong and badge WAV named `<cue>-<pack>.wav` in `Resources/`, which
is the suffix `SoundEffects` already falls back from. The intro stays the default in every pack.
Pure arithmetic (modal synthesis, a Karplus-Strong pluck with an allpass for tuning, 1:1 FM for the
keys, a small damped room), seeded so a rebuild is byte-identical, and nothing to license.

**Every clip matches the default cue it replaces by A-weighted momentary loudness** — correct
−18.1, wrong −23.1, badge −12.3 — because the player applies one volume per cue to every pack, so
a louder file is a louder app. **Chime was not matched**: its correct tone was 4.3 dB and its wrong
tone 2.6 dB over the default, and `--chime` re-levelled it. **Quiet sits 8 dB under on purpose**,
for a library. Checked on the output rather than trusted: every pitch within 1.1 cents, every peak
at or under −1.1 dBFS, every clip ending at zero. One defect was found that way — the harp's
Karplus-Strong loop passes DC untouched, so an off-centre noise burst built up to a 0.033 offset
across the badge's overlapping plucks; the burst is now centred and every clip goes through a 25 Hz
DC blocker. The Shop row shows each pack's instrument as an SF Symbol (all iOS 16 or earlier, from
`name_availability.plist`), and the preview plays all three cues rather than only the correct one,
laid out with `ViewThatFits` because the row leaves ~6pt on an iPhone 8.

**Intro scenes** — `Views/Onboarding/`. Chosen in the Shop only; Settings ▸ Appearance can play the current one:
- `IntroLogoView` (the default, free) — the award and the name, on the `deep-blue` branch. See §15.
- `IntroScriptView` (Shop, 300) — "glass" handwritten along a baked pen path, then flooded as glass.
- `IntroClassicView` — "Glass" traced in `AppType.wordmark`, then filled: reads as etching.
  Deliberately still Michroma; the mark did not move when the UI face did (§5).

- `IntroSerifView` (Shop, 400) — "Glass." in Instrument Serif, the interface's own display
  face. A rule draws along the baseline, the letters rise out of it with their tracking
  closing up, then the rule runs into the end of the word and becomes the full stop, which
  pops in the accent on the audio peak. Nothing is traced and nothing fills as glass: it is
  ink, like a title card, which is what keeps it from being a third version of the same idea.
  `SerifMark` draws every stage and is shared by the intro, the Shop preview and the Shop row.
  It is `Animatable` so the per-letter stagger is real; without it SwiftUI tweens each
  letter's end state directly and all five move at once. **The Etched intro's per-letter
  stagger has exactly that defect** — `letterTrim` is computed in a body that is not
  re-evaluated per frame — and was left alone as out of scope.
- `IntroLiquidView` (Shop, 500, v3) — **"Glass" rises out of a pool of blue liquid**, seen from
  above at an angle: a faint shape under the surface, then the letters break through, sheets of
  liquid hang off them and tear, drips fall back in, rings spread, and the word ends hovering
  0.38 of its height above the pool with its reflection under it. About 3s. Asked for in those
  words, with "rises up, dripping", "stays, word reflected", "from above at an angle" chosen.

  **It is the fourth version, and the first three were rejected.** Drops flying in and pooling
  into the word; streams pouring into each letter like a mould; then a sheet of goop falling down
  the screen over the word, which went through a "cinematic" pass whose dark stage, letterbox
  bars, lens flare and light pool were all removed as "weird lighting" before the whole thing was
  scrapped. **None of those should come back**, and neither should a forced dark scheme: it
  follows the phone's appearance in `Palette.accent`, like the other intros.

  **Every frame is a pure function of time** (`PoolMotion`, `PoolLayout`), so the Shop row draws
  `PoolMark.rest` (1.75s, drips hanging) exactly. The rise is a smootherstep over 1.2s from 0.3s
  plus a 0.05h `sin²` bob, which has zero slope at both ends (§8.58). A spring was tried first in
  Python and rejected: it has its greatest acceleration at the start, so the word popped through
  the surface in 0.11s. Each ink column drags a sheet up behind it that thins as it stretches and
  snaps at a length between 0.08 and 0.30 of the word's height, set by a smooth field so it tears
  in patches; the stub falls back and the top pulls into the letter. Drips grow at field peaks at
  least seven columns apart and use the same `L(t) = L₀ / (1 − kL₀t)` thread as the old version,
  with `k` solved so the thread reaches its length at the pinch, and every landing time is
  solved in the initialiser so its ring can be scheduled.

  **The pool is drawn, not threshold-masked**: a gradient that fades into the backdrop 2.5h above
  the word, rings as stadiums squashed to 0.3 (the "from above" read), the word under the surface
  in a fading accent, and the reflection mirrored and shortened to 0.9 in 44 strips that ripple
  sideways in proportion to how much ring energy is on the water. At 26 strips with the phase
  stepped per strip it read as scan lines. **The liquid on the word is still metaballs** under
  the load-bearing `.drawingGroup()`, clipped at the surface so what is under it never draws.
  Light is the old rim and shade, plus a wet top that comes up as the letters break through.

  **Checked with `simctl io screenshot` in a loop, not `recordVideo`**: the video dropped every
  frame of the rise and showed the word jumping out, while logging the `TimelineView` showed it
  ticking at 60fps and screenshots showed every stage. §8.68 already says the recorder only
  encodes on change; it also cannot be trusted for a fast change. The 44-strip reflection has
  not been seen: the simulator locked up before it could be photographed. Never on a device.
- **Side and top-down views of the Liquid intro were built and taken back out** (`7741f1f`,
  `19840b9`, reverted). A side view level with the pool and a top-down one with the word coming
  up toward the camera were offered as a setting; the user saw both in the simulator and asked
  for the angled one alone. Do not rebuild them unasked.
- Intro ownership is keyed on `IntroStyle.itemID` (`intro.<rawValue>`), so a fourth intro needs
  a case, a catalogue row and a view, and nothing in `UserSettings` or Settings.

`GlassScriptPath.swift` holds 560 baked points derived offline: the word is rasterised at 900pt,
skeletonised, and the skeleton walked as a graph taking **the branch with the least undrawn ink
beyond it** — the rule that makes a hand finish a loop before travelling on. Points are spaced by
**ink revealed**, not distance, because a quarter of the route is retracing and even spacing made
the word appear to stall. Choreography: backdrop 0.6 s; writing 0.18 → 2.30 s; glass floods on the
audio's 2.40 s peak with a medium impact; success haptic + sweep 0.22 s later.

**Custom controls** — `Components/AppControls.swift`: `AppToggleStyle` (applied once at the root,
propagates through the environment), `AppSegmentedPicker`, `AppMenuPicker`, `AppStepper`,
`AppTimePicker` (the reminder time: an up/value/down wheel per part, hold to repeat, 5-minute
steps, and an AM/PM switch only where the phone uses a 12-hour clock). No `DatePicker` remains. Built
from primitives only, because iOS 16 and iOS 26 draw system controls differently. Alerts,
confirmation dialogs, sheets, the share sheet and the file importer stay **native on purpose**.

**Five of the six AI generations start from `AIActionButton`** (`Components/CoreComponents.swift`),
and it exists because all six used to be blue text. The sixth — study advice — is a `PrimaryButton`
in Progress's head; see §6. A `Label` in `appFootnote.weight(.semibold)`
and `Palette.accent` with `.buttonStyle(.plain)` is a hyperlink, and it was reported as one —
something that did not look like it could be tapped. It is a full-width capsule now, 48pt tall,
with the sparkle beside the title.

**Soft rather than prominent, and that is the decision in it.** A filled-accent capsule is
`PrimaryButton`'s treatment, and every screen these sit on already has one — "Submit answer",
"Start preparation", "Save this practice". Two full-strength capsules on a screen is two primary
actions, and the AI one is never the primary action. So the *shape* carries the affordance and the
fill stays quiet: measured, accent on `accentSoft` is **6.88:1 light and 5.08:1 dark**, with the
capsule sitting 1.23 / 1.30 off the card and a `metalRim` giving it the edge that low a step
cannot.

It also settles a workaround. The advice card's "On-device coaching" caption was removed because it
was a sparkle glyph in accent type directly above a button that was *also* a sparkle glyph in accent
type, so the card offered two things that looked equally tappable and only one was. With a real
button under it a sparkle label is a label again — which is what the two roleplay cards that still
carry one were relying on and not getting.

One title moved into the hint rather than being kept: "Get study advice for my weak areas" measures
263.8pt against 252 inside the button, so it is "Get study advice" with the rest spoken.

**A heading over a button that says the same words is the defect to watch for, and it was in four
places.** The advice card was the worst — a card headed "Study advice" containing a button reading
"Get study advice", with a rounded rectangle drawn round the pair. Both roleplay cards put a
sparkle label above the *whole* if/else, so "Preparation tips · on device" sat over "Get roleplay
tips" and "Judge feedback · on device" over "Generate judge feedback". `PracticeSessionView` had
always had it right and is the pattern the others now follow: **the label names the result and only
appears with it**; when there is a button instead, there is only the button. And `MockExamsView`'s
"Score history" section header sat ten points above a chart drawing its own "Score trend" title,
which is what `ScoreTrendChart.showsTitle` already existed to switch off.

**Screen chrome** — `ScreenHeader` (display title, left-aligned) replaces system
large titles on all root screens, which also removed the largest remaining iOS 16/26 divergence.
`StatusBarScrim` fades in only once content scrolls under the status bar, driven by
`ScrollOffsetProbe` + `.reportsScrollOffset()` preferences.

**It is drawn at the app root, above everything, and that is what makes both of its gates
load-bearing.** It is a solid slab of `Palette.canvas` — pure black in dark mode — sitting exactly
where a pushed screen's navigation bar goes, so it has to know two things that a single screen
cannot tell it.

*Which screen is in front.* More than one screen is mounted during a tab change and for as long as
a pushed screen sits over its parent, and they all publish into one preference. **The frontmost is
always the least scrolled** — a tab you just selected and a screen you just pushed both start at
the top — so `ScrollOffsetKey` reduces with `max`, not `min`. Its value is a `CGFloat?` for that
reason: offsets are all ≤ 0, so a `defaultValue` of 0 would win every maximum and the scrim would
never light at all. `nil` means "no screen reported", which is not the same as a screen reporting 0.

*Whether a navigation bar is in front.* `ScreenChromeTally` counts mounted screens against root
tabs — `appCanvas()` adds a screen, `rootScreenChrome()` adds a root tab, both with
`transformPreference` so the counts sum over the whole tree however a screen is presented. `screens
> rootScreens` means something pushed is up, every pushed screen in this app carries a native
navigation bar, and the scrim stands down. Nothing is lost: that bar is already doing the scrim's
job, and the scrim was painting over it.

---

## 5a. The palette, the mark, and the line it stays behind

The palette had been DECA blue and gold for a while and the app still did not
feel like a DECA app: the only blue on screen was the accent, every surface
under it was neutral grey, every shape was a rounded rectangle, and the one
piece of real competition data the codebase held was shown on a screen a student
sees once. Colour alone does not carry an identity. Three things do — and a
fourth was tried and taken back out, which is recorded below because the rule
that governed it is still the right rule if it ever returns.

**1. The whole app is five supplied colours.**

    sky   #61A1D7    royal #2A71B9    deep  #0F487C
    black #000000    slate #4C4C4E

Everything chromatic is one of those or a mix of two. **Five** carve-outs, all
explicit: **correct and wrong keep green and red**, because a study app has to
mark work; **the metal ramps keep white-to-black highlights**, because metal is
a material rather than a colour and there is no specular in five flat blues
(**two tones, picked by substrate** — `.steel` swings light *and* dark for
filled shapes, `.glyph` runs one way only for thin strokes on a known ground;
`.steel` on the tab bar's ~2pt marks measured **1.01:1 against the pill in
light and 1.05:1 in dark**, so the selected icon had holes in it);
and **white exists as ink only** — light surfaces are tints of `sky` and dark
`textPrimary` is `sky` tinted 80% to white, since light mode needs a ground
lighter than `sky` and dark mode needs text lighter than it, and no sixth
colour was offered. The strict alternative — dark body text set in `sky` itself
— passes at 7.59:1 on black and was rejected because this app's longest reads
are its questions.

**The fourth is the streak flame, and it is orange.** Added on request, after
three carve-outs had held for the whole theme. It is worth knowing it *is* a
carve-out rather than a slip, because the argument that licenses the other
three — the thing being drawn is that colour in the world — covers a flame
exactly as well as it covers a red cross.

**It is a pair, not a colour, and that is measurement rather than taste.** No
single orange works in both schemes. The light canvas is `#DFECF7` at 0.824
luminance, so an orange has to fall below 0.241 to clear 3:1 on it — and every
orange that dark has turned to brick, which is where `danger` already lives:
scanning hues 18–45° at every lightness, the best light candidate is `#C2410C`
at 4.31 on the canvas and **1.14 from the wrong-answer red**, well inside the
~1.6 where §5a says two colours stop reading as two. So the trade went to hue
separation rather than to luminance, which the 3:1 graphic threshold permits
here because the glyph is `.decorative()` and the figure beside it carries the
whole fact. `Palette.flame` is `#EA580C` in light — 2.96 on the canvas, **1.65
from `danger`** — and `#FF9436` in dark at 9.54 on black. `flameCore` is one
step toward the light at 1.63 / 1.53 from `flame`, which is enough to read as a
second thing and not enough to read as a second colour.

The widget has its own copy in `WidgetPalette.flame` and it is byte-identical.
**Only the colour crosses, not the flicker** — WidgetKit renders a static
snapshot, so the widget draws the body glyph alone. That is a real difference
between the two targets and it is deliberate rather than §8.60's drift.

**The fifth is the AI light's sheen, and it is almost white** (§4, `AILight`). The light an AI
answer oozes out in is white in dark mode and `royal`/`sky` in light mode, which needs no carve-out.
What does is the sheen along the dark-mode line: stops of faint lavender, ice blue, pink and peach
between white ones, after the WWDC26 art's "subtle highlights". They are within a few points of
white, so they sit nowhere near the saturated state colours. Two earlier versions spent this
carve-out on saturated colour — a five-hue ring round the answer, then Siri's old pink, purple,
blue and gold inside a ball — and both were rejected as the old Siri look.

What each does: `black` is the dark ground; `deep` is the dark surface hue
(black mixed 30–78% toward it) and the light accent at 8.44:1; `sky` is the
light surface hue, the dark ink, and the dark accent at 6.62:1; `royal` is
`emphasis`; `slate` is the one neutral. Measured, not eyeballed: textPrimary on
card 18.89 / 15.24, textSecondary on card 7.71 / 7.26 and on a chip 6.37 / 4.75
— that last is the figure that has to clear 4.5 and it took two retunes.

**Two traps worth not rediscovering.** Soft fills mixed toward black land
*under* the card in dark mode and a selected answer row vanishes into it — in
dark every surface steps up from the ground, so `accentSoft` and `emphasisSoft`
sit 1.30 and 1.16 *above* the card. And the dark ground stays pure black:
tinting it drops the card-on-canvas step below 1.147:1, which is the only
elevation signal dark mode has because a shadow does nothing on black.

**The Shop's Themes category is gone, and that is a measurement rather than a
decision.** A themed accent has to clear 4.5:1 on a card in *both* schemes while
staying more than ~1.6:1 from `emphasis`, or it collapses the conditionals
`emphasis` exists for. Exactly one pairing in this palette passes — `deep`/`sky`,
the default. `sky` is dim in light (2.49), `royal` is dim in dark (3.63) *and is*
emphasis (1.00), `deep` and `slate` are dim in dark (1.95, 2.14), a pale mix is
dim in light and 1.58 from emphasis. `AccentTheme` survives as a one-case enum
because `UserSettings` persists `themeID` and it is the seam a sixth colour
would re-open. Old ids resolve to the default rather than throwing.

**Themes are back, and the measurement above is what let them back in.** The finding was
right and narrower than it read: no pairing *inside the five colours* clears both rules, but the
rules themselves say nothing about hue. So each theme is **the default with its hue turned and
nothing else** — accent and soft fill built to the default's own luminance in both schemes — and
every contrast measured on `deep`/`sky` carries over to within hex rounding: 8.41–8.44 on a card
in light, 6.59–6.63 in dark, **1.85–1.86 / 1.82–1.83 from `emphasis`**, soft fills 1.30 above the
dark card. Luminance is the channel the emphasis rule is about, because it is the one every kind
of colour vision keeps.

**What limits the hues is the three state colours.** Scanned every 5° of OKLCH hue, only
**225–345°** keeps CIEDE2000 20 from correct green, wrong red and the flame, and, under protan,
deutan and tritan simulation, at least the separation the default itself keeps (10, against green
in dark). Green, teal, gold, orange and red all fail — which is why the old **Teal** and **Moss**
did not come back: both sat under ΔE 20 from correct-answer green and at **3–7** for a colour-blind
student, and Teal's light accent was 1.23 from `emphasis`. Blues under ~270° pass and look like the
default, so the three sold — **Violet, Plum, Berry** at OKLCH hue 282 / 308 / 332, chroma 0.16 —
are spaced across what is left: 13–37 from the default and at least 8.4 from one another.
`theme.blue` and `theme.plum` keep their old ids; a student who bought Teal or Moss owns Violet or
Berry instead and is switched to it if it was in use (`AccentTheme.retiredItemIDs`).
`Scripts/check_themes.py` re-measures all of it from the Swift and the palette, so a later tweak
to either cannot quietly break a theme. **The widget does not follow the theme** — its accent is
fixed in `WidgetPalette`, and carrying the theme across needs a snapshot field in both copies.

**Then every colour of the rainbow and Monotone were asked for, and the four warm ones are in
with a rule attached.** Ten themes now: Classic, **Red, Orange, Yellow, Green**, Indigo, Violet,
Plum, Berry and **Monotone**. The contrast rules above still bind all ten (4.5 on a card, the page
and its own soft fill; page ink on a filled accent; the soft step), and the emphasis rule is now
*either* 1.6:1 in luminance *or* CIEDE2000 20 in the worst colour-blind simulation, which is what
lets a red sit near royal in brightness and still be told apart from it.

**The warm four sit on colours that already mean something, and no hue in their families avoids
it.** Scanned: the best red is ΔE 9 from wrong-answer red in dark, the best orange **5** from the
streak flame, yellow 20 from the flame, green 15 from correct — and **1.1–3.4** for a colour-blind
student, where the default keeps 10. The damage would have been concrete, because **the accent is a
grade**: the 65–85% band on every score, a roleplay 4, `proficient` mastery, medium difficulty, a
chosen answer before it is marked, answered cells in an exam and the day's goal met all drew in it.
A red theme would show a 70% in nearly the red a failing score gets; a green one would make a
chosen answer look correct before it was submitted.

**So those four keep marking in the default blue.** `AccentTheme.keepsMarksDefault` declares them
and `Palette.markAccent` / `markAccentSoft` is what every marking site reads — the answer row, the
day arc's goal-met tint, the five score-band functions, the roleplay 4, `Difficulty.medium`,
`MasteryBand.proficient` and the exam navigator's answered cells. The theme colours everything
else. `check_themes.py` fails a theme that sits near a state colour **without** declaring it, and
fails any of those sites reading `Palette.accent` directly; both guards were proved by breaking
them. The Shop row says "Scores and chosen answers stay muted" (it said "stay blue" until the
palette pass below) and the preview draws the selected answer in the colour the theme really marks with.

Two limits of the physics rather than of the choice: **Yellow is a dark gold in light mode**, because
yellow text cannot be bright on a light card and still read at 4.5; and the purples are spaced at
OKLCH hue 266 / 288 / 312 / 334 against the default's ~250, which leaves **Indigo 7.6 from Classic**,
the closest pair. **Monotone** is near-black in light and pale grey in dark — ink rather than a
colour, so its links sit closer to body text on purpose. Teal owners now get Green and Clay owners
Orange, the nearest of what is sold. (1.0 sold **Clay**, a warm orange `#B4531F`, not an olive
"Moss"; this brief said Moss for a while and the code mapped Clay to Yellow until the 2.0 audit.)

**Then the themes were reported as disjointed, and they were: a theme was one colour on a blue
app.** Only `accent` and `accentSoft` moved. The page, the cards, the chips, dark mode's text, the
strokes, `emphasis`, the metal, the coin and the Aurora pools all stayed Classic's blue, and the
four warm themes marked answers and scores in Classic's blue on purpose. So the Red theme was a
red button on navy cards under pale-blue text, beside a blue flag and a blue coin.

**A theme is now the whole palette, turned.** Every colour that follows the theme is written as
`themed(0x…)` or `themedQuiet(0x…)` around Classic's hex, and `Scripts/make_theme_table.py` turns
each one to the theme's hue in OKLCH (by the angle the theme's accent sits from Classic's) and
then **solves its lightness so the WCAG luminance is unchanged**. Every contrast figure in this
section is a ratio of luminances, so everything measured on Classic holds in every theme without
being re-derived. Where a turned colour leaves sRGB, chroma gives way, never lightness. The output
is `Core/ThemeTable.swift`, one `static let` table per theme (built once, since every palette role
reads one). **It is generated, so never edit it**: add a `themed(…)` colour, run the script, and
`check_themes.py` fails until you do. A hex missing from the table comes back unchanged, so a
forgotten regeneration stays blue rather than breaking.

The roles live on `AccentTheme` in `DesignSystem.swift` and `Palette` forwards them, so the Shop
preview can draw a theme that is not the student's. It is now a small screen in that theme's
palette, not an accent on the current one. Monotone takes every chroma to zero, which is the old
neutral greys. The state colours, the flame, the wallet leather and the bank-card finishes do not
follow, because they are states or objects. **Nor does the widget**: its palette is fixed in
`WidgetPalette`, and following the theme would need a snapshot field in both copies.

**The warm four mark in slate now, not in Classic's blue.** Their `emphasis`, marks and coin go
through `themedQuiet`, which in a `mutesMarks` theme (renamed from `keepsMarksDefault`) gives
slate: hue 250 at 0.03 chroma, which is Classic's blue with nearly all its colour taken out. That
was scanned rather than picked, and the first attempt failed. A dusty version of each theme's own
hue at 0.035 chroma was built first, and `check_themes.py` failed it in five places: in light
mode, red, orange and yellow `emphasis` sat 1.22–1.48 from the accent with 11.7–16.0 colour-blind
separation, and green's and red's sat on correct and wrong for a colour-blind student (4.0 and
7.0 against Classic's 9). Scanning every hue at chroma 0–0.12 at royal's luminance showed **no
warm hue and no pure grey works in red and yellow light mode**. Only hues from about 210 to 330
pass, and a cool grey at 0.03 passes in all four themes, both schemes. So flags are slate, the
coin is silver, and a 72% is slate rather than a grade's colour.

`check_themes.py` measures every theme on its own turned palette now. It also fails if a surface
or text role drifts more than 1.02 in luminance from Classic, if `emphasis` or a muted mark lands
near a state colour, or if the table is out of date. **Never on a device**: the surfaces were
judged from rendered swatches, and the app itself has not been seen in any of the new palettes.

`MetalTone.gold` is deleted — nothing referenced it, and the gold on screen was
a generated image rather than that ramp.

**The feature cards' art is now vector, and the PNGs are gone.** They were
generated blooms standing in for the reference's blurred photograph, and they
failed twice: they read as random smudges, and being raster they could not
answer the colour scheme — in light mode two near-black slabs sat on a pale blue
page. `CardArt` is three flat stops on a diagonal plus the card's own glyph,
oversized and bled off the corner at 11% white. Light comes from the top-right,
matching `MetalTone`'s specular, and the darkest stop is at the bottom where the
label sits, so the gradient does the scrim's job too. White on the bottom stop
is 9.38:1 and 15.76:1, the 70% eyebrow clears 5.48:1, the two cards differ
1.82:1 at their top stop, and each travels 3.39x and 3.12x — under about 2x a
three-stop gradient reads as a flat fill. `Scripts/make_card_art.py` and both
imagesets are deleted.

**Four copies of this palette exist and three do not import the app**: the app,
`DECAStudyWidget/WidgetShared.swift`, `web/app.css`, and the `gh-pages` privacy
page. The first three moved in this commit. The fourth is still the old neutral
monochrome, because it lives on a published branch nothing has pushed to.

**2. There was a diamond motif, and it is gone.** Removed on request. It was a
rounded-corner diamond spent as punctuation — the bullet in `SectionHeader`, the
break in `RuledHeading`, a mark under the live pane in `AppTabBar`, and the head
of the progress fill on the focus card and in a practice session. All five call
sites are reverted and `DecaMarks.swift` is now `ClusterPlate.swift`, holding
only the circular badge, which was never a diamond.

**The rule that governed it is worth keeping, because it is the trademark
posture in one line: punctuation, never identity.**

- **Never four diamonds arranged into a larger diamond.** That composition is
  DECA's registered mark. A single diamond is generic geometry that predates
  every organisation using it; the four-point arrangement is the logo.
- **Never in an emblem slot.** A mark stops being punctuation the moment it is
  the biggest thing on a card and sits where a logo sits. That is why the badge
  on the focus card and the competition strip is `ClusterPlate` — a plain circle
  carrying the *cluster's own* SF Symbol. A 48pt diamond was built for that slot
  first and replaced, because it read as an emblem somebody had designed.
- Small, and repeated in quiet places, or not at all.

**`ClusterPlate`'s glyph now sits on a fixed field, and the metal is a bezel around
it.** Reported as a badge you could not make out, and it was: the glyph was drawn
straight onto the ramp in `Palette.canvas`, on the reasoning that the ground colour
reads against either tone. It does not, and **the rotation is what makes it not** —
`.steel` runs `#0A1726` to `#EAF3FB` in light and `#030A12` to `#BFDBF2` in dark, so
every stop passes under the glyph once per fourteen-second turn. Measured against all
eight stops, the glyph swings **1.05 to 15.02** in light and **1.06 to 14.63** in
dark, four of the eight under 2.1 — so for roughly half of every rotation it was not
there, and cycling in and out is worse than being uniformly dim because the eye keeps
re-finding it.

**No colour could have fixed it, and that is the part worth keeping.** The ramp spans
16.08:1 and 13.85:1, so the best flat grey that exists bottoms out at **1.77 and
1.63** — searched rather than assumed. A glyph on a gradient that wide has no colour
to be; it needs a ground. `textPrimary` on `canvas` is **17.48:1 in both schemes** and
it is the same at every moment of the turn.

The field is **0.70 of the plate and the glyph 0.36**, down from 0.42. The glyph is
smaller and enormously more visible, which is the right trade at 1.05:1. 0.70 leaves
the metal a 6pt ring at 40 and 7.2 at 48, still wide enough to read as the object
rather than as a rim round a button, and the geometry is pinned to the widest cluster
symbol: `chart.line.uptrend.xyaxis` is about 1.35 wide to 1 tall, so a centred glyph
needs `F ≤ 0.595 D` and 0.36 against 0.416 leaves 13.6%. The inset ring runs black at
the top-trailing against the bezel's white, because this face is set *into* the metal.
It also settles something quietly odd — a glyph lying on a spinning disc and not
spinning with it. A bezel turning around a still face is a watch, and reads as one.

**Three materials were lit from the wrong side, and one of them lit itself from both.**
§5a fixes the light at the top-right for every material in the app, and a sweep for
static lit-edge gradients running `.topLeading` found: `ClusterPlate`'s bezel, on the
one object the home screen opens with, inches from a `DayArc` and a `CardArt` lit the
other way; `MetalOrb`'s polished edge *and* its specular, which was offset `-0.17` in
x; and — the §8.60 case — `WidgetGlass.sheen`, whose white highlight started
`.topLeading` while its own accent pool three lines below was centred `.topTrailing`,
so one function lit the same two inches of glass from both sides. All four corrected.
`MetalOrb` is uncalled and was fixed anyway: a dormant component comes back carrying
whatever it was left with.

**What was deliberately not touched**, because it is a different thing wearing the same
API: the achievement and celebration badges' shine sweeps, which *travel*, so their
`.topLeading` is a direction of motion rather than a light source; `MetalTone.glyph`'s
ramp on the tab bar, whose read §5a measured; and the intro wordmark's fill. A diagonal
gradient is only a light source when it is drawing an edge.

One consequence to know: **the tab bar's selection signal is now
fill-against-outline plus the steel gradient, with nothing coloured.** That is
a shape signal, and two book glyphs differing only in whether the middle is
solid is a slower read than a coloured mark only one pane has. Worth watching
if the bar ever feels hard to scan.

**3. The competition is on the home screen.** `CompetitionStrip` replaced
`EventTag`. The catalogue models `regional` and `provincial` components
separately for all 50 events precisely so the app can tell a student that their
event advances out of regionals on a cluster exam and does not present until
provincials — and `formatSummary` had exactly one reader, the event picker.
Study's mode grid is now grouped **Exam** and **Roleplay**, which are the
components that strip names, so the grid answers the strip. That is not the
return of the old segments: those were three tabs of four fixed slots and the
slot count drove the content; these are two plain headed groups of whatever they
contain, both even, nothing behind a control.

**4. The vocabulary is the competition's.** "Mock Exams" → **Cluster Exam**,
which is what the paper is called on the day and on the score report.

**That rename reached one string and stopped, and the gap was visible.** Study's
card said "Cluster exam" and pushed a screen whose `ScreenHeader` said "Mock
exams", over a button reading "Start mock exam". Every user-visible string is
now renamed — the header, the empty state, the two `NextStepAction` routes from
a finished practice session, the erase warning, the cluster-switch explainer,
the AI-unavailable copy, and the three exam achievements (`First cluster exam`,
`80% exam score`, `90% exam score`). `git grep '"[^"]*[Mm]ock [Ee]xam'` outside
`Data/Questions/` should return comments only. Type names, entity names and
`MockExamService` are untouched: the rename was the student's vocabulary, not
the code's.
`MasteryBand`'s titles moved from the generic school ladder to the words a judge
writes: Below / Meets / Exceeds expectations. Thresholds, colours and every
conditional reading a band are untouched — only the titles moved.

Two guards came with that rename, and both matter more than the rename does:

- **The bottom band is deliberately not the rubric's.** DECA's lowest level is
  "Little/No Value", which a judge says about one performance on one day. An app
  says it about you, in your own room. §6a's rule is that nothing aimed at the
  student is ever harsher than concern, so it is "Needs work".
- **`MasteryBand.title(score:answered:)` exists because the rename exposed a
  real mismatch.** Mastery ramps with repetitions rather than tracking raw
  accuracy, so one correct answer sits near 0.55 and the focus card read
  "1 of 1 correct · Below expectations" — the score right, the sentence wrong.
  Under four answers there is no band worth naming and it says "Just started".
  All three render sites go through it; `from(score:)` is untouched so every bar
  colour and sort still sees the real value.

**The disclaimer now leads with non-affiliation**, worded verbatim from
`PrivacyPolicy.swift` so the two cannot drift. It used to disclaim only the
questions' provenance, which was the whole exposure when the app was neutral
grey. The app now carries DECA's colours, its vocabulary and a strip that reads
like a competition credential — none of it DECA's to own, all of it adding up to
a stronger impression of officialness than a sentence about questions answers.
§9 item 3 still tracks the app name as the open thread.

---

## 5b. Accessibility, and the three objects the same pass left behind

Two threads, done together because they kept running into each other: a systemic
accessibility pass, and three pieces of the interface that were drawn wrong and only
showed it once someone looked.

### The gate, and why it is the whole reason this was safe

**Every layout change is behind `dynamicTypeSize.isAccessibilitySize`, and nothing in
the measured range moved.**

§5 and §6 prove the shipped geometry to **134%** Dynamic Type — the header states
holding one line on an iPhone 8's 339pt, the arc's ink clearing its stroke by 0.9pt.
134% is `.xxxLarge`, the **top of the non-accessibility range**. So the layout is
measured up to XXXL and unmeasured above it, and §3 rules out the Simulator, which
means it cannot be re-measured here. Below AX1 every helper below is a no-op and the
rendering is byte-identical to what shipped; at AX1 and above, where body text runs to
310% and nothing was ever measured, a relaxed variant takes over.

If a fix ever seems to require changing something at default type, the fix is wrong.

### `Core/Accessibility.swift`

Six things, built so a change lands once rather than sixty times:

- `hitTarget(_:)` — grows the touch box without touching the ink. `.contentShape` is
  the load-bearing half; a `.frame` alone leaves the hit region on the rendered content
  and the new corners stay dead. Applied to the **label inside** a `Button`.
- `decorative()` — `accessibilityHidden(true)`, for symbols a `.combine` parent would
  otherwise read aloud after the label.
- `relaxedFrame(height:)` — a fixed height below AX, a floor above it. 15 sites.
- `axLineLimit(_:)` / `axScale(_:)` — lift a line clamp and raise a shrink floor at AX.
  6 and 15 sites.
- `AXGate` — reads `dynamicTypeSize` once and hands the answer to a builder, because a
  plain `@Environment` read cannot live in a `View` extension.
- `AdaptiveStack` — an `HStack` below AX, a `VStack` above. **`AnyLayout`, not an
  `if`**: a conditional swaps one view for another and SwiftUI treats them as different
  views, which would tear `AppSegmentedPicker`'s `matchedGeometryEffect` capsule.

### What the pass actually found

Four real defects, not polish:

- **`TiltCard` exposed no button trait and no action** while handling taps, so the
  achievement rows advertised "tap to replay" and did nothing under VoiceOver. §8.39 is
  the record of that same tap shipping broken once for sighted users; it had been broken
  for VoiceOver the whole time, for a different reason.
- **The mock-exam navigator spoke "Answered"/"Not answered" and nothing else**, so a
  flagged blank question and an ordinary blank one were the same cell — in a timed exam,
  in the grid a student uses to find what they set aside.
- **`textTertiary` fails 4.5:1 everywhere** — 2.71/3.21 on a card, 2.24/2.10 on a chip.
  That is a contrast failure at the *default* setting, not only under Increase Contrast.
- **14 controls under 44pt**, mostly bookmark and expand buttons at 30×30.

Three system settings the app had never read — `accessibilityDifferentiateWithoutColor`,
`colorSchemeContrast` and `legibilityWeight` were zero occurrences across both targets.
Reduce Motion, by contrast, was already comprehensive (182 references, 38 files) and was
not touched.

**Increase Contrast turned out to be nearly free**, and the reason is worth keeping:
`Color(lightHex:darkHex:)` is already a `UIColor(dynamicProvider:)`, and the trait
collection it receives carries `accessibilityContrast` beside `userInterfaceStyle`. One
initialiser with optional increased variants defaulting to the base values reaches every
`Palette` role with zero call-site edits. Two roles opt in, measured against `card` and
`cardSunken`; **the base values are untouched**, because they are what §5a measured.

**Reduce Transparency was similarly cheap** — `appCanvas()` applies `GrainOverlay` and
`AmbientTexture` in one place, so two environment reads cover all 28 screens.

### The three objects

**`CoinFace`** (`Components/CoinFace.swift`) — the credits were a filled circle, and the
thing a student earns by answering questions should read as money. Four cues, in the
order they turned out to matter: **relief** (a star struck into the face — it does more
than the other three together; a blank disc read as a bead at every size however it was
lit), a **milled edge** as a dashed stroke rather than N rotated ticks, a **rim line**
inset 13% of the diameter, and a **flat face**. Two earlier passes lit the face like a
sphere and read as a volume knob and then a bead; a coin face is near-uniform and the
lift toward the light is deliberately shallow. `MetalTone.coin` is a new ramp off
`emphasis` for the teeth and rim — **not §5a's deleted gold returning**: `emphasis` is
the role gold used to hold, and rendering a role as metal is the carve-out §5a grants.

The figure moved **out** of the disc and sits beside the coin. A struck coin with a
number printed across it reads as a token with a number on it — and the old arrangement
was already broken at four digits, where a `minWidth: 28` frame grew and the inscribed
`Circle` behind it did not.

**`MetalSheen` rewritten** — it was literally a rectangle. A `LinearGradient` that faded
left and right, given the full height of the button with square ends, then rotated 16°,
so what swept across was two hard diagonal edges. **The fix is the vertical mask and it
is the whole fix**: light does not have edges, and fading on all four sides turns the
band into a lens. Two layers now — a narrow hot core inside a wide dim halo, at 0.17 and
0.44 of the width, picked by rendering three pairs (0.13 reads as a scratch, 0.22 washes
out). See §8.49 for the pause that was documented and never happened.

**`ThinkingMatrix`** (`Components/ThinkingMatrix.swift`) — a dot field on every AI
wait, replacing `ProgressView()`, which was a **system-drawn control in three places**
and therefore a live §2.6 violation. Written for Glass rather than ported: an earlier
version was a port of an open-source loader whose licence turned out to be proprietary,
and none of that timing survives. The dots **arrive rather than fade**, springing past
their size and settling, because §5 spent a pass pulling damping down so the eye actually
sees things land — that part is the app's and it is what separates this from the genre,
where dot loaders animate opacity alone.

**It ripples out from the centre, and it used to travel corner to corner.** The original
argument was the light axis — §5a fixes the light at the top-right, so a wave out of the
middle would be a second light source. That was **changed on request** to match "Core
Echo" from the dot-matrix set at `dotmatrix.zzzzshawn.cloud`, and the argument does not
survive the change: the dots are one flat tint and never take a specular, so nothing in
the matrix reads as lit from anywhere. What travels is a wave in the surface, which a
light axis has no claim on — and the light still falls top-right on every *material* in
the app, which is where that rule actually applies.

The brightness curve is that loader's, read off its source rather than eyeballed: full at
34% of the cycle, back to a mid level at 60%, then a decay.
**That mid stop is the whole character** — a dot falling straight to the floor is a pulse;
dropping to a third and drifting down leaves an afterglow behind the wavefront, so the
ripple has a trail rather than an edge. Two other numbers are the app's: the cycle is
**0.82s rather than the reference's 0.703**, because 0.34 × 0.82 is 0.279s and that is
where `Motion.pop` and `Motion.bubble` put a small thing landing; and the floor is **0.10
rather than 0.0375**, because between ripples the field still has to read as dots.

**The ring spacing is not the reference's, and copying it was a mistake worth recording.**
At its 13.4% the wave crosses the grid in a quarter of the cycle and the rest is a wait —
measured, **354ms of every 820 with no dot above 0.6**, a pause longer than the ripple
before it. The student reported it as not running smoothly, which is exactly right. The
rings are now **a third of the cycle apart**, the only spacing where three of them sit
evenly around a loop: the next wave leaves the centre as the last reaches the corners, the
longest gap with nothing lit falls to **28ms**, and total light swings 2.2x across the
cycle instead of 5.4x. Scanned 0.20 → 0.35 to confirm a third is the minimum.

Sampled rather than eyeballed (§8.55): the scale peaks at **1.100 at 73% of the rise** and
is exactly 1.000 at the top. The overshoot is `sin²(πu)` rather than `sin(πu)` — see §8.58.

**The arrangement is a circle cut out of a uniform grid**, which is what a dot matrix has always
meant by a circle: five across, every cell outside the radius dropped, so the rows run
**3·5·5·5·3** — 21 dots on the same square lattice the 3×3 used. Asked for in those words, after
two wrong answers that are worth keeping because both looked reasonable. A core with one ring of
eight is the obvious circle and leaves **two** shells; a dot is above half brightness for 30% of
its cycle, so two cover 60% of the loop and **164ms of every 820 has nothing lit** — the exact
stutter the paragraph above spent a commit removing. A hexagonal packing of three shells loops
correctly and is not a grid.

**The mask and the shells are one piece of arithmetic**, which is the part worth not undoing. On
a square lattice `x² + y²` is an integer: it takes 0, 1, 2, 4, 5 and then 8 at the corners, so a
cell's rank among those five *is* its shell, and a cell with no rank is not drawn. The circle and
the wave cannot disagree, because they are the same lookup.

Five shells is also why this loop is airtight. §8.59's rule is one shell per 1/N of the cycle, and
at five the wave never leaves the field: **0% of the cycle with nothing lit**, against 10% at
three, with total light swinging 1.66x rather than 2.07x. The dot is 0.163 of the box, which puts
the gap at 0.28 of a dot — where the 3×3 had it — and 21 smaller dots in a 20pt box carry **98%**
of the old nine's ink. The default size went **18 → 20** when the arrangement stopped being square.

It is on all six AI waits. **The one indicator deliberately left alone** is the local
model download in `LocalAICoachCard` — that is 770MB with a byte count and a percentage,
and a determinate bar beats an indeterminate matrix wherever the duration is knowable.

### The appearance default, and why it was not a one-line fix

**Corrected by the 2.0 audit, and the correction is the point of this paragraph.** The
premise below was wrong: the shipped 1.0 (`v10-submitted`) fell back to **`.system`**, not
`.dark`, and never wrote the key unless the picker was touched. The "keep existing installs on
dark" branch therefore flipped every light-mode upgrader who never chose to dark. The fallback is
now `.system` for everyone. Onboarding still asks, defaulting to System, and `finish()` still
writes the choice explicitly (§8.52). **Check the tag before designing a migration around what
an old build did** — `git show v10-submitted:<path>` would have caught this.

What the paragraph used to say, for the record: the app defaulted a fresh install to `.dark`,
**`appearanceRaw` is assigned in `init`, which does not fire `didSet`**, so it is never written
until someone picks a theme, and flipping the default would have flipped every existing student
who never chose. The `didSet` fact is true; the `.dark` history was not.

## 5c. The accessibility switches the student owns

§5b made the app *answer* six iOS settings and then never mentioned it. Two things were missing
and both were reported as one question — what happened to the accessibility work:

- **The app never said it was doing any of it.** A student could not find out what Glass honoured
  without changing an iOS setting and watching for a difference.
- **There was no way to turn one on for Glass alone.** Wanting calmer motion in a study app at
  11pm is not the same as wanting a calmer phone, and the app forced the second to get the first.

**`Core/AccessibilityPreferences.swift` is the whole mechanism**, and it exists in that shape
because the obvious implementation is not available — see §8.61. Five things the student owns:

| Switch | What it reaches |
|---|---|
| Text size — System / Larger / Largest | A **floor** under Dynamic Type, never a size |
| Reduce motion | The 38 files reading the resolved key |
| Mark the exam grid with symbols | The cluster exam's navigator grid and its legend only; charts and answer choices always draw shapes. Renamed from "Mark charts with symbols" in the 2.0 audit because the copy promised more than the code did |
| Plain background | `AmbientTexture` — grain and pools — and `DayArc`'s glass |
| Bigger tap targets | `hitTarget()`, 44 → `Metrics.rowMinHeight` (56) |

**Three rules hold it together.**

**Resolution is `or`, never `and`.** A student who set Reduce Motion system-wide gets reduced
motion in Glass whatever this screen says. The system setting is a statement about the person, not
about one app's preferences, and an app switch that could countermand it would be a bug with a
label on it.

**The text size is a floor, not a size.** `.dynamicTypeSize(.xLarge...)` raises anyone below
xLarge and leaves everyone above alone; a fixed size would have *shrunk* text for a student whose
iOS setting was already larger. `.largest` is `.xxxLarge` — 134%, the top of the range §5 measured
— rather than a number picked for the word.

**The second half of the screen is read-only on purpose.** It reports the live state of the six
iOS settings the app honours and offers no control over them. An app-side copy of Reduce Motion
would be a second source of truth for a fact the app does not own, wrong the moment the real one
changed.

**A student who touches nothing renders byte-identically to before**: every default resolves to
the system value, the tap target stays 44, and the type floor is `.xSmall` — the bottom of
`DynamicTypeSize`, so the clamp contains every size and changes nothing. That is the same gate
§5b was built on, applied to a different axis.

**The floor is applied unconditionally, and that is load-bearing rather than tidy.** The first
version skipped the modifier entirely for `.system`, which put a `@ViewBuilder` if/else directly
above `RootView` — and switching branches destroys every `@State` beneath it (§8.66). Changing
the text size therefore restarted onboarding at the prologue. `.system` has to resolve to a real
`DynamicTypeSize` rather than to a missing modifier; `AppTextSize.floor` is non-optional for that
reason alone.

**Onboarding asks in chapter V**, before the reminders chapter, and every control writes straight
through to `UserSettings` the way the appearance picker already did — so flipping a switch is its
own preview.

**One copy defect was caught by checking rather than by writing carefully**: the first draft said
the symbols switch put "a tick or a cross beside every correct and wrong answer". It does not —
`AnswerChoiceButton` draws those unconditionally, and the switch reaches charts and grids. Shipping
copy that promises a behaviour the code does not have is worse than shipping no switch. **Grep what
a setting actually reaches before writing the sentence that describes it.**

### The `apple` skill

`~/.claude/skills/apple/` — all 173 HIG pages fetched, condensed and cross-linked, with
`references/specs.md` for figures and `references/checklist.md` for a review pass.
Invoke with `/apple`. It is outside this repo, so a fresh machine will not have it.

---

## 6. Feature inventory

**Study (home)** — **the reference's browse screen.** A centred "Study" title, the day as a
single line (`GoalLine`: a glyph, the figure in the accent, the target in plain text) over one
grey standing line and a compact streak badge, then a row of filter chips, then an eight-card
grid two up. (There was a search field **with no box around it** between the two; the 2.0 audit
removed it because it threw away what was typed, and the Library, which has no search, is reached
from its card.)

`BrowseCard` is the unit: a square `cardSunken` plate at 24pt radius with the mode's glyph at 42%
of its width, a 38pt circular button overhanging the bottom-right corner, and the caption *below*
the plate rather than inside it. The corner button keeps the old affordance rule — **a count means
it launches, a chevron means it navigates** — and a count of zero falls back to the chevron rather
than drawing a `0`.

Eight cards, because an odd count strands a square beside a gap. The eighth slot is **Quick Think
where the event scores a roleplay and the Library where it does not**: Quick Think used to launch
from the second goal row and had no other door, while the Library is still reached by submitting
the search field.

**`DailyProgressHero` opens the screen, and the arc is back.** `TodayPanel` cut it once, on the
argument that its 240pt bought a grid starting above the fold; the note left behind called the arc
"a real object and genuinely missed". That trade is off — a study app's home screen should open on
the day, and the grid is one scroll away rather than gone.

It replaced **three renderings of one number**: a `GoalLine` near the top, the Streak feature card,
and a `TrackStatCard` at the bottom reading "Questions today · 1 of 10" over a bar. None was big
enough to answer "how am I doing".

Four things about it are decisions rather than layout:

- **It does not carry the streak.** That is a different timescale — a run of days, not today — and
  it has its own line directly beneath. The three figures under the arc are all today's: Correct,
  Accuracy, Quick Think. Adjacent is not the same as merged, and the rule survives the feature
  cards that used to hold the streak.
- **Both goals feed one sweep, weighted 0.8 / 0.2**, not averaged. Ten questions is most of a day's
  work and one Quick Think is not half of it; an even split filled the arc to the midpoint on a day
  with nothing else done.
- **The dial needs 10pt of bottom padding** because `DayArc` crops to its radius rather than
  clipping, so its round caps paint about half a line width *below* the frame it reports. Without
  it the stack's gap is really half of it and the figures row sits under the caps. The arc and the
  figure are both settled on the digits' *ink* rather than their line box — a 62pt Instrument
  Serif line box is 80.6pt and the "3" is 45.8 of it, so the box overstates the collision every
  time and will send you chasing one that is not there. The glass and the glow are all multiples
  of `lineWidth`, so it follows the diameter rather than staying put.

- **The whole hero was scaled up on request, and every figure below is re-derived rather than
  inherited.** Arc **256 → 296** with the band **17 → 19** (19/296 against 17/256, so the dial does
  not read as a thinner ring on a bigger circle), the figure **62 → 76**, the status **30 → 44**,
  the three figure labels **13 → 16** and their values **20 → 26**, the divider **32 → 40**, and
  the button **52 → 60** (later **72**, asked for as taller). The block grows **70.5pt, +20.1%**.

  **The clearance improved rather than being spent**, which is the part worth checking before
  touching it again: the figure's ink against the arc's inner edge goes **27.0 → 30.8 at default
  type, 19.8 → 23.6 at 134% and 12.9 → 16.8 at the ~166% one report came from**, and even the
  three-digit worst case goes 10.0 → 12.9 at 166%. Growing the arc adds to the inner radius faster
  than a 22% larger numeral adds to its own diagonal, so the two do not trade against each other
  the way they look like they should. 296 leaves **19.5pt either side** of a 375pt phone's content.

  **§5's "40pt is not a margin" does not apply to the status line and never did.** That figure was
  derived on **Area Inktrap**, and §5 says in the same breath that a new display face needs the
  ladder re-derived rather than inherited. Measured on the face that actually ships, the widest
  state — "Nearly there" — is **245.3pt at 44pt and 134% on an iPhone 8's 335pt of content, with
  89.7pt to spare**. `appLargeTitle` is the ladder's own top role, so the status still scales with
  Dynamic Type; an `appDisplay` at the same size would not.

  The one place a size was taken to its limit is the figure labels: "Quick Think" at `appCallout`
  measures **113.9pt against a 111pt column** at 134% on the smallest phone, so it shrinks to 0.97
  in that single case — well inside the `minimumScaleFactor(0.8)` that was already there.

- **The practice button carries a turning metal band, and where it sits is a measurement.**
  `RotatingMetalBorder` is `ClusterPlate`'s bezel on a shape that is not a circle, and it
  **straddles the capsule's edge rather than sitting inside it**. §5a measured what a 16:1 ramp
  does on a single ground — `.steel` came out at 1.01 against the tab bar's pill, so the glyph had
  holes in it — and the same band on this button's fill measures **1.16 in light and 1.19 in dark**
  at its worst stop, with three of eight stops under 1.6. No placement on one ground fixes that,
  because the ramp spans more of the range than any one ground can contrast with.

  **Two grounds fix it.** A button's fill and the canvas sit **17.48:1 apart** in both schemes, so
  a band drawn on the boundary is always read against one side or the other: across all eight
  stops the worst point of a full turn becomes **6.50 in light and 4.18 in dark**. The negative
  padding inside the component is what places it there — it grows the border's own frame by half
  the line width on every side, so `strokeBorder` lands centred on the edge and is never clipped.
  As an overlay it costs no layout, and Reduce Motion stops the turn.

  **Superseded, and the new placement is unmeasured.** The band now sits *inside* the button face
  at 3pt and 0.72 opacity, with the lit rim drawn over it (`a8bc787`). That is a single ground again,
  which is the case the two paragraphs above measured at **1.16 / 1.19** at the worst stop at full
  opacity; nobody has re-measured it at 0.72. If the band reads as fading in and out on a phone,
  this is why, and the straddling version is the one in `v15-scenario-bank`.

  `PrimaryButton` gained `minHeight` and `metalBorder`, both defaulted, so the other **34** call
  sites are untouched. Its sheen and rim now take their corner radius from `minHeight / 2` rather
  than a hard-coded 26, which is the same 26 at the default height and the right 30 at the hero's.

- **The figure-to-caption gap is `spacing: 0` and the ink gap is still 24pt**, because the spacing
  value is not the gap. A 62pt Instrument Serif line box is 80.6 and the digit is 45.8 of it, so
  the descender space alone puts 19pt under the figure before anything is added. At `spacing: 5`
  the figure sat **29pt** off its own caption — the same line-box trap the streak row had at
  `spacing: 0`, at a different scale. §6 had opened this from 1 to 5 on the argument that one point
  read as one lump; that argument was about the *number*, and the number was never the gap.

  It also buys 5pt of clearance to the arch at every text size, because the stack is bottom-aligned
  and a shorter stack starts lower: **15.7 → 20.7 at default type, 8.2 → 13.2 at 134%, 1.2 → 6.2**
  at the ~166% one report came from.

- **The clearance still degrades with text size, and that is now a known limit rather than an
  unknown one.** `appDisplay` is `fixedSize` and `.appCallout` is not, so every step of Dynamic Type
  grows the caption and — bottom-aligned — pushes the figure up toward the arc. Top-aligning the
  stack fixes it outright and holds the clearance at one value from xSmall to AX5; **it was built,
  and taken back out on request** because it changes the composition (the block grows downward and
  the caption drops away from the figure). The numbers are above if it is ever wanted again.

  **The figures this paragraph used to carry were wrong**, which is worth knowing before trusting
  any of them: it claimed 20.3 at default and 12.9 at 134%, and the arithmetic gives 15.7 and 8.2.
  A measurement that nothing re-derives drifts, and this one had drifted about a collision a
  student could see.

Measured, because a dial whose fill you cannot find is not a dial: fill against track is
**2.30:1 in dark and 3.66:1 in light**, both well clear of the ~1.3 where two blocks of one hue
stop separating. **That read is the one that matters and losing the card did not touch it**, since
fill and track move together. **The track was 1.12 against the light canvas and that was too soft — the dial had no visible
extent.** Reported as hard to see in light mode, and 1.12 is under the ~1.3 where two blocks of one
hue stop separating at all: you saw a coloured stroke floating with nothing behind it and no sense
of how far the day had left to run. §5's "the dial's full extent is implied by the shape" was the
argument for it, and half a ring does not imply its own end well enough to carry that.

**One value could not serve both schemes, which is why this is now `Palette.dialTrack` rather than
`cardSunken`.** In light the fill is *darker* than the track, so darkening the track lifts it off
the canvas and pushes it toward the fill; in dark the fill is lighter and the same move does the
reverse. §5's standing warning — **do not darken the track to win back that ground contrast** — is
about **dark**, where `strokeStrong` and `inactive` both cut fill-against-track to 1.57 and 1.78.
Dark is untouched at 1.75 and keeps `cardSunken`'s value. Light is `#97B8DA`: **1.47 against the
canvas, 1.31x what it was**, with the worst fill-against-track still **2.41** against the 2.08
floor. Scanned rather than picked, because the body is the tint at 0.85 *over* the track, so
darkening the track darkens the fill too and part of every gain cancels.

**The band is glass at half strength over a light bloom** — **six** strokes and one blur: a blurred
copy underneath for the glow, a translucent body, the light it gathers toward the top-right, a dark
core where you are looking through the material, and a lit rim on each of the two surfaces. No
shader in any of it.

**There is a real system texture and the track now uses it.** `Material` is a `ShapeStyle` and has
been since iOS 15, so it strokes a path — verified against this target rather than assumed. It is
not Liquid Glass: `glassEffect(_:in:)` is **iOS 26** against the 16.4 floor, and the HIG keeps that
material out of the content layer anyway. `.ultraThinMaterial` is the glass texture this deployment
target can actually have, and unlike a painted translucency it frosts the ambient ground behind the
dial, which is the one thing back there with any variation in it.

**It rides the solid rather than replacing it, and that is a measurement.** A light material on a
light canvas is a white veil: modelled at 0.55 it lands `#F1F6FB`, **1.11 against the canvas** —
worse than the 1.12 that was the defect in the first place. So the solid carries the contrast and
the material is bounded at **0.35**, where the composite still reads 1.47 with the worst
fill-against-track at 2.41. Three solids against three opacities were scanned; that is the first
pairing clearing both. **The exact rendering is a system effect and cannot be measured off a
device** — the bound is set so a material lighter than modelled still leaves the channel above 1.3,
and it belongs on §9's list. Reduce Transparency drops it outright. The Metal toolchain is absent on this
install so a `.metal` file is a build failure (§5), and `colorEffect` is iOS 17 against a 16.4
floor, so this is what is left — and it is what an iPhone 8 can afford. **Half strength is measured
rather than picked**: translucency is the whole trick and it is also the thing the fill cannot
spend, because the fill is drawn over the track and every point of alpha pulls the two together. At
`glass: 0.5` the body is 0.85 and the worst pair (`emphasis` in dark) reads 2.08 against the track;
at `glass: 1` it is 0.70 and 1.86, against 2.37 opaque. Reduce Transparency drops the glass and the
glow both, which also spares those users the blur. The light comes from the top-right because
`MetalTone`'s specular and `CardArt`'s gradient already do — a dial lit from elsewhere reads as a
different material on the same screen.

**It was asked to look more like Apple's glass, and the honest answer is a cross-section rather
than a material.** Two things rule out the literal one and both are worth knowing before anyone
tries again: `glassEffect(_:in:)` is **iOS 26** against this app's 16.4 floor, and the HIG's own
rule is to keep Liquid Glass **out of the content layer** — it is for the functional layer *above*
content, where things scroll beneath it. What Apple does in the content layer, on an Activity ring,
is draw a lit dimensional object, and that is what this now is.

**The defect the request exposed: the band was a ribbon with a stripe painted on it.** Sampled
across its own width, it swung **1.17–1.39** from its brightest point to its dimmest — near enough
to flat. The one highlight sat a quarter of the way in at a *constant* alpha all the way round, so
it was as bright at the unlit bottom-left as at the top-right, which is §8.50's failure wearing a
different shape: light with no falloff is paint.

A rod of glass is bright at the surface the light hits, dark through the middle, and bright again —
more softly — at the far surface. Five strokes give it that profile, each placed by
**`inset = u * lineWidth`, where `u` runs 0 at the outer edge to 1 at the inner** (`arc(to:inset:)`
insets the circle and `.stroke` re-centres on it, so the two cancel — §8.18's arithmetic). The rims
carry a gradient falling to 30% toward the bottom-left instead of a flat alpha, and **the stroke
path is the gradient's mask**, so it has no edges of its own.

**Measured across all three tints in both schemes, and it is a redistribution rather than a spend.**
The across-band swing goes **1.28 → 2.09 on average, 1.63x**; the boundary read — the composited
band against the track, the one thing this dial cannot spend — goes **2.45 → 2.50 at its worst**,
against the 2.08 floor above. The core takes luminance out and the rims put it back, and in light
mode they land the right way round, so that read improves. Three strengths were scanned; the
brightest gave 2.23 swing for 2.48 and was not taken, because its gain came from pushing white
harder rather than from structure.

**§8.60 checked and deliberately not carried.** `WidgetRing` runs at lineWidth 7, 11 and 8 against
the app's 16, which puts the outer rim at **1.19, 1.87 and 1.36pt** — under about 1.5 the rim merges
into the core and the profile stops resolving, so two of the three widget sizes would draw a muddier
ribbon rather than glass. The widget keeps its flat ring.

**A finished session deposits its work into the dial rather than the dial simply being higher.**
Asked for in those words, and it is the coin flight's other half: §6a already throws the coins to
the wallet, and the arc is the rest of what a session bought. The end of the band **pixelates, the
pixels scatter off it, they spread along the distance that was earned, and they settle back into
solid arc.** A sweep shows a number changing; this shows work arriving.

**The split is `CoinFlight`'s.** `DayArc` stays a pure renderer and takes a `Reform` struct — a
span, a scatter, an opacity — while `DailyProgressHero` walks that struct through four beats. Timed
with `asyncAfter` because `keyframeAnimator` and `PhaseAnimator` are both **iOS 17** against a 16.4
floor; the intro is baked the same way.

**The pixels are a field of fine dots, and that is measured off a reference the student supplied.**
The first pass drew chunky rounded squares and was rejected on sight. Measuring the reference said
why: its dots are **3.39px across on a 7.20px pitch — 47%, a gap of 1.13 dot widths — with about 2%
carrying a halo.** What was here was 6.8pt dots on a 6pt pitch, so they **overlapped**. That is the
whole defect: not a shape choice, a density error. `ReformField` now lays 2.16pt dots on a 4.60pt
pitch, which is 47% exactly, and haloes one in forty.

**`Canvas`, not a `ForEach`.** Matching that density over a half-circle is three hundred dots, and
three hundred animated SwiftUI views is not something to put on an iPhone 8. One `Canvas` draws them
all, and it is affordable **because it is transient** — §6's transforms-only rule governs the
permanent loops, and this runs for 1.5 seconds after a session. `ThinkingMatrix` takes the same
licence during an AI wait. **`Animatable` is what makes a `Canvas` move at all**: §8.10 records it
for modifiers and it holds for a `View` — the body only re-evaluates per frame while
`animatableData` is interpolating, so without it the field would jump between the phases instead of
travelling through them.

**The lattice is pinned in arc length, not in fractions of the span.** A dot sits at
`from + i · pitch / arcLength`, so as the span grows the existing dots stay put and new ones appear
at the leading end — the field *extends* into what was earned. Spacing them as a fraction of the
span would slide every dot backwards each time it grew, which reads as the whole field drifting
rather than as ground being taken. Using a `Canvas` is what makes that affordable: the count is free
to change every frame, where a `ForEach` keyed by index would re-identify every particle.

**The dots follow the ink rather than the arc's tint**, which is §8.41 and is also what the
reference does — near-white on near-black, not a mid tone of the thing they came off. In `tint` they
measured **2.37 on the track in dark and 2.45 in light** against the reference's 3.00 typical and
13.55 brightest: flat, which is what made them read as smudges. `textPrimary` through the alpha ramp
lands a typical dot at **4.1–5.8** and a glowing one at **9.97–17.48**, from one colour, because
`textPrimary` is already the pair that inverts between schemes.

**The trigger is `fullScreenLayers`, read in the hero rather than plumbed from the runner.** Every
full-screen flow maintains it already (§4), so watching it catches a practice session, a mock exam
and a Quick Think without any of them knowing this exists — and the hero stays alive *behind* the
cover, so it can remember what the day looked like before. It holds the arc at that value while the
cover is up, because the answers land underneath and without the hold the dial has already swept by
the time anyone can see it.

**Every exit releases the hold.** §6a's rule for the coins is that a balance held back and never
drained is a wallet that lies; it applies harder here, because a dial stuck at yesterday's figure is
*wrong* rather than merely late. Reduce Motion, no change earned, and the end of the run all set
`held = nil`, which is also the default — `nil` means "follow the truth".

Three things came out of building it rather than out of planning it:

- **The first beat has to start on the next run-loop turn.** Creating the particles and animating
  them in the same update coalesces into one change: SwiftUI inserts the views already carrying the
  final offset, so they appear fully scattered instead of bursting out of the end. One turn buys a
  frame at the initial state to animate *from*, and it costs nothing to look at because that frame
  is at opacity 0.
- **Every beat carries a run token.** A session finished and immediately followed by another would
  leave the first run's timers alive, and its last beat sets `held = nil` on a 1.46s fuse — the
  second run has set `held` by then, so the dial would jump to the truth mid-hold. Same family as
  §8.3, a view outliving the event that configured it.

The scatter is arithmetic on the particle's index, **not `hashValue`** — §8.35, because a scatter
that re-rolled every launch would be a different animation each time.

`GoalLine`, `TrackStatCard` and `StreakBadge` lost their only call sites and are deleted, as is
`TodayPanel` itself, which had been dead since the retheme. **`StreakBadge`'s permanent flame
flicker went with it** — §6 listed that as one of three places personality lives, so it was a real
loss rather than a tidy-up. It is **back**, as `Components/StreakFlame.swift` on the status line
that replaced the badge; the feature card's breathing watermark covered that ground in between.
`pendingStreakCelebration` is still acknowledged by `acknowledgeStreak()`, now from the hero — it
has to be cleared or it is handed back on every launch forever.

**Progress** — **four groups, not fourteen blocks.** It ran nine `SectionHeader`s of equal weight
down a flat `VStack(spacing: 24)`, which is the same as having none: nothing on the page was more
important than anything else. The gaps now follow the hierarchy §5 states — **32 between groups, 14
between cards inside one, 10 under a heading** — which is what `sectionSpacing` was raised to 32
for, naming this screen. A second heading level, **`CardHeading`** (`Components/CardHeading.swift`),
sets the serif at `appTileTitle` (19) so several cards can sit under one section heading; it takes
the same four parameters as `SectionHeader` so the two are interchangeable at a call site.

The head is the wordmark row, a `ScreenHeader` titled **"Progress"**, `StatStrip`, and the **study
advice button**. Then: **Your days** (the today checklist in one card, the calendar floating),
**What to practise** (the weakest indicators), **Accuracy** (weakest areas · cluster exam scores),
**Achievements**.

**Study advice is a button in the head rather than a card four sections down.** It was an
`.appCard()` headed "Study advice" holding a button reading "Get study advice" — the heading and
the control saying the same four words inside a rectangle drawn round the pair — and a student had
to scroll past three sections to reach the one personalised action on the screen. It is now a
`PrimaryButton` with the app's default ink tint, matching the button under Study's day hero, with
the prose appearing in a card beneath it once there is any. The title becomes "Get new advice" when
advice is showing, which also fixes a defect: there had been **no way to regenerate** — once
`aiAdvice` was set the button never returned for the life of the view.

**Two headings on this screen were the same word twice** and are gone. `SectionHeader("Your days")`
sat above `CardHeading("Your days")` on the calendar, which also carries its own month row; and the
"What to practise" group held one card headed "Your weakest indicators" captioned "Tap one to
practise it" — a section, a card and a caption for one list. Progress now runs **seven headings
where it ran nine**, with no pair repeating.

**Then it was reported as jumbled, and the cause was one number doing two jobs.** The gap between
two whole cards is `Metrics.stackSpacing` at 14 — and the largest gap *inside* a card on this
screen is **also 14**, in `weakAreasCard` and the achievements grid, with the rest at 9 to 12. So
two rows of one card sat exactly as far apart as two separate cards, and nothing on the screen
grouped. That is §5's own named failure mode arriving by arithmetic rather than by neglect.

**The gaps that separate opened up; the gap that binds did not.** `ProgressGap.peer` is 20 and
`ProgressGap.section` is 44, while `Metrics.headerGap` still ties a `SectionHeader` to what it
names at 10 and **card internals are untouched** — that contrast is the thing a card edge is read
against, so widening the insides would have undone the fix. The hierarchy keeps its shape and
steps harder: **10 / 20 / 44**, which is 2.0x then 2.2x against 1.4x then 2.3x, and between-card
separation goes from 1.00x the largest inside-card gap to 1.43x. A populated screen grows 78pt,
which is scroll on a screen that already scrolls.

**It is a screen-local scale rather than a change to `Metrics`, and that is a scope decision worth
re-reading before copying it.** The three constants have 51 uses across 15 files, so raising them
would have moved every measured layout in the app — §5's and §6's geometry included — to answer a
report about one screen. If a second screen ever needs the same treatment, that is the point to
ask whether the hierarchy itself is too tight rather than to add a third local scale.

**The earlier pass, and what the first report named: the bars and the cards.** Counted, a populated screen drew **twenty progress bars** —
three on the suggestions card, five on the indicator card, six clusters, six topics — in **eight
cards**. Regrouping had given the page a spine and left the density alone. Three changes took it
to **three bars in six cards**:

- **Twelve bars became twelve lines of text.** The cluster card and the topic card asked one
  question — where do you get things wrong — and answered it with two stacks of six identical
  capsules. A bar earns its place when a reader has to compare lengths at a glance; **sorted
  worst-first, the order already does that**, so the bar was a second drawing of a number printed
  beside it. One "Weakest areas" card now holds both groups as rows, the percentage tinted on the
  thresholds the bars used. That also retires the key: colour is reinforcement beside a printed
  figure rather than a channel of its own.
- **Two indicator cards became one, weakest first.** "Study these next" and "Your indicators" were
  the same rows sorted two ways, from one fetch — the weak end in one card and the strong end in
  another. The strong end was never the answer to "what do I do next". Three rows, and **"See all"
  pushes** `IndicatorListView` rather than growing the card in place, which also retires the
  `LazyVStack` inside a card and gives the full list a sort control.
- **The indicator row is a figure and a sentence**, and it took three goes. It began as a baseline
  row with the statement squeezed between a six-character code and a percentage — 218pt of a 375pt
  phone. Giving it the full 303 and folding the figures into a line beneath was more readable and
  gave up the one thing the first had: **a column of percentages you could run your eye down**.
  Reported back as "all that text packed in together", which it was. The figure now has a **column
  of its own on the left**, with its own word under it, and the sentence gets the rest. Measured:
  48pt holds "100%" and "mastery", and the 243pt that leaves still fits **every one of the 113
  statements in two lines**. The statement carries `AIProse`'s 1.55 em leading, the rows are
  divided by hairlines rather than a gap, and the meta line is down to two items. The band word
  went along the way — "Meets expectations" beside "67%" is the same fact twice, in the one place
  on the screen where a reader is counting.

  **`valueLabel` is the interesting part.** Naming the percentage was measured and rejected once:
  appending "mastery" to the value costs 50pt of the statement's width and starts truncating 38 of
  the 113 statements. In a column that has to be 48pt wide anyway to hold "100%", the same word is
  free — so the caption sentence that used to explain the number is gone, and the word sits where
  the reader is when they need it. **The same fix, in a different position, went from unaffordable
  to costless.** `PracticeView` and `MockExamReviewView` get the row too, and the exam review's
  figure is finally labelled "correct" rather than being announced as mastery, which it never was.

**Three renderings of one fact became one each, and that is where the first pass's readability
came from.**
`suggested` was drawn twice from a single fetch — as bare `IconChip` codes near the top, and again
as code-plus-statement rows further down. The rendering that taught you what `FI:085` meant was the
one you could not tap. It is now one card of real `PerformanceIndicatorBar` rows, which explains
*and* drills, and inherits the bank-availability gating the chips never had. The streak was the
ringed chip in `DayChipRow` **and** a stat 150pt below; the chips are gone (they were also up to 30
buttons with haptics and no handler, and rang "Day 1" at a zero streak) and the streak's home
is now the calendar. "Your progress" as a heading was the screen title said twice.

**The event code is no longer the largest thing on the screen.** It was a bare `"PBM"` at 44pt with
the name it stands for sitting unused in `DECAEvents`, on a screen that never said the word
"Progress" anywhere. The title is now the screen's, the code is decoded beneath it, and the §6
rationale that put it there — Glass has no name to greet — is satisfied by a subtitle.

**Every figure carries its noun and every chart carries its key.** `Answered` → `Questions`,
`"3/7"` → `"3 of 7"`, and a `ChartKey` under the accuracy rows. `ScoreTrendChart` gained the first
and last attempt dates, which `MockExamSummary` has carried all along and nothing read.

**The seven-bar week chart is now a month calendar** (`Components/StudyCalendar.swift`), asked for
in those words. Seven bars answer "how did this week go"; a calendar answers "when do I actually
study", which is the question a streak is about, and it is a shape nobody has to be taught.
**The streak is a track between days**, not a slab behind them — §5 reserves the accent for the
streak and this is where it is spent. **The day states are a shape ladder** (nothing, a ring, a
solid fill, a snowflake), so colour agrees with the meaning without carrying it and Differentiate
Without Color has nothing to add. **Streak freezes are on it and always marked**: the app can
rescue a missed day and never showed a student where, so a run with an unexplained hole looked like
a bug rather than the feature that saved it. The month steps back as far as there is data and no
further.

**Two of those came from a screenshot rather than from thinking about it**, and both are the same
mistake in different places. The streak was a full-cell-width rounded rectangle at the mark's own
height, so a one-day run drew a lozenge around a circle with the today ring trapped between them —
three shapes for one day's meaning. And `ChartKey` drew a filled swatch for every item including
the ring, so a part-done day was a ring on the grid and a solid block in the key. **A key whose
swatches are not the marks is a second thing to decode**; `ChartKey.Mark` exists because of that,
and the calendar passes it the three cases it draws. Both defects were invisible in a diff, in a
clean build and in a validator, and obvious in one frame on a phone.

Two consequences. The per-day question counts are no longer printed — a calendar cell carries a
date — and live in each cell's VoiceOver reading instead. And the stat strip's third figure moved
from `Day streak` to **`Best streak`**, because the calendar now owns the current one: two
different facts rather than one fact twice, and `StreakState.longest` has been tracked since the
first build and never shown.

**The percentage is named once, in a caption, and deliberately not per row.** A mastery score is
confidence-weighted, so a row can legitimately read "44%" beside "4 of 5 correct". Suffixing the
value with the word was measured against the real font: it costs 50pt of the statement column and
would start truncating **38 of the 113 indicator statements**, where none truncate today. The
statement is the thing that decodes the code, so the word went in the card caption instead.

Defects closed on the way: the collapsed indicator list is captioned as the strongest five rather
than headed "tap one to practise it"; the empty guard was on `indicatorStats.isEmpty`, which
`seedIfNeeded` makes permanently false by creating a mastery row for all 113 indicators, so a new
student got an **empty card** where an empty state was meant to be; `Show all` is a `LazyVStack`,
since the combined-exam track has no cluster filter and can ask for all 113 rows at once; the
cluster card's bars were all one colour (`DECACluster.tint` returns the accent for six of six)
while the topic card used the same component to mean something else; `PerformanceIndicatorBar`
truncated the visible percent while announcing a rounded one; and `appearIn` had three duplicated
indices, so four separated sections popped together.

`DayChipRow` is deleted. `IconChip` and `RuledHeading` are uncalled and kept, with a note saying
why — a code is a bad chip label, which is not the same as a chip being a bad control.

`EventTag` no longer appears on either screen: Study is titled "Study" and Progress is titled
"Progress", so the tag had nothing left to say that the screen did not.

**The session summary opens 78pt down, and that is a number rather than a taste.** It is the only
full screen in the app with no chrome above its content — every root tab has a `ScreenHeader`,
every pushed screen has a navigation bar, and this cover has the session header right up until the
moment the session ends. It carried `.padding(.top, 8)`, so a **130pt accuracy ring opened 8pt
under the status bar**: hard against the clock on a modern phone and 28pt from the top of an
iPhone 8. `contentTop` is `8 + 42 + 14 + 14` — where the question screen's own content begins,
which is what the student has been looking at for the whole session, so the ring no longer leaps
70pt up the screen the moment they finish.

A flat value turns out to behave correctly across the range, because a shorter phone also has a
shorter safe area and the two nearly cancel: the ring's centre lands at **24.4% down an iPhone 8
and 23.7% down an iPhone 17**, against 13.9% and 15.5% before. The cost is at the other end and is
worth knowing — on an iPhone 8 the leanest possible summary plus a next-step route button now
measures about 666pt against 647 of usable height, so the Done button needs a short scroll in that
one configuration. Any summary carrying coins, topic tags or a missed list scrolls well past that
already.

**Roleplay and Quick Think feedback — three groups, not six blocks.** Reported as hard to follow
"with all the cards", and both screens had the same defect failing in **opposite directions from
the same cause**: they ask the model the same six questions and then rendered the answers flat.
Quick Think gave every block its own `.appCard()`, so a piece of feedback was **seven cards** down
the screen; the roleplay stacked all six inside one card, so it was a wall. Neither had a hierarchy,
which is what was missing — the student was handed six equally-weighted things and left to work out
how they related.

**They are three pairs**, and `Components/CoachingReport.swift` is the shared component that says
so: **What worked** (the strongest part, the concept used well), **What to fix** (the weakest part,
the concept missing), **Next time** (the phrasing, a stronger answer). A group is a card and an item
is a hairline-divided row inside it. Quick Think goes **7 cards → 4**, the roleplay's wall becomes
three cards, and both now tell the reader *how* to read the six rather than only what they say.
Same move §6 records for Progress, where fourteen blocks under nine equal-weight headings became
four groups.

Three things fell out of it:

- **Colour is a channel again.** Quick Think was spending six tints on six blocks — success,
  emphasis, accent, danger, accent, emphasis — so two pairs collided and the tint said nothing. One
  per group says which of the three questions you are reading, and the row titles go
  `textSecondary` because the group already said it.
- **`danger` is deliberately not one of the three.** §6a's rule is that nothing aimed at the
  student is ever harsher than concern, and "you missed a concept" is concern. `emphasis` carries
  it. The only `danger` left in either screen is a rubric score of 1 and a critical timer, which
  are marking work rather than coaching.
- **Self-check is one group, not three**, because with no AI on the device nothing has read the
  answer — there is no "what worked", only a list to check against. Splitting a checklist into
  findings would be the screen claiming to know something it does not, which is §2.4's posture
  applied to coaching rather than to answers.

The label that names the report is **not in a card of its own**: `aiFeedbackCard` is the *waiting*
state, a box with a button in it, and once the answer arrives a fourth card holding only a heading
above three others would be a heading in a box. It sits at `headerGap` from the groups, which is
what §5's hierarchy asks for and what the Quick Think header was getting wrong at `stackSpacing`.

**Profile** — `Views/Progress/ProfileView.swift` and `Wallet.swift`. `ProfileOverlay`, opened by
Progress's Profile pill through `store.showProfile` and drawn in `RootView`'s overlay beside the coin
guide, so it covers the tab bar. A two-sided ticket the student holds:

- **Front**: the event code on an accent band with **No. N**, Questions / Correct / Accuracy, and a
  stub with a barcode and the join date. **The wrong count is hidden** until Accuracy is tapped,
  which turns that cell over (`FlipFace`). **Back**: the detailed record, eight figures four across
  plus three in the stub. Moving the details to the back is what made the front fit an iPhone 8 with
  no scroll: about 300pt of card and ~415pt with its hint and buttons, against 647.
- **No. N is the day the student joined, counted from launch day, 1 Sep 2026** — `ProfileSummary.
  launchDay`, set to the real 1.0 release date in the 2.0 audit (it was a 30 Aug placeholder).
  Anyone who joined earlier is clamped to No. 1. Asked for as install order,
  which is impossible without a server: Glass has none, and §9a told App Review the model download is
  the only outbound request. Students who joined the same day share a number, by design. "Joined" is
  the earlier of `acceptedPrivacyAt` and the first studied day, both already stored, so nothing is
  migrated.
- **`Components/HandheldCard.swift` is the card**, shared with the wallet's passes. It leans toward
  the finger **under a fixed light** at the top-right (`GlossLight`: a shade falling away from the
  lit corner, and a soft gloss band that slides as the card tilts and sweeps across once per
  half-turn). The finger does not carry the light, which is the difference from `TiltCard` and was
  asked for. A sideways swipe spins it with the celebration badge's decay curve and momentum from
  the flick, landing on a face, at most three turns. A swipe down hands off to the owner. The gloss
  peak is **capped at 0.18 in light mode** because at rest it sits over the header's "No.": page ink
  on the deep accent goes 7.81 → 4.82 there, where 0.30 took it to 3.52.
- **Swipe down puts it in the wallet**, and the wallet is a real one: saddle-brown stitched
  leather (`WalletLeather`, `#3A2418`, the same in both schemes because it is an object; brown,
  cream lettering and tan thread are a carve-out on the flame's argument in §5a, since a wallet is
  leather). Measured against cognac and espresso: cream reads 11.99 on it and labels 5.63 at
  worst, every blue card differs from it in hue by CIEDE2000 23+, and the black card sits 1.28 off
  the pocket (1.09 on the navy leather it replaced) with **one pocket per tier**
  plus the ticket's own, rarest first. A pocket shows its newest card's top strip above a stitched
  lip and the edges of up to two more behind it; tapping it fans them out, and tapping a card
  pulls it out as a `HandheldCard` (front on the card, facts on the back, over a magnetic stripe).
  Pockets overlap like real slots — each front is drawn tall enough to hide a whole card and the
  next pocket covers its lower part — using offsets and z-order only, so nothing widens (§8.71).
  **Every badge is a bank-card-shaped card** (ISO ID-1, 1.586:1) with a chip, embossed earned
  month and a pip ladder, on the ladder real cards use: Common blue, Uncommon navy, Rare
  graphite, Epic platinum, Legendary black with a metal rim (`CardFinish`). Game rarity colours
  were ruled out by §5a's green and orange. Ink on every face measures 5.58 or better, secondary
  text 4.54 or better, and the gloss is capped per face in **both** schemes
  (`GlossLight.peaks`) because the faces do not change with the scheme: the blue face only takes
  0.10 of white. The black face sits only 1.28 off the pocket, so a lit top edge on every card is
  what shows it, as it does in a real wallet. At the accessibility sizes the pockets give way to a
  plain list of whole cards. The badge card is the same width in its pocket and in the hand. Cards move between hand and slot by `matchedGeometryEffect`. The wallet appears
  with an opacity transition rather than a slide on purpose: a slide is a render transform the
  matched geometry does not see, so the card would have travelled twice.
- At the accessibility text sizes the card sits in a scroll view with its gestures off, and
  VoiceOver's **Turn over** and wallet actions do the same jobs.
- **A new achievement is put in the wallet, not dismissed.** Tapping its celebration turns the
  badge edge-on and brings it round as its bank card, a wallet pocket for its tier rises from the
  bottom, the card lifts over the lip and drops in behind it, the wallet dips under the weight,
  and everything sinks away before the next queued event or the app. About 2s.
  `WalletStowScene` in `CelebrationOverlay.swift` is a pure renderer of four stages and two offsets,
  built from the wallet's own `WalletLeather`, `WalletPocketFront` and `BadgeCardFace`, so the card
  a student watches go in is the one they find there. Goal and freeze celebrations still fade, and
  so does an achievement under Reduce Motion or VoiceOver. Taps are ignored until the badge has
  landed from its entrance (`landed`), so the card never takes over a badge mid-spin. The stow task is kept out of `sequence`
  on purpose: `onDisappear` cancels that, and once the student has tapped the event must be
  released even if the host changes mid-flight. Never on a device.
- **The stow climbs with the tier**, on the companion's rule that celebration climbs with the
  size of the thing (§6a). `StowFX` holds everything beyond the card and the wallet, all zero for
  Common, which is the original animation unchanged. **Uncommon** adds a glint across the face and
  a ring off the lip. **Rare** turns the card a full revolution with `TopSpin`'s motion blur and
  throws 16 sparks. **Epic** takes the lights down (a black layer at 0.45, which is what lets
  white light read on the light page), hovers the card mid-screen in twelve turning rays, and
  lands with a flash and 30 sparks. **Legendary** comes down from above: the room goes to 0.62, a
  blurred shaft of light opens from the top edge, and the card descends it over 2.3s, turning one
  slow revolution under a halo with 34 motes drifting in the beam and a heartbeat of haptics that
  builds. Then it lands with a bigger flash, 44 sparks and the celebration sound again. Holds
  lengthen with the tier, so a Common card is about 2s and a Legendary one about 5.4s.
  Colour follows the ground: the tier's tint on the page, white once the lights are down.
  `TopSpin` gained `blurs`, because it reads speed from distance-to-go and a turn that is slow
  the whole way (the Legendary descent) would otherwise smear. The sparks and motes are `Canvas`
  plus `Animatable` (§8.10) with index arithmetic rather than `hashValue` (§8.35). Never seen on
  a device, and the hardest thing to judge off one is how the beam reads in light mode.
- **Uncommon is a hop** (`stowHop`). The card comes round with a 28pt hop and settles on a
  bouncy spring with a soft tap. `FlourishField` then sends two card-shaped ripples off its edges,
  0.15 apart, and ten specks of light rising off its top edge while the glint crosses it. It
  lands with the ring and a 9pt wallet dip (Common 7, Epic and up 11). No spin, stars or sparks,
  which are Rare's. About 2.4s. Every piece of the field is drawn only inside its own window, so
  it sits mounted at 0 and at 1 and draws nothing (§8.74).
- **Rare is a coin toss** (`stowToss`). The card comes round and flies 90pt straight up,
  turning twice with `TopSpin`'s blur and a rattle of light taps. It falls back and is caught
  with a medium tap and a 1.06 bounce, while six four-point stars (`GlintField`) twinkle round
  its edges one after another and the sheen crosses it. Then it goes into the pocket fast enough
  to land hard. Landing adds a glow along the pocket's lip, a second wider ring a beat behind the
  first, and 22 sparks (was 16). The lights stay up, which is what keeps it below Epic. About
  3.1s.
- **Epic was rebuilt as a charge-up.** The rays are two layers turning opposite ways (twelve
  broad, eight fine) that grow out from the card. Three comets with tails circle it on a ring
  tilted toward the viewer (`OrbitField`), drawn once behind the card for the far half and once
  in front for the near half, so the ring goes round the card rather than across it. They spiral
  in over 0.55s under quickening haptics, and when they arrive the card flares white, a ring
  leaves it, the rays flare past full size, and a rigid tap lands before it drops in. The ring's
  radius is 0.54 of the card, which keeps its tilted ends on a 375pt phone (182pt out against
  187.5). About 4.1s, still under Legendary's 5.4.
- **Legendary cards have wings.** `WingPair` draws a pair of raised wings behind the card
  feather by feather (seven primaries, six coverts, four scapulars, each a pointed leaf with a
  shaft, over a blurred copy for glow). They open halfway down the beam, once the card has
  finished its turn and is face on, then beat once every 1.4s off the motes' phase and fold as
  the card leaves the light. **Raised rather than spread flat**, and the card comes down at 0.78
  of its width (`StowFX.cardScale`), because a flat spread cannot fit. On a 375pt phone the
  shoulders sit 105pt from the middle with 82 to the edge, and the widest feather on a
  downstroke reaches 73 of that.
- **Then the wings were made to fly the card**, asked for as "a real angel". They are open from
  the moment the card appears at the top of the screen and beat all the way down. A beat is 0.8s:
  a fast downstroke from +20° to -24° over the first 40% with the feathers fanned, then a slower
  upstroke with them drawn toward the middle of the fan and the wing a touch narrower. Smoothstep
  sits at both ends, so it turns round rather than bouncing. `FlightBob` lifts the card, wings
  and halo 6pt on each downstroke and lets them sink on the upstroke, with a 1.5° sway over two
  beats. That lift is what reads as the wings holding it up rather than being drawn behind it.
  **The descent spin is gone** (a spinning card with wings is a toy), so Legendary stays face on
  and unblurred. Each downstroke is a haptic, building. The wings fold only as the card slides
  into the pocket. It flies at 0.72 of its width now, not 0.78, because a full downstroke needs
  the room: shoulders 96pt from the middle, 91 to a 375pt phone's edge, 82 used.
- **The sheen only ever lit a strip down the middle of the card**, on every tier that has one.
  The band was clipped with `.clipShape` applied to the band itself, which clips to the band's
  own frame (0.6 of the card, centred) rather than to the card, so the sweep appeared and
  vanished in the middle. It now sits in a clear layer the size of the card and that layer is
  clipped. The band is also taller than the card and turned 20°, and it travels from wholly off
  one edge to wholly off the other. **Clip the container, not the moving thing.**

- **The ticket has three touches of its own.** The band is engraved: seeded wave lines and the
  track's glyph bled off the bottom-right (`TicketBand`, shared with the wallet's `TicketPass` so
  nothing pops during the matched-geometry move). **Drawn in `textPrimary`, the opposite ink to
  the band's text**, because art in page ink sits between the text and the band and cost 4.82 →
  3.97 under the gloss; the opposite ink raises text contrast in all ten themes, both schemes.
  The stub carries the **rarest badge as a stamp** that drops and knocks onto it after the ticket
  prints (a dashed "your first badge is stamped here" slot before one exists), and the front
  carries a **habit line** ("Most active on Tuesdays · Strongest in pricing") only when the
  record supports it: 7 days studied and a clear lead for the day, 5 answers for the topic.
  **The gloss cap is now per theme.** At the old fixed 0.18 the header read 4.44 on Red, 3.53 on
  Orange and 3.45 on Yellow in light mode. `GlossLight.lightPeak(keeping:readableOn:)` solves for
  the strongest white that keeps page ink on the accent at 4.5 (0.173, 0.064 and 0.059 for those
  three) and leaves the other seven at 0.18, so nothing moved where nothing was wrong. It resolves
  the live colours, so a new theme is covered without being listed. Dark mode needs no cap: bands
  there carry dark text, and pale text on the dark body still reads 4.88 at the 0.14 peak.

**Every figure is derived, never stored** — `AppStore.profileSummary()` reads spaced-repetition
records, daily progress, exam attempts, achievements and the streak, all of which every install
already has and which export/import already carries. No entity, attribute or `UserDefaults` key
was added, so an upgrade has nothing to migrate and cannot trip `PersistenceController`'s
delete-on-failure path. Keep it that way: a profile field that has to be *written* is a migration.

**Achievements are tiered** — `AchievementTier` in `Services/AchievementService.swift`: Common,
Uncommon, Rare, Epic, Legendary, **36 achievements** (7 / 9 / 9 / 7 / 4). **Each pays its own
amount** rather than one per tier, because a first session and a 3-day streak paid the same 25.
Tiers never overlap — Common 20–50, Uncommon 60–120, Rare 150–250, Epic 300–500, Legendary
750–1,500 — so a rarer badge always pays more. The seven Commons pay 215 together against 175
before, so the first week barely moves; all 36 pay 9,720 against 2,575. The table is keyed by the
stored code; a badge added without an entry pays its tier's floor. Paid going forward only:
badges earned before the change keep what they paid. The tier is shown as its name and a **five-pip ladder** (`TierPips`), not as game
rarity colours, because grey-green-blue-purple-orange would sit green beside correct-answer green
and orange beside the flame (§5a). Colour keeps the old two-way rule — accent below Rare,
`emphasis` from Rare up — and `isGold` survives as `tier >= .rare`.

Three rules hold it together. **Codes are stored and never renamed**: all 13 original codes kept
their strings, so nothing earned re-locks. **Every rule reads a lifetime figure** existing installs
already store (streaks use the *longest* run, not only the current one), so a student with history
earns the new ones retroactively at their next finished session, with coins. **Only the two rarest
of a batch are celebrated**; the rest are paid and recorded silently, because that first
post-update evaluation can unlock many at once. `q_100`'s symbol was `100.circle`, which does not
exist (numbered circles stop at 50), so that badge had always drawn blank; it is `star.fill`.

**Shop** — what coins buy. See §6a.

**Settings** — reached from the tab bar and from the profile ticket. **Regrouped by task** in eight cards,
in this order: Study, Reminders, Sound and haptics, Appearance, AI coaching, Questions and
backups, Help and about, then **Start over** last and out of the jump bar. A row of chips under
the header scrolls to each group. Every row is one of three shapes and the shape says what it
does: a **chevron opens a screen** (and its second line states the current value), a **switch
turns something on**, a row with neither acts when tapped. All share one 24pt icon column. The
event picker moved to `EventSettingsView`, because a search field with suggestions was the
tallest thing on the page. Intro replay moved from About to Appearance, and
Accessibility is a row in Appearance. The inventory below is what it holds: Cluster, competitive event (`EventPicker`), both daily goal steppers, reminders,
AI status + local coach, question bank manager, import/export, **Accessibility** (§5c), appearance,
haptics with a **Light / Standard / Strong** strength (`HapticStrength` in `Core/Haptics.swift`;
Standard is the original feel exactly, Light swaps notifications for soft-tap patterns because a
notification has no intensity, Strong steps each impact up a style and lands a heavy tap on the end
of each notification),
the launch intro (a Play button and a line naming the one in use that opens the Shop, which is
the only place an intro is chosen; the picker that was here was removed on request), replay guide, and **Erase
everything** — which now also deletes the 808 MB model and resets the wallet, and says so.

**Onboarding** — a prologue title sequence (three lines, each with its own animated scene: a
podium rising, a path drawing itself to a flag, the goal ring filling) then six chapters: Try it
(answer a real question with real sound and haptics before anything is configured), Your event
(cluster), Which event exactly (`EventPicker`), Your pace (goals), **Make it easier to read**
(§5c's switches), Finish setting up (reminders, appearance, haptic strength and AI; it was
headed "Your corner crew" and then "Reminders and appearance"). Skip present on every frame;
acts travel directionally. The progress track reads `Act.chapters`, so adding a chapter renumbers
the dots and the "Step N of M" label on its own.

**Brought up to date with the app, and deliberately not by adding chapters.** Chapter IV and the
prologue's third scene drew a `ProgressRing` and said "the same ring appears on the Study screen";
the Study screen has shown `DayArc` since the hero came back, so both now draw the arc itself.
Try it gains one line on coins, beside a `CoinToken`, and **no figure**: the sample answer is not
recorded, so it pays nothing, and "+3" over a balance of 0 would be false. Chapter VI gains the
haptic strength picker from Settings (it plays a correct answer at the chosen strength) and a
pointer to the Shop's themes. What happens on the Study screen (the balance, the streak, the
wallet) is the tour's job (the App guide below), so it is not repeated here. The Skip hint was a
three-item list and is now two sentences.

**What's new** — `WhatsNewOverlay`, with its content in `Data/WhatsNew.swift`. A student who had
set Glass up before an update is asked once, 1.2s after the Study screen mounts: "Glass has been
updated", then **See what's new** opens the list and **Not now** closes it. The list ends in
**Take the tour**, which switches to Study and starts the app guide. Either way out marks the
version seen (`UserSettings.seenWhatsNewVersion`), so nobody is asked at every launch, and
Settings ▸ Help and about has a **What's new** row that opens straight to the list.

**Who sees it is decided by one stored integer and `hasOnboarded`.** The key is absent, so 0, on
every install from before it existed, which is exactly the population it is for.
`OnboardingView.finish()` writes the current version, so a fresh install (onboarding and the tour
already cover everything) is never asked about changes it has only ever known, and
`PreviewSeed` writes it too so a screenshot phone does not photograph the prompt. **To announce
a later update, rewrite `WhatsNew.items` and raise `WhatsNew.version`**; everyone below it is
asked once more. The counts in the copy (7,500 questions, 600 roleplays, 1,200 Quick Thinks,
36 achievements) are taken from the code and the validators, and must be recounted, not copied,
when the list is rewritten.

**App guide** — `GuideOverlay`. Asks first ("Want a quick tour?"), then spotlights the real UI
with an animated cutout that travels between stops, scrolling each into view first.
Views opt in with `.guideAnchor(_:)`; anchors resolve at the app root. Replayable from Settings.

**Eight stops now, in screen order**: the coin balance, the cluster quiz card, the day arc, the
streak row, the study grid, the tab bar, then two anchorless cards, the wallet and the widget.
(v3 had a concept feed stop on Study's Concepts section; both are gone, and the tab bar stop
explains the middle button.)
The cluster quiz stop only exists for a student on `.undecided`, because a step whose anchor is
not on screen is dropped, so **nothing in the copy states a step count** (the invitation used to
say "four-step"). The wallet card is anchorless for the widget's reason: achievements and the
wallet live on another tab and in an overlay, so there is nothing on the Study screen to point
at. Each anchored stop carries `.id(GuideTarget.x)` as well, because `StudyView` scrolls to that
id before the spotlight moves. When a feature is added, the copy here is the place it gets
announced, and it follows §3 (no three-item lists, plain headings).

`GuideStep.target` is **optional**, and the one step with `nil` is the point of the mechanism:
the widget lives in iOS, not in this app, so there is no anchor to hunt for and nothing to
scroll into view. That step dims the whole screen, centres its card, and lists the taps for the
Home Screen and the Lock Screen. It goes last because it is the only feature a student can own
without opening the app again, and the only one nothing inside the app links to: there is no
route from Glass to the iOS widget gallery, so a student who is never told simply never finds
it. Anchorless steps are never filtered out by the on-screen check, and `onTarget` is not fired
for them.

**The two halves of that step are deliberately asymmetric.** The Home Screen says "choose the
widget you want" because six declare `systemSmall`/`Medium`/`Large`; the Lock Screen names
**Daily fact** outright because it is the only widget declaring accessory families, so there is
nothing to choose between. Check `supportedFamilies` before editing either half — if a second
accessory widget is ever added, the Lock Screen line stops being true. The body says "several"
rather than a count for the same reason "The three tabs" went stale when the Shop pane landed.

**Competitive events** — `Data/DECAEvents.swift`. Events keyed by the code students say out
loud (49 of them, not the 50 this brief claimed for a while: `DECAEvents.all` holds 49 unique
codes and `undecidedCode` is a sentinel outside the array), each modelling `regional` and
`provincial` components **separately**, because some events
are not the same competition twice (Integrated Marketing Campaign and the professional selling
events advance out of regionals on a cluster exam and do not present until provincials). The
cluster **leads** — the picker only offers that cluster's events and refuses others by name,
offering an explicit switch. "Undecided" is a first-class answer. The catalogue already shapes
the app: the Quick Think dial and goal are hidden for events with no roleplay.

**The cluster quiz** (`Data/ClusterQuiz.swift`, `Views/Study/ClusterQuizView.swift`) is what
"I haven't decided yet" leads to. That row sits last in the cluster list in onboarding Chapter II
and in Settings ▸ Cluster; choosing it sets `.undecided`, clears the event (an event belongs to a
cluster) and asks whether to take the quiz. Settings also carries a card to retake it any time, and
Study shows the same card under the competition strip while the track is `.undecided`.

Eight questions, four answers each, rank the six clusters; the results show the top 3 with a match
percentage and the two answers that pointed there. Picking one offers a second half: **up to four
questions** (first year or not, solo or team, live case or prepared project or pitch, and topic)
that rank that cluster's events and show the top 3. The first-year question is skipped where the
cluster has no Principles event and the topic question where its events do not split by subject,
so Personal Financial Literacy gets two. Principles events drop out for a returning member.
`ClusterQuiz.outcome` decides what a result writes, and onboarding goes to Chapter III with it.

**The two halves can now run apart** (`ClusterQuizView.Flow`, `e15fd05`). `.combined` is onboarding:
cluster, then event. `.clusterOnly` is Study's card and Settings ▸ Cluster, so a student re-picking
a cluster is not walked into events. `.eventOnly(currentCluster:)` is a **Find your event** card in
Settings ▸ Event. It opens on a plain cluster choice (`.eventClusterChoice`) with the current
`settings.selectionCluster` highlighted, then runs only the event questions, and writes through
`AppStore.applyEventQuiz`.
The entry card is `QuizEntryCard` (was `ClusterQuizCard`).

**The cluster half is balanced by construction, and the first draft was not.** The ranking divides
each cluster's score by the most it could have scored, which is only fair when those ceilings are
equal: the first draft ran 10 to 13 and handed Business Management **25.4%** of random answer
sets. Every cluster now tops out at 12 and carries 13 points in total, and across all 65,536
possible answer sets each wins **15.5–18.0%** against a fair 16.7%.
`Scripts/check_cluster_quiz.py` walks every set and fails on unequal ceilings or a win share
outside 12–22%; the same figures were reproduced by compiling the Swift itself. On the event side,
every one of the 49 events reaches the top 3 for some set of answers. A few never rank first
because they tie exactly with a sibling in every dimension the quiz asks about (the three
Integrated Marketing Campaign events, for one), and ties go to catalogue order.

Team sizes (`EventQuiz.Format.teamSize`) are new facts about events and follow DECA's guidelines;
recheck them with the catalogue each season. The event results tell the student to confirm with
their advisor. The scoring is plain arithmetic and never AI (§2.4 in spirit).

**Personality lives in motion, not in copy.** The plain-copy rule in §3 is unchanged; character
comes from three things instead. `BrowseCard` glyphs drift on a slow loop, staggered by a phase
derived from summed unicode scalars rather than `hashValue` — the hasher is salted per process
(§8.35), so a hash-derived phase would re-shuffle every launch and a card would visibly jump.
`PlatePressStyle` adds 1.5° of tilt to the press: a pure scale reads as a button, a scale plus a
tilt reads as an object being pushed. And **`StreakFlame`** carries a permanent slow flicker while
a streak is alive — a flame that only moves when the count changes is a picture of a flame.
All three are transforms on already-rasterised layers, so they cost transforms and no redraws.

**`StreakFlame` is a fire that is built rather than drawn**, and it is the third answer to that. The
second was two `flame.fill` glyphs scaling out of phase, reported as not good enough — correctly,
because **a symbol that changes size is a symbol that changes size.** It is now two logs, a layered
flame that grows with the run, and smoke off the embers when there is no run at all.

**Shear, not rotation, is what makes it read as fire.** Each layer is sheared about its own base —
`CGAffineTransform(a: 1, b: 0, c: s, d: 1, tx: -s * height, ty: 0)` — which plants the foot and
swings the tip. Rotation pivots the whole shape and reads as a rigid object waving. Three teardrops
carry it: a dim envelope, the body, and a hot core, each on its own scale *and* its own shear, so
they separate and recombine instead of moving as one.

**`FlameShape` is deliberately not `Animatable`.** An `Animatable` shape rebuilds its path every
frame, and this sits on the home screen permanently rather than during a wait. Everything here is a
transform on a static path, which is §6's rule and what makes a permanent loop affordable on an A11.

**Six periods, all coprime**: 0.9 / 1.3 / 1.9 on the scales and 1.1 / 1.7 / 2.3 on the shears,
doubled by `autoreverses`. Sharing a multiple makes layers resynchronise and collapse into one
movement; at 9·13·19·11·17·23 the combination does not come round again in any session.

**The fire grows with the run and peaks at seven**, asked for in those words. `level` is
`min(1, streak / 7)` and drives the height, which layers are lit, and how hot the embers read — one
day is a flicker between the logs, seven is a fire. Above seven nothing changes: a streak is a habit
by then, and a dial that kept growing would have to keep growing forever.

**A burning fire throws things too, and that is most of what reads as burning.** Above the flame:
two thin wisps of smoke, a warm column of heat that breathes, and **sparks** — which are the ones
doing the work. Smoke at 30pt is a grey smudge; a bright point travelling up out of the flame is
unmistakable, and it is the only thing on screen saying the fire is consuming something. They
*shrink* as they climb, because an ember burns out — the opposite of the smoke, from the same
mechanism. No blur on them: a spark is a point, and each blur is its own render pass.

**No streak draws smoke, not nothing.** Logs with a wisp coming off them say "this went out and can
be lit again"; an empty space says only that something is missing. Alight, the smoke is thinner and
higher and the sparks carry it; out, it is three fat slow wisps and nothing else — **smoke means
"out" only when it is the only thing there.**

**Nothing fades itself.** The wisps and sparks only rise, and the column fades them through a
**gradient mask** rather than an animated opacity — `keyframeAnimator` is iOS 17 against a 16.4
floor, so a value cannot go 0 → peak → 0 in one animation. Every loop's reset therefore happens
where the mask has already taken it to nothing, which is §8.49's trick in a different shape, and it
is why one mask serves all of them. The sparks are staggered with `.delay`, which is **not** §8.49's
trap: that entry is about buying a rest *between* passes, which a delay cannot do; offsetting where
a loop starts is what it can, and the offset persists.

**The updraft is an overlay**, so it leaves the scene without taking layout with it. A taller frame
would push the fire down inside the row and leave it sitting low beside the figure; an overlay is
sized to its parent, does not clip, and overflows into the row's own headroom. Checked across the
type range: the column overflows **15pt** against **17pt** of headroom at every size from xSmall to
134%, growing to 30.7 at AX5, and the highest spark lands 13.5pt above the scene.

**The heat was a `LinearGradient` in an ellipse and that is §8.50.** Fading top-to-bottom leaves the
*sides* at full strength, so it rendered as a pale oval with a visible edge behind the flame — a
smudge rather than heat, the same failure `MetalSheen` had. A `RadialGradient` falls off in every
direction and has no boundary to catch. It was also too strong: 0.20 ink at a 0.85 peak put an
orange wash the size of the flame over a pale canvas, and heat you can point at is not heat. 0.13 at
a 0.70 peak is **0.091** — present and not nameable.

**Two proportions came from rendering it rather than from thinking about it.** At the scene's own
width the silhouette was *wider than it was tall* at a full streak and read as a dome sitting on the
logs; the flame is 0.52 of the scene against a 0.74 height. And the tip's control points were at
18% of the height, which bulged the shoulders — 28% gives it a taper. `LogInk` is `slate` in both
schemes, which is the palette's one neutral and is also what burnt wood is, so no sixth colour
arrived by the back door; it is the same object-not-a-surface carve-out `CoinInk` already takes.

**The two feature cards are one status line.** `featurePair` was an `HStack` of two 210pt
`FeatureCard`s — Streak and Due now — which is **31% of an iPhone 8's screen for two integers**,
and one of them was drawn twice: the "Due now" card read `dash.dueForReview`, used
`arrow.triangle.2.circlepath` and called `startReviewDue`, which is exactly the grid's "Review Due"
card one scroll below. A 210pt panel and a browse card were the same control.

`streakRow` replaces both, directly under the hero. It was asked to get bigger three times and the
third answer was not a larger type size: **the run is a figure, so it is set as one.** It had been
a sentence at body size twice over and read as a caption both times. The count is now
`numeric(28, .bold)` over a `appFootnote` "day streak", with the flame at 26 — and `numeric` rather
than the serif the day hero sets *its* count in, because the hero is directly above this and two
large serif figures in one column compete for the same job.

**The figure is narrower than the sentence was**, which is why it was affordable: "365" over "day
streak" is 83.6pt at 134% against "No streak yet" at 141.6. Measured at the widest the row gets —
a 26pt flame, the figure column and a "120 due" pill — it is **262.3pt of an iPhone 8's 335 at
134%**, 72.7 of slack. Height went `Metrics.rowMinHeight` (56) → **64**, because a 28pt `numeric`
line box is 38pt and the caption adds 18; still a *minimum* rather than a fixed height, so it grows
at the accessibility sizes.

**The figure sat 11.6pt from its own noun, and `spacing: 0` is what put it there.** Measured off a
screenshot and predicted at 12.9 from Manrope's own metrics, which agree: the line box is 1.366 em,
so a 28pt figure reserves **38.2pt for 20.2pt of digit** and the rest is leading the caption then
sits under. A number and its noun are one object and that gap made them two. **-7** brings it to
about 5, which is what §6 settled the day hero's figure-to-caption gap at, so the two agree. The
flame went with it, 10 to 6 — its own gap measured 12.3.

**A negative spacing here is safe across the whole type range, and the reason is worth keeping.**
The figure is `numeric()`, which is `fixedSize` and never scales; the caption does. So the caption's
own line box grows faster than a fixed -7 pulls, and the gap only ever *opens*: **5.55pt at xSmall,
5.90 at default, 7.97 at 134%, 16.62 at AX5.** It cannot collide at the top of the range, which is
the direction a negative spacing would normally be dangerous in.

**The wide gap between the two halves is closed, and the reason it was left alone the first time
turned out to be wrong.** It measured **133pt of a 283pt row — 47% of it** — and was reported as
looking wrong twice. The halves now sit `stackSpacing` (14) apart and the empty space goes to the
trailing end: **emptiness at the end of a row is what a short line always has; emptiness in the
middle of one reads as a gap**, and that is the whole difference.

The objection had been that closing it means centring the pair, and that the pair would then shift
as the streak grew. Measured, it does not: **"day streak" is 62.4pt**, the figure column takes the
wider of the label and the digits, and "365" is only 49.8 — so the column is **pinned at 62.4 for
every streak up to 999 days**. Nothing moves. Leading alignment is still what shipped, because the
flame then lines up with the gutter every other leading edge on the screen uses, but the argument
that ruled it out did not survive a measurement. **A layout objection is worth the same check as a
colour one.**

A zero reads as "0" over "day streak" rather than swapping in a sentence, so the row keeps its
shape — the figure carries its noun, which is §6's rule everywhere else. Spoken straight through it
does not, so `streakLabel` hands VoiceOver "No day streak yet". The halves stop pretending to be
the same kind of thing: **the run is status and the queue is a control** — the flame and the figure
on the left, and a tappable "20 due" pill on the right that appears only when there is something to
review. The streak card never acted at all; it navigated to Progress, where the
streak now has a real home as the calendar's track.

Two smaller things the screenshot settled. Each card drew **its own glyph twice** — 19pt top-left
and a ~150pt watermark — which `FeatureCard`'s own comment predicted ("the card looks like it has
two icons") and tried to avoid at 0.11 opacity; it happened anyway. And the figure was a serif
sentence rather than a figure: "1 day run" where the content is "1". The line says "1-day streak",
which is the wording Progress's calendar caption already uses.

`FeatureCard` and `CardArt` are uncalled and kept, with a note — the component is inert and §5a
records real measurement behind the art. What was wrong was the *use*, a 210pt panel for an
integer, not the component.

**Shared furniture** lives in `Components/ScreenKit.swift`: `CenteredHeader`, `GlyphButton`,
`SearchField`, `FilterChip`, `IconChip`, `BrowseCard`, `StatStrip`, `GoalLine`. The one
translation the reference forced is in `BrowseCard` — the reference is a photo app and its browse
grid is 2×2 photographs, which Glass has nothing to fill with, so the card keeps the geometry
exactly and puts a glyph on the plate instead.

**Also**: practice with spaced repetition, custom practice builder, mistake notebook, timed mock
exams with review, roleplay scenarios with rubric + optional AI coaching, Quick Think drills,
streaks and achievement badges with a celebration animation, question bank manager with bulk
import/export, home screen widgets, local notifications.

---

## 6a. Coins, the Shop, and the bunny

**Coins are minted in exactly four places**, all in `AppStore`, and never bought with money —
that would mean StoreKit, receipts and a restore path, and restore needs an account the app does
not have. Rates live in `CoinRate` beside the prices they have to be read against: **1** per
answer, **3** for a correct one, **15** a daily goal, **50** a ten-day streak mark that earns a
freeze (so none while two freezes are banked), and **20–1,500** an
achievement, **set per achievement by the work it takes** (`CoinRate.achievement(_:)` takes the
definition, not the tier). About **39 a day** at a 10-question goal and ~70% accuracy. Tapping the balance opens
`CoinGuideOverlay`, which reads every figure from `CoinRate` rather than repeating it.

**The balance lives in Study's `BrandRow` and nowhere else.** It was a `RootView` HUD across three
panes once and this brief said so for a long time after it stopped being true — Progress's brand row
carries a settings button and Shop has no brand row at all. Verify against the call sites before
trusting a statement about where it shows.

**A session says what it paid, and the coins fly to a wallet.** `SessionSummaryView` carries a
card naming the total, and `CoinFlightLayer` throws a handful of tokens from the card into Study's
pill once the cover has gone, counting the balance up as each lands. `CreditsPill` takes an
**optional** action for this: with none it renders as a label, because there is no coin guide to
open from inside a cover and a control that does nothing is worse than a label.

> **Stale, and corrected here rather than rewritten above:** this paragraph used to say the
> summary pins a `CreditsPill` of its own above its scroll. It does not, and may never have —
> `CreditsPill` has exactly **one** call site, Study's `BrandRow`, and the summary shows a
> `CoinToken` beside a "+N credits" line instead. The optional-action sentence is still true and
> still worth keeping, it just no longer has a second caller to justify it. This is the second
> time this section has drifted about where the balance lives; check the call sites.

Three things in it are decisions rather than plumbing:

- **The amount is a balance delta, not a tally.** `PracticeRunner` records `settings.coins` at
  `start` and diffs it. Coins are minted at four sites inside `recordAnswer`'s call tree, so a
  second counter kept beside them would drift the first time one moved; a delta cannot, and it
  picks up the daily-goal, streak and achievement bonuses for free — which is what a student means
  by what they earned. `coinsFromAnswers` splits the repeatable part back out.
- **The flight runs after the cover is gone, not on the summary.** The first build put it on the
  summary flying into a pill pinned there, reasoning that a cover draws above anything the root can
  (§8.4) and Study's pill can be scrolled away. The reasoning was fine and the result was not: the
  student reported seeing no animation at all. Coins landing in a pill at the top edge, a second
  in, while the eye is on the accuracy ring is an animation that technically plays. **A correct
  animation nobody looks at is a failed animation** — the place to spend the engineering is on
  getting to where they *are* looking, not on making the hard case easy.
- **`coinsAwaitingCollection` holds the display back, not the money.** The balance is banked answer
  by answer and stays correct; Study's pill renders `coins - awaiting`, so draining it to zero *is*
  the animation. Not persisted, so a session killed mid-flight comes back showing the truth rather
  than owing an animation it can no longer play. `fullScreenLayers` is what tells the root the
  cover has actually gone, and `anchorPreference` + `overlayPreferenceValue` is how the wallet's
  position reaches the root — the same pair `GuideOverlay` uses, for the same §8.19 reason.
- **Three ways it declines to fly, all releasing the balance rather than stalling it**: Reduce
  Motion, no wallet on screen (the session was launched from Progress or the notebook, or Study is
  scrolled past its brand row), and the next-step button, which dismisses and then routes to a
  screen that covers the pill. A held-back balance that never drains would be a wallet that lies.
- **The wallet's frame is kept in `@State`, not read off the `let` anchor when the flight starts.**
  A closure that runs later holds the anchor as it was when the closure was made, and the wallet
  may not have been laid out by then — which would conclude there is nowhere to fly to, one frame
  before there is. `@State` reads through the view graph and is current whenever it is read.

**A mock exam mints nothing per answer.** `finishMockExam` never calls `recordAnswer`, so it
reaches `handle(outcome)` and `evaluateAchievements()` but never the 1-and-3. A hundred-question
mock pays zero unless it trips the daily goal or a streak mark. That is the current design rather
than a bug, and it is why the earned card is not on the mock review screen — which is also opened
from mock history long after the coins were paid, where a "+15 credits" card would be a lie.

**The Shop sells only cosmetics.** The moment a purchase changes what questions you get or how
they are marked, it stops being a reward and becomes a tax on learning. Five categories:
companion, icons, **backgrounds**, intros, sounds.

- **Backgrounds** — `AppBackground` in `Components/AmbientTexture.swift`. **Ambient** is the free
  default and is what the app has always drawn; **Aurora** (600) lights the ground from three
  corners in the palette's own blues instead of glowing from one in ink; **Ledger** (600) rules it
  like accounting paper; **Halftone** (600) fills it with a fine dot field. Sold individually
  rather than as a pack — unlike the icon packs, whose members are variations of one letterform,
  each of these is a different idea about what belongs behind a page and a student wants one of
  them, not all three.

  **None of them recolours the ground, and that is the constraint the whole category is built
  around.** §5a measured what tinting the dark canvas costs: the card-on-canvas step falls below
  1.147:1, and in dark mode that step is the only elevation signal there is, because a shadow does
  nothing on black. So a background may change the layer *behind* the cards and never the canvas
  under it, and everything stays under 7% ink so `textSecondary`'s 7.71 / 7.26 on a card is
  untouched.

  Ledger and Halftone are drawn the way the film grain is — one small tile, repeated by the GPU,
  used as a **luminance mask** over a `textPrimary` fill rather than painted. That is what makes
  them work in both schemes from one asset, and it keeps them at one draw call with nothing to
  compile (§5's no-Metal rule). Structured patterns read stronger than noise at equal alpha, so
  they sit *below* the grain's 0.09 / 0.055 rather than at it. **They also hold still**: §5's rule
  is that the pools travel with the content because they are behind glass and the grain does not
  because it is on the glass — a grid sliding under the page reads as a rendering fault.

  Aurora costs nothing over the default: same geometry, same rates, different fills.

  **The Shop previews were four pictures of two things, and the cause was taking "show the
  thing itself" literally.** `AmbientPreview` drew the real 44pt ledger tile inside a 46pt
  shop row, which is **1.05 cells** — one line down the right edge and one along the bottom,
  reading as a misdrawn border rather than as ruled paper. A pattern's identity is its
  repetition, so a preview showing one cell is not showing the pattern. Halftone had 2.9 dots.
  And the pools used blobs *wider than the frame* at a 0.21w blur, so ambient and aurora both
  came out as one diagonal wash.

  Rendered at the real geometry and measured, the **closest pair of the four rows** was
  **2.45 apart in light and 1.31 in dark** — ambient/aurora and ledger/halftone were each one
  picture. It is now **6.42 and 6.19**, 2.6x and 4.7x.

  **A preview is a scale model.** The tile scales with the frame, so the cells across a 46pt
  row are the cells a 375pt screen shows — 8.5 for the ledger, 23.4 for the halftone. Two
  floors, and only the halftone needs one: lines need no area, so the ledger is a true scale
  model at every size the app asks for; dots cannot separate below about a 3.5pt pitch, and 23
  of them across a 46pt row rendered as grey mush. So the pitch floors at 3.5 and the ink at
  1.05pt. **The 210pt preview card is above both floors and is therefore literally the real
  pattern** — only the thumbnail trades density for legibility, which is the right way round.

  Three things that did not change, each for a reason worth keeping. **The ×2.5 opacity
  multiplier stayed**: scaling the tile puts 8.5 cells on a row where there had been one, so a
  stronger multiplier looked like the obvious next move, and rendered at 2.5 against 3.2 the
  closest pair measured 6.08 and 6.19 — the density was doing the work. **A miniature card in
  the row was built and measured worse**, 6.42 down to 5.23, because it covers the middle where
  the pattern is; the 210pt card keeps its one, where there is ground around it. And the **real
  `AmbientTexture` is untouched** — it still tiles the fixed 44pt and 16pt images, because a
  full screen is the size those were drawn for.

  The pools are the one place the preview is deliberately not literal: smaller and less blurred
  than the app's, because **Aurora's three corners cannot read as three corners if each pool
  covers the whole box.**

  **Then the backgrounds were reported as hard to tell apart, and in the app they were.** The
  7%-ink rule above kept every mark at the edge of what an eye can see: measured as ΔE against
  the canvas, a ledger line was **3.3 light / 3.6 dark**, a halftone dot 3.7 / 4.4, and Aurora
  differed from Ambient by **2.1–2.5** — against the grain's own per-pixel noise of 1.3–2.0.
  Aurora's third pool sat 620pt below centre, off the bottom of every phone, and its light colour
  (`accentSoft`) was 0.3 ΔE from the canvas. The ×2.5 preview multiplier hid all of it: the Shop
  showed a pattern two and a half times stronger than the one a student bought.

  **The 7% rule was guarding the wrong thing.** Cards are opaque, so a background never reaches
  text on a card. What it can reach is text drawn straight on the page and, in dark mode, the
  1.15:1 card step. Those are now the limits, and the strengths are set against them:

  - **Patterns** at `textPrimary` **0.16 light / 0.19 dark** (was 0.040–0.065). On the darkest
    mark pixel `textSecondary` still reads **4.95 / 5.50** and accent text 5.42 / 5.01, against
    4.5. Marks measure ΔE **13.4 / 18.3**. Dark takes more because black has more headroom above
    `textSecondary`'s floor than the light canvas has below it.
  - **Ledger** is two weights of rule — 1pt every 88pt, 2/3pt at the quarters at 0.6 of the
    strength — so it reads as ruled paper rather than a grid. **Halftone** is 2.2pt dots on the
    45° lattice a printed screen uses, 9.9pt apart. Both tiles are now **alpha masks**, not
    luminance masks: a minor rule drawn at alpha 0.6 is exactly 0.6 of the layer with no
    colour-space question in between, which is what lets two weights share one layer.
  - **Aurora in light** is deep / royal / sky at 0.20 / 0.20 / 0.34, top-left, right, bottom-left.
    Worst `textSecondary` anywhere on the page is 5.15. Darkening the light canvas only widens
    the card step, so light has no second limit.
  - **Aurora in dark is capped by brightness, and that is the trade to know about.** A dark pool
    bright enough to see passes through the card's own luminance on the way down, and wherever it
    does the card's edge vanishes: modelled over the content column, every Aurora brighter than
    Ambient's shipped pool put **22–64%** of it under a 1.05 step. So each dark pool peaks at that
    pool's luminance (0.0043) and the difference is carried by hue — blue is nearly free in
    luminance, so deep reaches ΔE 8.7 where sky reaches 5.0 at the same brightness. Dark Aurora
    now differs from Ambient by **8.8** at its peak (was 2.3), with **no** card edge under 1.05. It
    is still the quietest of the four in dark, by construction. Brighter is available and costs
    the card edges above; that is the student's call to make, not a tuning slip.
  - **Ambient is untouched**, since it is what every student who never opens the Shop has.

  The preview now reads the same `pools` and `patternOpacity` the app draws, with one boost for
  every background (pools ×2.3 in the 46pt row and ×1.5 in the card, capped at 0.55; patterns
  ×1.6 in the row and **×1 in the card**, which is therefore literal). The ledger row drops its
  minor rules once they would sit under 4pt apart, leaving the major grid. Model-rendered, the
  Shop's Ambient/Aurora rows went from ΔE 4.0 / 5.1 apart to **10.9 / 8.1**.

- **Icons** — the free award logo (§15) and two sets, sold one icon at a time. **G** is the pane G, the
  first letter drawn for Deep blue; **Glass** is the whole word in the new lettering. Both come in the
  same seven colours: White at 400, then Ruby, Amber, Emerald, Teal, Blue and Violet at 600. White
  letters on a coloured page, except White, which is blue on white. **Rainbow was removed on request.**
  Anyone who bought one gets every colour of that set (`IconPurchaseMigration`).
  `swift Scripts/build_shop_icons.swift` draws them from `Glass-Award/Glass_G_white.svg` and
  `Glass_word_white.svg`. **The IDs still say `Michroma` and `Instrument`**, the lettering these icons had
  first, so a student who bought a colour keeps it and it now shows the new drawing. The old metallic
  sources are the `.icon` bundles and `Glass-Colorways/`, which nothing reads any more.

  **The 1.0/2.0 packs are gone, and `IconPurchaseMigration` is what keeps that honest.** On launch
  (`UserSettings.init`) every old purchase grants its G equivalent: Pastel → Ruby, Emerald,
  Violet; Glow → Teal, Ruby, Amber, Violet; each single icon to its nearest colour; Rainbow to
  every G colour. The old IDs stay in `ownedAppItemIDs` as purchase history, so a later migration can still
  see what was paid for. A saved icon the student does not own falls back to the default, and a
  pack saved as the selection (an old bug) resets to the default. The whole-word icons are **not**
  granted: they are new purchases, and What's New says so. Check it with
  `swiftc "LCVI DECA Study App/Models/IconPurchaseMigration.swift" Scripts/check_icon_purchase_migration.swift -o /tmp/m && /tmp/m`.
  **Never rename an icon ID** — the selection and ownership are stored by ID.
- **Themes** recolour the accent only — ten of them, and the four warm ones leave marking in the
  default blue (§5a). **Intros** drive `introStyleRaw`; Logo is the free default, Etched is free too,
  and Script (300) and Serif (400) are bought. **Sounds** are a filename suffix with per-file fallback, so a half-populated
  pack degrades to the default tone rather than to silence. Eight packs, all level-matched (§5).
- **Every shop row shows the thing itself, not a swatch for it.** Single icons use `AppIconTile`;
  a pack fans its members like a hand of cards (`PackFan`, rotated about `.bottom` so the bottom
  edges stay gathered); an intro shows its wordmark in the state that intro leaves it — outlined
  for Etched, filled for Script (`IntroMark`). Only themes and sounds are still a bare colour,
  which is honest: a theme *is* its accent and a sound has nothing to look at.
- **Every row opens `ShopPreviewOverlay` before it can be bought** — the real icon masked at
  Apple's 22.37% corner, the theme on a real ring and button, the sound played out loud, and the
  intro **actually playing** (`IntroReveal`, with a replay button). An intro is a motion, so a
  still of one is half an answer, and it is the one item a student cannot otherwise see before
  buying — the real thing runs once at launch. `IntroReveal` reuses the intro's own `WordGlyphs`,
  `TracedGlyph` and `PenStroke` so it cannot drift, but drops the three blurred contour passes,
  which read as mud at 92pt and cost frames on an iPhone 8. Buying happens in that card. Tapping
  a swatch and being charged was the thing this replaced.
- **Promo codes** in `PromoCode`: `GLASSUNLOCK` owns everything, tops up, **and marks every locked
  achievement earned** (no coins paid for them, nothing celebrated); `GLASSRESET` puts it all back.
  The achievement half is Core Data, so `ShopView` calls `AppStore.applyUnlockCode()` /
  `applyResetCode()` after `settings.redeem`, as it does for the preview seed.
  `settings.promoAchievementCodes` records exactly which codes the unlock wrote — only ones still
  locked — so `GLASSRESET` revokes those and **never a badge earned by studying**. The list is
  cleared by Reset progress, Erase everything and a backup restore, all of which replace the
  achievement rows it describes. Not a security boundary — see §8.30.
- **`GLASSLOCK` locks everything**: `GLASSRESET`'s shop and coin reset, plus **every**
  achievement row deleted, earned by studying or not (`AchievementService.revokeAll()`, called
  from `AppStore.applyLockCode()`). It is not permanent, and that is the rules working: each one
  reads a lifetime figure, so the next finished session earns back whatever the record supports,
  with its coins, celebrating the two rarest. That makes it the way to replay the celebration and
  the wallet stow on a phone. It is also a repeatable coin source, which matters nothing while
  `GLASSUNLOCK` hands out 9,999.
- **`GLASSPREVIEW` is `#if DEBUG` only**, and the asymmetry is the point. The other two are safe to
  treat as public because the worst they cost a curious student is a cosmetic they did not earn.
  This one calls `resetProgress` before it seeds, so in a shipping build it would erase a
  student's whole history behind a string §8.30 says is recoverable in minutes. It builds the App
  Store screenshot phone — twelve days of history, a live streak, real indicator mastery — through
  the app's own funnels (`PreviewSeed.swift`), so the seeded state is internally consistent rather
  than merely full. Screenshots come off a Debug build, which is pixel-identical for the purpose.

**The bunny** (`Bunny.swift`, `BunnyCompanionView`) is a 600-coin companion in the bottom-right of
every screen. **Owning it and showing it are separate**: `settings.companionEnabled` gates the
layer, and the Shop's companion card carries a Turn off / Turn on switch rather than the inert
"In use" label every other category gets. It is the one purchase that follows you onto every
screen, so a student revising is allowed to want quiet without buying their way back in. The
switch is `toggleCompanion()` and is kept apart from `select` on purpose — `buy` routes through
`select`, so a toggle there would have turned the bunny off at the moment it was paid for. The
row reads "Off" rather than "Owned" in that state, because "Owned" is true either way and does
not explain a missing bunny. 22 sprites in `Resources/Bunny/`. Three events carry *what happened* rather than just
that it happened — `correctAnswer(run:)`, `wrongAnswer(run:)`, `mockFinished(percent:)` — so a run
of three earns the big face and one right answer does not, and a mock scored 12% does not draw the
same face as one scored 95%. Two rules it must keep: **celebration climbs with the size of the
thing**, and **nothing aimed at the student is ever harsher than concern**. It never appears on the
intro, the privacy gate or onboarding, and never takes a touch.

---

**Web preview** — `index.html` + `web/` at the repo root: a static recreation of the app for
browser viewing, deployed from the `web-only` branch. Not part of the iOS target.

---

**Nothing in the sample bank is Ontario-specific any more, and that was reported as a visible
"Ontario section".** It was: `Ontario` was the **third most common tag in the whole bank** — 53
questions — so it surfaced as a topic everywhere topics are listed, and thirteen more mentioned
provincial law without carrying the tag. DECA's exams are not provincial, so the bank should not be.

Sixty-six questions were touched and **the bank is still 3,000**:

- **Sixty-two were generalised to the principle they were always testing.** "Under Ontario's
  Occupational Health and Safety Act" became "Occupational health and safety law", the OSC became
  "a securities regulator", OSAP became government student aid. These questions were never really
  about Ontario — they were about work refusal, securities disclosure and grants-versus-loans,
  wearing a provincial label.
- **Four were replaced outright**, because their *fact* was Ontario-only and generalising it would
  have made the answer wrong: the 44-hour overtime threshold, the rent-deposit rule, the
  damage-deposit prohibition, and what marriage does to a will. Their keys, clusters, difficulties
  and indicators are unchanged; the stems are new.
- **The Ontario-only tags went too.** `OHSA`, `AODA`, `ESA`, `Arthur Wishart Act`, `OSAP`,
  `OSC` and `estate administration tax` would each have become a section of their own — the same
  defect under a different name. They are now `health and safety`, `accessibility`, `employment
  standards`, `franchise law`, `student aid`, `securities regulation` and `probate`.

**That cleanup used `seedVersion` 5.** Without the bump it would have reached nobody who already had the app: `seedIfNeeded`
only ever inserts, and `refreshSampleContent()` runs on a version change (§4). The one cost is
recorded in the constant's own comment — a mistake logged against one of the four replaced
questions now points at a stem the student never saw. Four rows out of the 3,000 then in the bank, against leaving
provincial law in a bank used outside the province.

The §2.5 disclaimer is untouched in all 84 files; it is the one place "DECA Ontario" still appears,
and it has to.

**`Canada` is the next tag down, at 110 questions, and was deliberately left alone.** It is a
larger question than the one asked, several of those questions are about genuinely Canadian
instruments a DECA Ontario student is examined on, and it should be a decision rather than a
side effect of this one.

## 7. The local AI coach — read before touching

`LocalModelService` offers an optional **808 MB** download of Llama 3.2 1B Instruct (Q4_K_M),
Wi-Fi enforced at the socket, SHA-256 pinned, excluded from backup, deletable. It is offered
**only** where Apple Intelligence is unavailable.

**Both tiers now work.** `CoachEngineFactory` builds the engine, `AppStore` attaches it whenever
the model file is present, and `FoundationModelFeedbackService.generate()` falls through to it
when Apple's model is out of reach — so explanations, roleplay coaching and Quick Think feedback
all reach it through the funnel they already used. Weights are freed on `.background`, not
`.inactive`, because dropping a gigabyte every time someone opens Control Centre would cost more
than holding it.

`AIAvailability` gained a sixth case, `.localCoachAvailable`, so Settings can say the local coach
is running instead of reporting the device unsupported while AI visibly works. The five required
status strings (§4) are untouched.

**The runtime is in and compiling.** `mattt/llama.swift`, pinned at exactly `2.10199.0`, product
`LlamaSwift`, added to the app target. **Not `ggml-org/llama.cpp`** — that repo has no
`Package.swift` and Xcode refuses it; that wrong URL sat in this brief for months. llama.swift
wraps llama.cpp's own precompiled XCFramework, so nothing builds from source and the C API is
upstream's. Its minor version *is* llama.cpp's build number (`2.10199.0` ≙ `b10199`), which is
why the pin is exact — "up to next major" would accept any future llama.cpp build.

`LlamaCoachEngine` is guarded by `#if canImport(LlamaSwift) || canImport(llama)`, so a direct
XCFramework drop-in also works.

**The offer is gated on `CoachEngineFactory.canRunLocalModel`**, not on a hand-set flag. No
runtime linked means no offer, because a student who downloaded 808 MB and got nothing back is a
feature that does not function — a plausible App Review rejection. Adding the package switches
the offer back on by itself, and a model stranded by an earlier build is deleted on launch.

**Superseded: it runs on the user's phone, and §22 is how it is used now.** What this said before: it compiles and the Swift wiring is sound, but no `llama_*` call
has ever run. Device testing has to answer four things: does the GGUF load, is a 1B model's
output actually usable, is first-token latency short enough that a student waits, and does the
app survive ~1 GB resident on a 4 GB phone.

---

## 8. Gotchas already paid for — do not rediscover these

1. **`import Combine` is required explicitly** (`SWIFT_UPCOMING_FEATURE_MEMBER_IMPORT_VISIBILITY`).
2. **Don't add `@retroactive Identifiable` to `UUID`.** Wrap it (see `AttemptReview`).
3. **A view reused across queued events keeps its `@State`.** Fixed with a `startedFor` guard,
   `.onChange(of: event.id)`, an unanimated `resetState()`, and `.id(event.id)`.
4. **`fullScreenCover` covers overlays.** Hence `CelebrationLayer` + `AppStore.fullScreenLayers`.
5. **`NavigationStack` swallows a parent's `safeAreaInset`** — hence the `bottomBarInset`
   environment key consumed by `appCanvas()`.
6. **`Glass.clear` is too transparent for labels.** Use `.regular`.
7. **`UIFontMetrics.scaledFont` inside a `static let` caches forever and kills Dynamic Type.**
   Use `Font.custom(_:size:relativeTo:)`.
8. **Google's static Manrope instances all report the PostScript name `ManropeExtraLight-*`.**
   `Font.custom` resolves by PostScript name, so all three weights would collapse to one. The name
   tables were rewritten by hand. Same class of problem as instancing Fraunces previously.
   Manrope is no longer shipped, but the trap belongs to `Font.custom`, not to that family:
   **check the PostScript names of any new family before adopting it.** Area Inktrap's are
   distinct per cut (`AreaInktrap-Black`, `-SemiBold`, …), which was verified before the swap.
9. **`SwiftUI.StrokeStyle` argument order is `lineWidth, lineCap, lineJoin`.**
10. **A modifier's `body` only re-evaluates per frame if it conforms to `Animatable`** — why
    `TopSpin`, `CountingNumber`, `TracedGlyph`, `PenStroke` and `PenTip` conform.
11. **Nested `ObservableObject`s don't propagate.** Fixed with a `settingsBridge` piping
    `settings.objectWillChange` into `store.objectWillChange`.
12. **Widgets can't sample the wallpaper.** The system paints glass *behind* them, so the widget
    must leave `containerBackground` translucent. **Lock-screen (accessory) families must still
    adopt the API even though they must not paint one** — a widget view that never calls
    `containerBackground` is replaced wholesale on iOS 17 by the words "Please adopt
    containerBackground API". Declaring it empty (`accessoryWidgetContainer()`) and omitting it
    are not the same thing, and the difference is invisible in a build: it compiles, and the
    placeholder only appears on a real lock screen.
13. **`CFBundleName` derives from `PRODUCT_NAME`.** A stale widget label is a SpringBoard cache.
14. **A shine sweep offset outside a view's bounds needs `.clipShape`.**
15. **`.frame(maxWidth: .infinity)` makes a badge greedy inside rows.** Gate it.
16. **Intro audio is deliberately not stopped on dismiss** — the player lives on `SoundEffects`.
17. **Glass letterforms are filled *and* stroked with a round join**, not stroked outlines.
    Stroking the contour alone gives hollow balloon letters. `inflate` is the tuning knob.
18. **A ring's tip highlight belongs at radius `min/2`, not `(min - lineWidth)/2`.** `.stroke`
    centres the line on the circle's path; the border-inset radius leaves a stray dot beside the
    arc. Hit once in the app and pre-empted in the widget.
19. **Resolve anchors and draw overlays in the same coordinate space.** The guide's cutouts landed
    high by exactly the top inset because the host resolved in safe-area space while the shape
    expanded with `ignoresSafeArea()`. The *hosting* `GeometryReader` should ignore the safe area;
    nothing inside should expand separately.
20. **`UserDefaults(suiteName:)` does NOT return nil when the process lacks the App Group
    entitlement.** It returns an object whose store failed to open, and every access logs
    "invalid reuse after initialization failure". Probe
    `containerURL(forSecurityApplicationGroupIdentifier:)` instead — that does return nil.
21. **`SWIFT_DEFAULT_ACTOR_ISOLATION = MainActor`** means plain types are implicitly main-actor.
    Constants read from `nonisolated` delegate callbacks or `Task.detached` need `nonisolated`.
22. **`getBBox()` on SVG `<text>` returns the font's layout box, not tight ink bounds** — fitting
    to it scaled the web wordmark unevenly. Bake the glyph outline instead. (Web preview only.)
23. **`.kicker()` and `.appKicker` do not exist.** §5 of this brief listed them as design-system
    roles for years and they were never in the code. Eyebrow text is `.appCaptionBold`.
24. **llama's sampler chain is `UnsafeMutablePointer<llama_sampler>?`, not `OpaquePointer`.**
    The model and context handles really are opaque; the sampler is typed *and* optional.
    Mixing them up was the only thing that failed to compile on the first llama build.
25. **An annotated tag is a tag object wrapping a commit, and a branch must point at a commit.**
    `git push versions refs/tags/X:refs/heads/X` therefore sends the wrong object type. GitHub
    rejects it with an unexplained `! [remote rejected] (failed)` and **`--dry-run` does not
    catch it**, because the check is server-side. Dereference with `^{}` — see §10.
26. **`bank.add`/`bank.update` sanitise; nothing else may write a question.** An imported
    `correctIndex` of 5, or three choices instead of four, decodes happily and then indexes out
    of bounds in `explainAnswer` — tapping "Explain with AI" crashed the app. `InputSanitizer`
    fixes this at that one boundary, which is why all four write paths must keep going through
    those two methods.
27. **`Font.custom(...).weight(.bold)` does nothing on a single-weight family.** Weight resolves
    *within* a family, and a family of one resolves back to itself — no synthesis, no warning, no
    changed pixels. It compiled and looked deliberate for a whole commit. Michroma Bold had to be
    generated for this reason; Area Inktrap ships nine real weights, so the trap is dormant rather
    than fixed — it returns the moment a single-cut face is used again.
28. **A zero-height view is still a stack child and collects spacing on both sides.** Cost twice:
    `ScrollOffsetProbe` as the first item of a `VStack(spacing: 32)` pushed every screen's header
    down by a full section gap (now applied as `.scrollOffsetProbe()`, an overlay), and a `VStack`
    wrapping two failed `if`s would have left 48pt of empty column. Guard the *contents* before
    building the container, not after.
29. **`Path.intersection` is iOS 17.** The floor is 16.4, so half-ellipses are built from a
    transformed unit arc instead (`HalfEllipse` in `HamsterAvatar`).
30. **Swift stores string literals of ≤15 UTF-8 bytes inline, not in `__TEXT,__cstring`.** So
    `strings` will not print `GLASSUNLOCK`, but that is an accident of length rather than
    protection — a 16-byte code *would* be plain text, and either way a debugger finds it in
    minutes. Verified against the Release binary. Never gate anything behind a promo code that
    would matter if bypassed.
31. **`isReady` must mean "loaded *or loadable*".** `LlamaCoachEngine` reported only "loaded", and
    since `isUsable` gates `generate()`, `generate()` is the only caller of `loadIfNeeded()`, and
    `loadIfNeeded()` was the only thing that set the flag, it could never become true on any
    device. A student downloaded 808 MB and Quick Think still offered the self-check. A failed load
    latches so a corrupt model reports unavailable rather than promising AI and returning nothing.
32. **Xcode `pngcrush`es loose alternate-icon PNGs into Apple's CgBI variant.** iOS reads it
    natively; PIL and most tools cannot. A bundled alternate icon that looks corrupt is not.
33. **`actool` merges its primary icon into a hand-written `CFBundleIcons` dict.** With a manual
    `CFBundleAlternateIcons` present, `CFBundleIconName` lands *nested* under `CFBundlePrimaryIcon`
    rather than at the top level. Check the nested path before concluding the primary icon is
    missing.
34. **A local `AVAudioPlayer` is deallocated the moment the function returns** and never makes a
    sound. `SoundEffects.preview` holds its own player in a property — its own, so auditioning a
    pack in the Shop cannot evict the cached cues or leave the wrong pack loaded.
35. **Swift's `Hasher` is salted per process, so `hashValue` differs between launches.** Anything
    that has to reproduce a result later — a shuffle a review screen replays, a deterministic
    seed — needs its own stable digest. `UUID.stableSeed` in `ChoiceOrder.swift` is FNV-1a over
    the sixteen bytes for exactly this reason. `SystemRandomNumberGenerator` cannot be seeded at
    all, hence `SplitMix64`.
36. **Fixing "the correct answer is the longest" by lengthening one distractor creates a worse
    tell.** It drops the longest rate below chance and parks the answer at second-longest, which
    a student reads as "never the longest" — a free elimination — or "always in the middle",
    which narrows four options to two. Hospitality went 87% → 8% longest and 61% second before
    this was caught. The measure that does not lie is the *rank* spread, and it has to be levelled
    in all four directions at once. Terminology questions have a floor: the BCG cells are "cash
    cow", "star", "question mark" and "dog", and padding those to match wrecks the question.
37. **A presented question is not a storable question.** `QuestionData.canonicalOrder` records the
    shuffle applied for one presentation and is deliberately outside `CodingKeys`, so an export
    carries the bank's order rather than one student's deal. The two funnels that persist an
    index — `AppStore.recordAnswer` and `MockExamService.saveAttempt` — call `.canonical()` and
    `.canonicalIndex(for:)` first. Writing a presented copy straight to Core Data would reorder
    the stored choices and silently invalidate every earlier answer's `selectedIndex`.
38. **A downloaded model is not a working model.** `LocalModelService.state` reaches `.ready` on
    file presence and a SHA-256 match — it knows nothing about whether llama can load the file.
    `LocalAICoachCard` rendered that state as a green "AI coach installed and running on this
    phone", so a student whose engine had latched a failed load (§8.31) got a tick on one screen
    and "unavailable" on the next, with no way to tell which was lying. The card now reads
    `ai.localCoachFailedToLoad`, which stays false on a fresh install — `isReady` means "loaded
    *or loadable*", so it only flips after a real failed load, at the moment `generateLocally`
    calls `refreshAvailability()`. **Keep file state and engine state apart wherever either is
    shown.** The card observes `ai` directly rather than through `AppStore`, because nested
    `ObservableObject`s don't propagate (§8.11) and `AppStore` bridges only `settings` and
    `localModel`.
39. **`.gesture()` and `.onTapGesture` on the same view compete, and the tap loses.** `TiltCard`'s
    `.press` activation sequences a long press before a drag, and that sequence starts tracking the
    moment the finger lands. A quick tap fails the long press, but SwiftUI does not hand the touch
    back to a competing `TapGesture` — so `onTap` never ran in `.press` mode at all. The one place
    that used it, the achievement rows on Progress, advertised "tap to replay" in its own section
    header and did nothing. The tap is now attached with `.simultaneousGesture`, which never
    arbitrates. A hold is told apart from a tap by `pickedUp` **and** a `putDownAt` timestamp,
    because the tilt gesture and the tap recogniser are told about the same lift in an undefined
    order — one flag alone loses the race in whichever direction it is not checked. This shipped
    because `.touch` mode reports its own taps from the drag's `onEnded` and was the only
    activation ever exercised: two call sites, and the working one is the celebration badge.
40. **Restricting the device family does not restrict the destinations.**
    `TARGETED_DEVICE_FAMILY = 1` governs what the App Store lists and what `UIDeviceFamily` says;
    Mac Catalyst, "Designed for iPad" on Apple silicon, and the visionOS compatibility target are
    each a *separate* build setting that defaults to available. Setting one and assuming the rest
    followed is the easy mistake — see §1 for the four keys and where each belongs. Related: the
    `ITMS-90892` "missing 152×152 iPad icon" warning is a *device-family* symptom, so the fix is
    to stop claiming iPad, never to generate iPad icons for a platform the app dropped.
41. **A flat-white highlight is invisible on a light card.** `TiltCard`'s glint, the celebration
    badge's sweep and the achievement badge's were all `.white`, which is correct on a dark
    surface and does nothing on `#FDFDFD` — there is no headroom above it. In light mode a card
    leaned toward the touch and simply did not change. Anything that means "lit" on a two-tone
    palette has to follow the ink: `Color(lightHex: 0x000000, darkHex: 0xFFFFFF)`, which reads as
    a shade under the finger in light and the specular it always was in dark.
42. **A static stored property is illegal on a generic type.** `TiltCard` is generic over its
    content, so `private static let glintInk = …` will not compile; make it `static var { … }`.
    The error names the rule but not the fix.
43. **Deleting a registered font file does not unregister it.** `UIAppFonts` in the Info.plist and
    the files in `Fonts/` are two lists, and a name left in the plist whose file is gone fails
    silently — `Font.custom` falls back to San Francisco and the app merely looks slightly wrong.
    Both targets have their own pair of lists. Verify against the built bundle rather than the
    source tree:
    `/usr/libexec/PlistBuddy -c "Print :UIAppFonts" <path>/Info.plist` against `ls <path>/*.otf`.
44. **`WidgetPalette` ends in `Palette`,** so a `sed` over `Palette\.gold` rewrites the widget's
    call sites too and leaves them pointing at a member the widget does not have. It is a build
    error rather than a silent one, but the fix is to rename the widget's property to match, not
    to revert — the two palettes are meant to stay in step (§5).
45. **Every authored question batch leans "correct answer is longest", every time.** Measured
    across six batches before correction: 43.6%, 54.8%, 53.3%, 53.3%, 61.1% and 63.3%, against a
    25% target. Nobody intends it — a correct answer is the most complete statement on the screen
    unless something stops it being one. Budget nine to twelve re-words per thirty-question batch,
    and make them by giving a distractor real content or by tightening the answer. **Never by
    padding**, which is how the second tell was made (§8.36).
46. **A `.dictionaryResultType` fetch reads the store, not the context.** It cannot honour
    `includesPendingChanges`, so rows inserted but not yet saved are invisible to it.
    `NSManagedObjectContext.values(of:entity:as:)` exists because `seedIfNeeded` runs before the
    first frame on every launch and only needs the set of ids already stored — it was
    materialising every question row, sorted, and faulting each to read one property, which is
    free at 600 rows and not at 3,000. The constraint it buys: **fetch before inserting into the
    same entity, or save first.** Getting that wrong seeds a duplicate of every row, which is
    exactly what the stable ids exist to prevent.
47. **Nothing was checking the arithmetic, and a question shipped with the wrong answer marked
    correct.** `pfl-198` asked whether $3,000 now beat $3,600 in two years at 8%. The answer is
    the later sum — $3,600 / 1.08² = $3,086 — and the wrong option was marked. `check_questions.py`
    passed it, and could not have done otherwise: it verifies that the `"Correct."` rationale sits
    at `correctIndex`, which says nothing about whether that index is right. **A structural
    validator cannot see a wrong answer.**

    Any question tagged `calculation` now carries a `check` expression in its batch, evaluated by
    `emit_questions.py` and compared numerically against the correct choice — 0.5% tolerance
    normally, 5% where the choice says "about" or "roughly". A boolean check covers the questions
    whose answer is prose the arithmetic supports ("demand is inelastic", "Project A"). It caught
    a genuinely wrong check expression on its first run, which is the right kind of noise. `check`
    never reaches the Swift; it is a tool-only field.

    The rule this leaves: **verify every calculated answer with an interpreter, not by eye.** The
    gate only checks what the author thought the arithmetic was.

48. **An invented performance-indicator code is invisible to every check and shows on screen.**
    Six questions in a draft batch were tagged `FI:085`, `FI:340`, `FI:341` and four others that
    look exactly like real codes and are not in `SeedIndicators.swift`. Nothing caught it —
    `check_questions.py` never looked at the `pis` field at all, both configurations built clean,
    and the app seeds the question happily. What happens then is in
    `PerformanceIndicatorService.makeRow`, which sets `row.text = SeedIndicators.text(forCode:) ?? code`:
    the fallback means the Progress screen grows an indicator row, and `suggested()` a live focus
    chip that routes into a practice session, **labelled with the bare string "FI:085"** where a
    sentence should be.

    `emit_questions.py` now parses the codes out of `SeedIndicators.swift` and fails any batch
    using one that is not there. The committed bank was audited and was clean, so this never
    shipped. Same shape as §8.47: structurally valid, compiles, seeds, and is wrong on the glass.
    **When a new field is added to authored content, ask what validates it before writing a
    thousand of them.**

49. **`.delay()` composed onto `.repeatForever()` defers the first iteration only.** Every pass
    after it runs back to back. `MetalSheen` claimed "a long loop with a rest between passes" in
    its own comment and never took one — and its band was 0.42w travelling 1.7w, so it was on
    screen for nearly all of that anyway. A glint that never leaves is a glow. The way to buy a
    dwell is to **travel far past the clip**: a duty cycle of 13% with the loop's instant reset
    happening where nobody can see it.

50. **A gradient that fades on two sides is a rectangle on the other two.** `MetalSheen` was a
    `LinearGradient` fading left-to-right, given the button's full height with square ends, then
    rotated 16° — so the thing sweeping across was two hard diagonal edges. It looked like a
    rectangle because it was one. Anything meant to read as light has to fall off on **all four
    sides**; a vertical mask is what turns a band into a lens.

51. **`Color(lightHex:darkHex:)` is already a `UIColor(dynamicProvider:)`, and the trait collection
    it receives carries `accessibilityContrast`.** So Increase Contrast is a one-initialiser change
    that every `Palette` role inherits with zero call-site edits — not the hundred-site job it
    looks like. The same applies to anything else on `UITraitCollection`.

52. **A value assigned in `init` never fires its own `didSet`, so it is never persisted.**
    `UserSettings.appearanceRaw` defaulted to `.dark` in the initialiser and only reached
    `UserDefaults` if a student actually picked a theme. Two consequences, both easy to miss:
    flipping such a default silently changes **existing** installs, and a value the user never
    touches is re-derived from the fallback on every launch — so writing it explicitly at the end
    of a setup flow is load-bearing rather than tidy.

53. **`strokeBorder` insets by half the line width, so a dash pattern runs on a smaller circle than
    the frame.** Computing the tooth spacing from `size` rather than `size - lineWidth` spaces the
    teeth for a perimeter the stroke never travels and leaves a ragged seam where the pattern
    wraps. `CoinFace`'s milling is the one place this matters so far.

54. **A generic view cannot be constrained to a modified `Image`.** `CoinFace` is generic over its
    relief, and `Image(systemName:).font(...)` returns an opaque `some View` that cannot be named
    in a `where` clause — `where Relief == Image` will not compile. Give the relief its own named
    type (`CoinStar`) rather than reaching for `AnyView`. Related to §8.42: generics in this
    codebase keep finding the edges of what the type system will say out loud.

55. **A curve that claims an overshoot may not have one, and only the number will tell you.**
    `ThinkingMatrix`'s first arrival curve measured a peak scale of exactly **1.000** — the bump
    was landing during the rise, which is a wobble on the way up rather than an overshoot at the
    top. It looked plausible in a rendered filmstrip, where a 12% scale difference is easy to miss.
    Weighting it late fixed it. **Sample the curve and print the peak**; §12's measure-don't-eyeball
    rule applies to motion as much as to layout.

56. **Structure has to survive the whole path, and this one was flattened twice.** Every piece of AI
    text in the app arrived as a single grey slab, and no amount of work in the views could have
    fixed it: `explainAnswer`, `studyAdvice` and `roleplayTips` each ended by telling the model
    "no bullets, no headings", and `sanitize` then stripped `- ` and `* ` off any line that came
    back structured in spite of that. Two independent flatteners, either one of which was enough
    on its own. **The prompt, the sanitiser and the renderer are one decision** — a change to any
    of the three without the other two does nothing a student can see.

57. **`lineSpacing` is a fixed point value and does not scale with Dynamic Type.** Manrope's own
    line box is 1.366 em, so 2.9pt at 16pt buys 1.55 em — and that same 2.9pt against a line box
    three times taller buys 1.43, thinning out at exactly the setting where a long passage needs
    the leading most. `@ScaledMetric` holds the *ratio* instead, and it can be assigned in `init`
    (`_lead = ScaledMetric(wrappedValue:relativeTo:)`), so the base can come from a style rather
    than from a literal. Related, and the reason a lead-in label can sit inside a paragraph: a font
    set on one side of a `Text` concatenation wins over the font applied to the result.

58. **A curve can be continuous and still have a corner in it, and the corner is what the eye
    catches.** `ThinkingMatrix`'s overshoot was `sin(πu)` over the arrival, which is zero at the
    top — so the scale curve had no jump and looked correct by every check §8.55 prescribes. But
    the sine *arrives* at zero at full speed and the term then stops being applied, so the slope
    jumped **3.2 per cycle** at exactly the moment the dot was supposed to settle: about 0.07 of
    scale in a frame, once per dot per cycle. That is a catch rather than a landing. `sin²(πu)`
    brings the slope to zero along with the value and costs nothing else — the amplitude retunes
    from 0.35 to 0.60 for the same 1.10 peak. **Check the derivative either side of every seam,
    not just the value**; §8.55 said to sample the curve, and this is the second thing to sample.

59. **A loop that has a wave in it needs the wave to fill the loop.** The first ripple pass copied
    the reference's ring spacing exactly and inherited a defect the reference's own demo has: the
    wave crossed the grid in 27% of the cycle and the remaining 73% was decay, which measured as
    354ms of every 820 with nothing lit — read on the glass as "it does not run smoothly", which
    is what the student called it. The fix was spacing, not speed: N wavefronts want to sit
    **1/N of the cycle apart**, which is the only arrangement where the next wave starts as the
    last one lands. The number to measure is not the frame rate or the easing, it is **the longest
    stretch in which nothing is moving** — 354ms against 28ms is the whole difference, and neither
    figure is visible in a still.

60. **A fix applied in the app does not reach the widget, and the widget will not tell you.** The
    extension cannot import the app (§4), so every shared idea exists twice and only one copy gets
    maintained. Three of this brief's own entries had already recurred in `DECAStudyWidget/` and
    were still there long after the app was fixed: **§8.41's white highlights** — every hairline in
    the extension was `Color.white` at low opacity, which is invisible on a light surface, the
    exact defect `TiltCard` and both badges were fixed for; **§8.43's font registration** —
    `Manrope-Medium.ttf` was listed in the extension's `Info.plist` and was not in its `Fonts`
    folder, which fails silently to San Francisco; and **§5a's contrast rule** — white text on a
    filled accent tile measured **2.77:1** in dark mode, where the app uses `Palette.canvas` for
    exactly this and gets 7.59. Also two generations of stale correction: a `minimumScaleFactor`
    and its comment still sized for Michroma's 0.951 em digits, under Instrument Serif's 0.460.
    **When you fix something in `Core/` or `Components/`, grep `DECAStudyWidget/` for the same
    shape before closing it.** The widget builds clean either way.

61. **SwiftUI's accessibility environment values are read-only, so an app cannot override them.**
    `EnvironmentValues.accessibilityReduceMotion` is declared `{ get }` — the same for
    `accessibilityDifferentiateWithoutColor`, `accessibilityReduceTransparency` and
    `colorSchemeContrast`. Only the underscored `_accessibilityReduceMotion` has a setter, and SPI
    cannot ship. So the one-line implementation of "let the student turn Reduce Motion on for this
    app only" — inject the system key at the root and let every existing reader pick it up — does
    not exist, however much it looks like it should. What works is **the app's own keys**, resolved
    once above `RootView` as `system || the student's choice`, with every reader swapped over; keep
    the readers' variable names and the call sites do not change at all (§5c did 62 declarations
    with one `sed` and touched no view body). Two things to know: the resolver **has to sit above
    `RootView`**, in the app entry, because a view cannot read an environment value its own body
    injects; and `dynamicTypeSize` is the exception that *is* settable, where a partial range
    (`.dynamicTypeSize(.xLarge...)`) sets a floor and a plain value would shrink text for anyone
    already above it. Check the SDK's `.swiftinterface` for `{ get }` vs `{ get set }` before
    designing around a settable environment value — SwiftUI's live in **SwiftUICore**, not SwiftUI.

62. **Text drawn in the same colour as its own plate fails contrast, and it looks deliberate.**
    The widget's `glassChip` fills a capsule with `tint.opacity(0.16)` and `WidgetStat` fills a
    plate with `tint.opacity(0.13)`, and both then set the text in that same `tint` — so the
    figure is a colour on a wash of itself, and the ratio is fixed by the alpha rather than by
    anything anyone chose. Measured on the widget's own materials: `emphasis` on an emphasis chip
    is **3.67 in light and 2.89 in dark**, and `emphasis` on an emphasis plate is 3.82 / 2.99.
    Every one of those is under the 4.5 an 11pt caption wants, and the dark pair is under 3 even
    at the large-text threshold the 21pt figure qualifies for. This is shipped, in three chips and
    four stat cells.

    Found while making the streak flame orange, because orange makes it *worse* in light — flame
    text on a flame chip is 2.64. The fix is that **the glyph keeps the colour and the text takes
    `textPrimary`**, which reads 15.55 / 10.61 on the chip and 16.14 / 11.19 on the plate: the
    glyph is hidden from VoiceOver and the figure beside it carries the fact, so the colour is
    spent where it costs nothing. `Label` will not do this — `foregroundStyle` colours its glyph
    and its text together — so the two have to be an `HStack`. **Now closed everywhere**: all
    seven chips and all six stat cells. `WidgetStat.valueTint` existed for one commit as the
    streak's opt-out and is gone — the value is always `textPrimary` and the parameter with it,
    since every caller had the same defect.

    **A lighter wash does not rescue it, and that is what makes this a rule rather than a tuning
    problem.** Scanned from 0.16 down to 0.04, the worst tint moves only **2.64 → 3.04** — the
    relationship is bounded, because the plate follows the very colour it is meant to contrast
    with. So: a self-tinted background can never give its own colour enough contrast, and the
    moment a component fills from `tint` it has forfeited `tint` as a text colour. `accent`
    happens to clear 4.5 at 6.44 / 4.77 and was moved anyway, because that is luck rather than
    design and it is one palette change from not. Both `glassChip` and `WidgetStat` now carry the
    rule in their own doc comments, where the next caller will actually meet it.

63. **`Text("\(anInt)")` groups its digits and a String interpolation does not.** The first goes
    through `LocalizedStringKey`, which formats the integer for the locale; the second is a plain
    Swift `String` and prints the digits raw. So `CreditsPill` drew **1,240** and Study's Library
    card, one screen away, drew **15000 questions to browse** — same app, same kind of figure, two
    renderings, and nothing about either call site looks different. Any count a student reads that
    is built into a `String` needs `.formatted()`.

64. **A seeded fixture can be structurally correct and still miss a whole screen.** `PreviewSeed`
    recorded 55 answers with `sessionID: nil`, which is a legal call, and `recordAnswer` only
    writes a `CDPracticeAnswer` when it is *given* a session id. Nothing failed: streaks, mastery,
    the notebook and the review queue were all correct, and Progress's entire Accuracy group
    simply was not there. The screen that was meant to be photographed was the thing that noticed.
    **A fixture has to be checked against the screens it exists for, not against the model.**

65. **The same threshold has to live on both sides of a feature or one of them is wrong.**
    Progress's "By topic" rows are sorted weakest first with no minimum, so on a phone with 55
    answers **four of the six slots read "0 of 1 · 0%"** — a tag with one wrong answer outranking
    every topic the student actually keeps missing. `requestAdvice`, thirty lines away in the same
    file, already filtered `total >= 2` before telling the model what was weak. The prompt and the
    screen disagreed about what a weak topic is, and the screen is the half a student reads.

66. **A conditional modifier at the root is a state-destroying switch, and nothing about it looks
    like one.** `AccessibilityPreferenceResolver` applied the Dynamic Type floor through a
    `@ViewBuilder` if/else — `content.dynamicTypeSize(floor...)` for Larger and Largest, bare
    `content` for System — which is a `_ConditionalContent` sitting directly above `RootView`.
    SwiftUI treats its two branches as different views, so **crossing System ↔ Larger tore down
    the whole app**: `OnboardingView`'s `@State act` went back to `.prologue`, and a student who
    tried the picker in chapter V had to redo the entire flow. In Settings the same crossing reset
    `RootView`'s tab to Study and popped them out of the Accessibility screen. Neither is visible
    in a build, in a diff or in a validator — and Larger → Largest stays inside one branch and
    works fine, so half the picker behaves.

    §5b already knew this rule and wrote it down for a **layout** helper: `AdaptiveStack` uses
    `AnyLayout` rather than an `if` precisely so `AppSegmentedPicker`'s `matchedGeometryEffect`
    capsule is not torn. What that entry did not say is that it applies with far more force to a
    **modifier**, because a modifier's branches are the whole subtree rather than one row.

    The fix is to make the no-op branch a real value instead of a missing modifier: `.system`
    floors at `.xSmall`, the bottom of `DynamicTypeSize`, so the range contains every size, the
    clamp cannot bite, and one view type serves all three options. **Any setting that switches a
    modifier on and off above the screens must find a value that means "off", not an `if`.**

67. **A preference reduced across every mounted screen answers a question about all of them, and
    the question was about one.** `ScrollOffsetKey` gathers the scroll offset of every screen in
    the tree and `StatusBarScrim` reads the result at the app root. It reduced with `min`, and its
    own comment named the case it was written for — "a pushed screen can briefly overlap its
    parent" — and then picked the wrong one of the two: **the minimum is the screen you have just
    left.** Two visible defects, reported together as a black bar at the top of the screen:

    - **On every tab change it flashed.** `onChange(of: tab)` sets `scrolled = false`, but both
      screens stay mounted for the length of the page animation and the outgoing one is still
      scrolled, so `min` flipped the scrim straight back on and off again underneath it.
    - **Pushing a screen from a scrolled root tab left it lit.** The parent keeps publishing while
      it is covered, the pushed screen publishes nothing at all — only the four root tabs and
      `PrivacyPolicyScreen` carry a probe — so the aggregate never moved off the parent's offset.
      The scrim then sat over the pushed screen's navigation bar as a solid slab of canvas, on a
      screen that had not been scrolled at all.

    **The frontmost screen is always the least scrolled**, because a tab you have just selected
    and a screen you have just pushed both start at the top. So the reduce is `max`. That forces
    the value optional: every offset is ≤ 0, so a `defaultValue` of 0 wins every maximum and the
    scrim would never light. `nil` means "nobody reported", which is the distinction `min` never
    needed and `max` cannot work without.

    **`max` fixes the tab flash and cannot fix the push**, because the pushed screen contributes
    nothing to a maximum either. That half needs a second signal, and the general rule behind it
    is worth more than the fix: **an overlay drawn at the app root has to know when a screen with
    its own chrome is in front of it.** `ScreenChromeTally` counts screens against root tabs;
    every screen already calls `appCanvas()` and exactly the four root tabs already call
    `rootScreenChrome()`, so no call site had to be told about this.

    Both counts use **`transformPreference`, not `preference`**, and the difference is the whole
    reason the tally composes. `preference` *sets*: applied to a view it discards what its
    descendants published for that key, so `rootScreenChrome()` sitting outside `appCanvas()` would
    have replaced the screen count rather than adding to it, and a push nested inside a parent's
    subtree would have vanished. `transformPreference` modifies what came from below, which is why
    it exists.

    **It came back a third time, on a device, as a bar that appears, the page twitches, and it
    goes away** — and `max` has a hole the entry above did not see. It protects the scrim only
    once the new page has *reported*. For the frame before it does, the page being left is the
    only reading in the preference, and if it was scrolled the scrim lit for that frame and then
    faded over its 0.22s. The scrim is the likeliest thing on screen to be the bar: it is a solid
    slab of `Palette.canvas` drawn at the root **above everything, grain included**, so in dark
    mode it is pure black lying across a page the grain lifts to about #0C0C0C, in exactly the band
    around the Dynamic Island. `RootView.select` now stands it down for the whole page change —
    readings are still recorded, in a `ScrollReading` box so a scroll does not re-render the root,
    but none is acted on until 0.6s (0.2s under Reduce Motion) after the tap, when it decides from
    the latest one. That covers the missing-report frame and anything else a page does while it
    is still arriving, without needing to know which it was. **Not seen on a device**: if the bar
    survives this, the scrim is ruled out and the next suspect is a navigation bar shown for a frame
    by each freshly built `NavigationStack` before `rootScreenChrome()` hides it, which would also
    explain a twitch.

68. **A transform composites its subtree at the subtree's bounds, so `ignoresSafeArea()` stops
    meaning anything for the length of an animation.** Reported as a bar at the top of the screen
    after changing pages, and it survived a first fix aimed at the status bar scrim, which was the
    wrong suspect. Two candidates were eliminated by measurement rather than by argument, and the
    eliminations are the useful part:

    - **Not the navigation bar.** `content.id(tab)` builds a fresh `NavigationStack` on every tab
      change and `rootScreenChrome()` hides its bar from *inside* it, which looks exactly like a
      one-frame bar flash. Removing `rootScreenChrome()` from Progress entirely and photographing
      the result showed **no bar at all** — a `NavigationStack` with no title and no toolbar items
      draws nothing either way. A hypothesis that predicts a visible object can be killed by making
      that object permanent and looking at it.
    - **Not the scrim.** `NSLog` in the two preference handlers showed `offset=4.0`, `now=false`
      and `screens=1 roots=1 bar=false` across the tab change, so the scrim was off the whole time.

    What it is: `PageShift` puts the whole screen through `scaleEffect` and `rotation3DEffect`, and
    a transform composites its subtree at the subtree's **layout** bounds. A screen's `appCanvas()`
    ground ignores the safe area, so for the length of every tab change that ground is clipped back
    inside the safe area and whatever sits behind it is what shows at the edges. Behind it was a
    flat `Palette.canvas`, which is **pure black** in dark mode. Measured mid-transition on a
    stretched 3-second page animation, the top strip fell from **11.9 to exactly 0.0** and the
    leading edge from 16.8 to 7.2 — a black band across the top, on every tab change, scrolled or
    not.

    The fix is to put the real ground behind the tab content as well, so the gap has nothing to
    reveal. It costs nothing visually, because `AmbientTexture` fills `Palette.canvas` opaquely
    before its pools: a screen's own copy hides this one completely wherever it reaches. After the
    change the top strip holds **11.7–13.5 across every captured frame of a transition**.

    **Two things about the method are worth more than the fix.** §6's "stretch the duration
    temporarily, catch it, revert" is what made this visible at all — at 0.38s no screenshot lands
    inside the animation, and at 3s every one does; the stretch changes the timing and not the
    geometry, so it proves the shipped case. And `simctl io recordVideo` is **not** an alternative:
    it wrote 2 real frames for 17 seconds of screen, because it only encodes on change and the
    simulator does not push frames the way a device does. Screenshots into a profile of row-band
    luminance is what worked.

69. **A value that changes without an animation cancels the animation already running on it.**
    `AmbientTexture`'s pools drift on a 24-second `repeatForever`, and the scroll parallax was
    added into the *same* `.offset` as the drift. Every scroll frame therefore handed that offset a
    new value with no animation, and SwiftUI treats that the way it treats a drag: the value jumps
    to its target and the animation in flight is dropped. So the **first scroll on every page**
    snapped each pool from wherever the drift had it to the drift's end point, up to 36pt sideways
    and 44pt down, and the drift never ran again on that page. Reported on a device as a twitch on
    the first scroll that never came back, which is exactly the shape: the only thing left to
    cancel was gone after the first frame.

    It was also behind the earlier report of a page that "twitches" after a tab change. A new page
    mounts with a fresh drift, and the first scroll on it is the snap.

    The fix is two modifiers, not one: the drift's `offset` and its `.animation(_:value:)`, then a
    second `offset` outside them for the parallax. Changing the outer one never touches the
    attribute the loop is animating. **Wherever a `repeatForever` animates a property, nothing live
    may feed that same property.** Put the live value in its own modifier outside the animation.
    The other nine loops in the app were checked and all animate constants only.


70. **An animation's duration is not how long it is on screen.** `LiquidReveal`'s flood was
    specified at 0.42s and documented as landing on `Motion.bouncy`'s beat, and it was seen for
    **0.12s**. The push ran to 1, which put the liquid 1.55x past the far corner. So it covered the
    answer 29% of the way through and spent the other 71% travelling off the content at speed,
    where nothing could show it. Found by simulating the union against the answer's own rectangle
    while adding a band of light to its front, and a light that crosses the content in 0.12s is
    not a wave anyone sees. **For anything that sweeps across a bounded area, measure when it
    finishes covering the area, not when its curve ends**, and scale the travel so the two meet.
    Here that meant stopping the push at the coverage point plus 10%, which also turned the end of
    the curve into the liquid settling into the corner, where it had been leaving the frame at
    full speed. (That flood has since been replaced by the iOS 27 drop, which is timed by the same
    rule: `DropShape` was simulated for when it covers the answer, 0.9–1.3s, not only for when its
    springs end.)

71. **A decoration wider than the screen, as a ZStack sibling, widens everything beside it.**
    `AmbientTexture`'s pools are fixed-size circles up to **460pt**, and they sat in a ZStack
    beside `Palette.canvas`, so the ground reported itself 460 wide. `RootView.main` puts that
    ground in a ZStack beside the tab content, and a ZStack lays its flexible children out in the
    union — so **every page was 460 wide and started 29pt off the left edge on a 402pt iPhone
    Pro** (cut off both sides) and 10pt too wide each side on a 440pt Pro Max (gutters halved,
    which looked fine). Plain Background removed the pools, so turning it on "pulled the margins
    in" — it was the only setting that showed the correct layout. `IntroBackdrop`'s 420pt pool did
    the same to onboarding by 9pt a side. Both now draw their pools as an **overlay on the
    canvas**, which is sized by what it sits on and cannot widen it. Found by laying the same tree
    out headless in an `NSHostingView` at 402×874 and printing frames — no simulator: content
    measured `(-29, 0, 460, 874)` before and `(0, 0, 402, 874)` after. **Any decorative view
    larger than the smallest phone goes in an overlay or background, never a ZStack.**

72. **A press-activated gesture is scroll-safe only while something else on the screen is not.**
    The achievements list wrapped every *earned* row in a `TiltCard(activation: .press)`, and
    §5 recorded `.press` as the scroll-safe activation. It picks the card up after a **0.16s**
    long press and then hands the drag to a zero-distance `DragGesture` — and 0.16s is shorter
    than the pause most people make between touching the glass and starting to scroll. So a
    finger resting on a row tilted the card and the list stayed put. It passed its simulator
    check because a real student had a handful of earned rows among many plain ones, and the
    plain ones still scrolled; `GLASSUNLOCK` made every row earned and the page stopped moving
    entirely, reported as "can't scroll or move". **A gesture that works because its neighbours
    do not have it is a gesture that fails the day they all do.** The rows are now plain
    `Button`s (tap replays, which is all a student needs there); a button in a `ScrollView`
    never takes the drag. Hold-to-tilt survives where a card owns the screen: the celebration
    badge and the wallet's cards.

74. **An effect mounted by `if value > 0` can neither be seen arriving nor be seen leaving.**
    The stow's rings, sparks, lip glow and Epic's charge ring were each set to their start value
    and animated to their end value in the same synchronous run. SwiftUI coalesces that into one
    update carrying only the end value (§6's "first beat has to start on the next run-loop
    turn"), so `ringOpacity` went 0 → 0 and nothing drew. Separately, the condition reads the
    **target** of an animation, not the frame on screen, so anything animated *to* zero (the
    Legendary wings folding, the halo, the beam, the aura) was removed the instant its fade began.
    Both were invisible in every build and check, and the landing effects had never been seen by
    anyone. **Mount an effect for the whole scene by what it belongs to (here, the tier), let it
    sit at 0, and set start values a frame (`sleep(0.02)`) before animating away from them.**

73. **`PreferenceKey.reduce` is called for siblings that never set the key, with the default.**
    `BadgeCenterKey` was a plain `CGPoint` defaulting to `.zero` and reduced with
    `value = nextValue()`, so the caption and hint laid out after the badge in the same `VStack`
    each overwrote its centre with `.zero`. The wallet stow's card then came round at the
    top-left corner, mostly off the screen. That hit every tier that starts at the badge (Common
    to Epic) and not Legendary, which starts above the screen. It compiled and passed every
    check, and every version of the stow until this fix had it. **A single-value key is optional and
    reduces with `value = nextValue() ?? value`**, as `CoinWalletAnchorKey` and
    `AIRevealSourceKey` already did. A key that aggregates (`max`, a sum) is safe as long as its
    default is the identity for that operation, which is §8.67's point about `ScrollOffsetKey`.

75. **Reading a file's creation or modification date is a required-reason API, and an undeclared
    one fails the upload, not the build.** `latestRecoveryInfo()` asked for `.creationDateKey` and
    `.contentModificationDateKey`; the privacy manifest declared no file-timestamp category, and
    App Store Connect answers that with ITMS-91053. Both builds were clean and every validator
    passed. The recovery folders are named by `recoveryTimestamp()`, so the date now comes from the
    name. **Before any upload, run `nm -u` on the Release binaries and compare with both manifests**:
    `nm -u Glass.app/Glass | grep -E 'NSURL(Creation|ContentModification)DateKey|systemUptime|mach_absolute_time|VolumeAvailable'`.
    Only `NSURLVolumeAvailableCapacityForImportantUsageKey` should appear, and it is declared.

76. **A llama.cpp batch larger than `n_batch` is a `GGML_ASSERT` — the process ends.** It is not an
    error return. `n_batch` was 512 and the whole prompt went to one `llama_decode`, so any Quick
    Think answer, roleplay transcript or explanation prompt past 512 tokens killed the app, which
    fits the coach's one failed hardware run (§9 item 1). `n_batch` now matches `n_ctx` (2048) and
    the prompt is fed in chunks of `llama_n_batch`. Two more in the same function: student text is
    tokenised with `parse_special: false` so typed `<|start_header_id|>` cannot open a chat turn,
    and output is decoded from accumulated bytes because one character can span two tokens.

77. **`Dictionary(uniqueKeysWithValues:)` traps on a duplicate key, and stored rows can have one.**
    Four services built dictionaries from Core Data rows that way (daily progress by day key,
    questions by id, mistakes, exam questions); an older restore or a damaged store with two rows
    for one key would crash every screen that read them. They now use
    `Dictionary(_:uniquingKeysWith: { first, _ in first })`. Use `uniqueKeysWithValues` only where
    the keys are unique by construction, such as `DECACluster.allCases`.

78. **Check a migration's premise against the tag before designing around it.** §5b's appearance
    fallback was built to keep 1.0 students "on the old dark default"; 1.0 actually followed the
    phone, so the careful migration flipped every light-mode upgrader to dark. The same audit found
    the brief calling a shipped theme "Moss" when 1.0 sold "Clay", which is how Clay came to map to
    Yellow. `git show v10-submitted:<path>` settles both in seconds; memory and this brief do not.

79. **From iOS 26 the system draws a strip over the top of every scroll view, in the page's colour.**
    It is `ScrollEdgeEffectView`, it needs no navigation bar to appear, and over the blue at the top of a
    page it is a bar cut off from everything below it, black in dark mode. Reported from an iPhone 12 Pro.
    `systemTopEdgeHidden()` (`StatusBarScrim.swift`) turns it off once, in `RootView`, through the
    environment, and pushed pages and covers inherit it. `StatusBarScrim` still keeps the clock readable.
    Found by printing the view tree of the Mac build from §14, with the phone's insets added through
    `additionalSafeAreaInsets`. **That build shows safe-area faults; without the insets it shows none.**
    Not yet seen on a phone.

---

## 9. Punch list — the live work

**2.0 status (25 September 2026).** 1.0 is live (released 1 September 2026) and 2.0, build 2, is
next; §13 is the record of the audit run before it, and its "not done" list supersedes item 2's
device checklist below. Item 0 is closed: Area Inktrap is in neither target (`v12-deca-blue`
restored Instrument Serif and Manrope), which the fonts folders and the built bundle confirm.

**The app has been submitted.** Build 1 of version 1.0 was uploaded to App Store Connect and
delivered successfully, and the App Review questionnaire was answered (§9a). That changes what
this list is for: it is no longer a gate before submitting, it is the list of what a v1.1 has to
carry. Nothing below blocks the review that is already in flight.

**Still open**

0. **Area Inktrap is not licensed for distribution, and the app is on the App Store.** This is the
   only item on the list that is a legal blocker rather than a quality one. The face is © Matthieu
   Salvaggio / Blaze Type, "all rights reserved", `fsType = 4` (preview and print embedding only),
   and the licence URL in the font's own name table is an Adobe Fonts EULA — which explicitly does
   not cover embedding in an app binary. Three ways out: buy an app licence from Blaze Type,
   substitute a comparably-proportioned OFL grotesque (the ladder would need re-deriving from its
   widths — §5), or revert the theme. **Do not upload a build carrying these files until one of
   those has happened.**
1. **Since this was written the coach has run on the user's phone (§22); how it copes on a 4 GB one is still open.**
   The local AI coach had been run on hardware exactly once, and it failed. Two bugs were
   found and fixed from that one report (§8.31, plus the engine only being attached at launch or
   on foreground). **It has not been re-tested since.** The three questions §7 has always asked are
   still open: does the GGUF load, is first-token latency short enough that a student waits, and
   does a 4 GB phone survive ~1 GB resident. An iPhone 12 is the device it failed on.
   **The offer is live, by decision** — `LlamaSwift` is linked and pinned at `2.10199.0`, so
   `CoachEngineFactory.canRunLocalModel` is true and students are offered the 808 MB download.
   Gating it off for v1 was offered on 2026-08-05 and **declined**: it ships untested. Record it
   as a decision rather than an oversight, and do not silently re-gate it.

   What that decision was made safer by, the same day: the card no longer claims a downloaded
   model is a working one (§8.38). If the engine fails to load, the student is told plainly and
   the delete button that reclaims the 808 MB is right there, instead of a green tick that
   contradicts the AI status one screen over. The failure path is now honest; whether there *is*
   a failure on real hardware is still unknown.
2. **Nothing since `v5-immersive` has had a device pass**, and 86 commits have landed since
   `v9-pre-michroma`. Highest risk first:
   - **Larger Text at AX5 on the smallest supported device, then back to default.** §5b gated
     every layout change on `isAccessibilitySize`, so the second half is the real test: at the
     default size every screen must be **identical to before the pass**. If anything moved, the
     gate leaked.
   - **An upgrade install over an old build.** Now doubly important: it exercises both the Core
     Data lightweight migration *and* §5b's appearance fallback. (The risk ran the other way from
     what this line used to say: 1.0 followed the phone, and 2.0 briefly flipped upgraders to dark
     until the audit caught it.)
   - The Shop end to end: buy, preview, apply an alternate icon, redeem a promo code.
   - **VoiceOver on the mock-exam navigator** — flag question 3, answer question 5, open the grid,
     swipe through. Then the achievement rows on Progress, which must actually replay.
   - **The three system switches the app now answers**: Reduce Transparency (grain and ambient
     pools should vanish), Differentiate Without Color (glyphs in the navigator grid *and* its
     legend, checkmarks on goal-met week bars), and Bold Text.
   - **The coin, the sheen and the thinking matrix** (§5b). All three were settled by rendering
     geometry at real point sizes rather than on a screen, which is a better signal than eyeballing
     and still not a device. Most likely to differ: the coin's **milling** at 20pt in flight, since
     a dashed stroke is rasterised by Core Animation rather than by the approximation used to pick
     the tooth count; and the matrix **inside the Quick Think button**, which is the tightest fit
     it has and the only place it sits on the accent rather than on a card.
   - **An upgrade install over an old build**, to exercise the Core Data lightweight migration.
     This is the only item on the list whose failure costs a student their whole history rather
     than merely looking wrong. `PersistenceController` no longer deletes a store that fails to
     load: it moves the files into a dated `Recovery/` folder, starts a new store, and offers
     `DataRecoveryView`, which can now delete the preserved copy. A failed migration is still a
     student who opens an empty app, so this is still the first thing to test on a device.
   - The widgets on a real home screen and lock screen. A missing `containerBackground` compiles
     clean and only shows as "Please adopt containerBackground API" on the device itself (§8.12);
     that shipped once already this session.
   - **The whole retheme**, which has never been on a device: Area Inktrap at every size, the
     neutral palette in both schemes, borderless cards, and the flat canvas that replaced the
     Metal field. Ink traps are a small-size feature and this is the first face the app has
     shipped that has them — the caption sizes are what to look at.
   - **Both `TiltCard` activations** (§8.39). Verified in the **simulator** — tap replays the
     badge, hold tilts without replaying, the list still scrolls — but never on a real panel,
     where the gesture timings that caused the original bug actually live.
   - The tab bar at 10pt clearance, which deliberately lets the home indicator graze the capsule.
3. **DECA trademark exposure in App Store metadata — partly closed, one thread left.** The
   description, keywords and review answers were all written to keep "DECA" out of the leading
   position and to carry the non-affiliation disclaimer verbatim from `PrivacyPolicy.swift`
   (§9a). The thread still open: the delivered build's **app name is "Glass: DECA Study App"**,
   which does lead with the product but puts DECA in the name itself. That was already uploaded,
   so it is a decision to revisit for v1.1 rather than something to change now.
4. **Two open catalogue questions, both for an advisor.** First, whether Series, Principles and
   Team Decision Making run their roleplay *at regionals*. Left as exam + roleplay at both levels
   — the error that over-prepares. Flagged in `DECAEvents.swift`'s header. Second, **what the
   combined exam is actually called.** The app ships it as "Business Administration Core", which
   is DECA Inc's term for the exam shared across the Principles events; whether DECA Ontario uses
   that name for the combined exam it introduced has not been confirmed against published
   material. Every string a student reads is in `StudyTrack`'s `displayName`, `shortName`, `code`
   and `blurb`, so correcting it is a four-line edit with no other code to touch. The behaviour —
   draw on all six clusters — is right either way.
5. **No automated tests and no crash reporting.** Two targets, no test target, no test files. The
   only automated safety net is the three Python content validators. Both are defensible for v1,
   but they should be decisions rather than oversights.

**Closed since `v9-pre-michroma`**

- **The accessibility pass** (§5b): touch targets, four VoiceOver defects, Increase Contrast,
  Reduce Transparency, Differentiate Without Color, Dynamic Type at the accessibility sizes,
  widget traits and an 11pt text floor, and the appearance default asked for in onboarding
  instead of assumed. Every layout change gated on `isAccessibilitySize`.
- **The last system-drawn controls are gone.** Three `ProgressView()`s were a live §2.6
  violation; they are now `ThinkingMatrix`.
- **`textTertiary`'s contrast failure**, which was below 4.5:1 on every ground at the *default*
  setting — an Increase Contrast variant now clears it without moving the base values §5a
  measured.
- The credits redrawn as a struck coin, and the four-digit overflow in the wallet pill that had
  been there since the pill was built.
- `MetalSheen` rewritten from a rotated rectangle into a lens, and the rest between passes that
  its own comment claimed and never took (§8.49).
- Instrument Serif → Michroma, with a generated bold and a width-derived size ladder.
- The warm paper palette, reverted on request.
- A spacing hierarchy (`headerGap`/`stackSpacing`/`sectionSpacing`) and a de-carding pass.
- The PI heatmap folded into the indicator list; the recent-achievement card removed.
- Coins, the Shop, packs, promo codes, previews, and the bunny companion.
- The app icon rebuilt as the glass G, with two packs and a rainbow.
- Intro audio now stops when the intro is skipped; freezes cap at two.
- "Erase everything" now erases the model and the wallet, and says so.
- The local coach's two activation bugs.
- Both answer tells: choices now shuffle per presentation, and all 600 questions were
  rebalanced so length no longer points at the answer. `check_questions.py` gates both.
- `[INSERT YOUR LEGAL OR TRADING NAME]` filled in as **Shail Patel** and published. Verified
  against the live URL. The copy at `~/Desktop/Glass-Privacy-Notice.pdf` still carries the
  placeholder and the old styling — regenerate it from the page if it is ever sent to anyone.
- The hosted privacy notice restyled to the app: Michroma title, Manrope body, the card treatment,
  and the faces self-hosted rather than fetched from Google — a page promising no tracking should
  not hand the reader's IP to a third party to draw its headings.
- The daily-fact widgets, the event tag, the Study panel rebuild, the Shop preview work, the
  companion switch and the tilt cards. See §6, §6a and §12.
- **The model download URL, re-verified 2026-08-05.** Worth knowing *how*, because the check is
  stronger than a 200 and takes one command. Hugging Face answers a `HEAD` on the LFS path with a
  302 carrying two headers describing the file behind it, and both are pins this app already
  holds: `x-linked-size` matched `expectedBytes` (807,690,656) exactly and `x-linked-etag` was
  byte-for-byte `LocalModelCatalog.sha256`. So the repo, the filename, the quantisation and the
  hash are all confirmed without downloading 808 MB.

  ```bash
  curl -sIL "https://huggingface.co/hugging-quants/Llama-3.2-1B-Instruct-Q4_K_M-GGUF/resolve/main/llama-3.2-1b-instruct-q4_k_m.gguf" | grep -iE "^HTTP|x-linked-size|x-linked-etag"
  ```

  Re-run it before submitting. It says nothing about whether the model *runs* — that is item 1.

**Candidate for removal**

- The **intro style toggle** is now a shop item rather than a free setting, which gives the second
  intro a reason to exist. This is closed unless the shop item is dropped.

---

## 9a. The submission — what was sent, and what it committed us to

Version 1.0, build 1, delivered to App Store Connect. Delivery succeeded. Keep this section in
step with what is actually live, because these are public claims the app now has to honour.

**One warning came back, and it is already fixed.** `ITMS-90892: Missing recommended icon` — no
alternate app icon at 152×152 for iPad. Every alternate icon ships only as loose `@2x`/`@3x`
PNGs at 120 and 180, which are iPhone sizes, and the delivered build still declared
`TARGETED_DEVICE_FAMILY = "1,2"`, so Apple's validator looked for an iPad variant and found
none. Closed by `a83a9e8` (device family) and `3ca7ad4` (destinations) — the next upload should
not raise it. **Do not fix this by generating 152×152 icons**: that quietly re-supports a
platform the app deliberately dropped, and the warning was never a rejection.

**The store copy is written to a rule.** No "not just X, but Y" constructions and no
three-item lists, asked for explicitly, and it survives rewriting, so hold it. The widgets line
says "several" rather than a number for the same reason "The three tabs" went stale.

**Four of the five counts in the delivered copy are now wrong, and they understate the app.** It
says 600 questions, 71 roleplays, 90 Quick Think prompts, 6 clusters and 50 Ontario events.
Counted out of the codebase today: **7,500 questions** (1,250 per cluster), **600 roleplays**,
**1,200 Quick Think prompts**, 6 clusters and **49 events**. The question count is off by 12.5x.
The event count was never 50: `DECAEvents.all` holds 49 unique codes and `undecidedCode` is a
sentinel outside it, so §6 has said 50 for a while and been wrong. Recount before the next
upload, and recount rather than copying these figures forward.

**Keywords** — the 100-character field is full, exactly:

```
deca,roleplay,indicator,cluster,rubric,mock,exam,finance,personal,marketing,entrepreneur,hospitality
```

Single words, never compounds: Apple combines comma-separated keywords to match multi-word
queries, so `mock,exam` covers "mock exam", "mock" and "exam", while `mockexam` matches only a
string nobody types. One open efficiency question — words already in the App Name or Subtitle
are indexed anyway and are wasted here, and the delivered app name contains "DECA", so `deca`
may be dead weight worth ~15 characters. It was kept rather than gambled with, since it is the
single most important term in the list.

**The App Review questionnaire** (functions and audience, setup instructions, external services,
regional differences, regulated-industry material) was answered in a single field under a
4,000-character cap; the final text ran 3,878. Three claims in it are load-bearing and must stay
true of the shipping app:

- **No payment processor, no IAP, no StoreKit, anywhere.** (The rating prompt in §16 now uses StoreKit;
  reword this at the next upload.) Coins are earned only by studying and
  spent only on cosmetics. Adding any real-money path contradicts a written submission answer,
  not merely §6a's design rule.
- **The only outbound request in the whole app** is the optional, user-initiated, Wi-Fi-only,
  SHA-256-pinned model download. No analytics, no crash reporting, no backend, no auth.
- **`GLASSUNLOCK` was given to App Review** as the way to see every Shop item without earning
  coins. It is now effectively public — which §8.30 always assumed. **It now also marks every
  achievement earned**, by request: that is a record rather than a cosmetic, so anyone holding the
  code can fill their own wallet and profile, and a badge no longer proves the work behind it on
  a phone where the code was used. It still changes nothing about questions, marking or money,
  which is the line the submission answer actually drew. `GLASSPREVIEW` was *not* disclosed and must stay `#if DEBUG` (§6a).

**App Store preview graphics** live outside the repo at `~/Desktop/Glass-AppStore-Previews/`
(ten **1284×2778** PNGs) with `build-previews.py` and `CAPTURE.md` beside them, and the raw device
screenshots at `~/Desktop/Glass-AppStore-Screenshots/`.

**The output size is not the canvas size, and that is deliberate.** App Store Connect **rejected
1320×2868**: that is the 6.9-inch slot, and this set uploads into the 6.5-inch one, which takes
1242×2688 or 1284×2778. The larger is used, and the 6.7-inch slot accepts it too, so one render
covers both. Everything is still authored and measured at 1320×2868 and `save()` resamples on the
way out, because every coordinate in the script is tuned against that canvas. The aspect goes
0.46025 → 0.46220, which is **0.4% of anisotropic stretch**; cropping to preserve it exactly costs
12px of height, which is more than the distortion is worth. Two things fall out: the **grain is
laid after the resample**, because a 128px noise tile scaled down 2.7% comes out soft, and the
footnote ink needed a second lift, since thinning a 32pt stroke by 2.7% cost **0.25** of measured
contrast.

**All ten have been retaken and the ten previews rebuilt.** The old raws are archived under
`archive-2026-08/`; they were dated 5 August against a 14 September retheme, so every one of them
showed Michroma type on the blue-grey palette. The build script itself had been **broken rather
than merely stale**: its headline font was `Michroma-Bold.ttf`, which §5 deleted with the old
theme, so line 32 raised before it drew anything. It now sets headlines in Instrument Serif and
reads its palette off `Core/DesignSystem.swift`. `GOLD` is gone with §5a's gold; the two slots
that used it take `flame` and `emphasis`.

**The capture runs on a simulator, headless, and the four things that make it repeatable are
worth keeping.** §3's no-simulator rule was lifted for this and nothing else.

- **`Simulator.app` is `DeviceHub.app` on macOS 27**, at
  `/Applications/Xcode.app/Contents/Applications/DeviceHub.app`. `simctl` alone can boot, install,
  launch and screenshot but has no tap or swipe, so the GUI app has to be running before anything
  can be driven.
- **Capture with `xcrun simctl io <udid> screenshot --mask=black`.** Without the flag the Dynamic
  Island sometimes fails to composite and the shot comes back with the notch region the same
  luminance as the status bar around it — which is invisible until two shots sit side by side in a
  pan. Measured: 0.58 against 10.6 with the flag, 10.6 against 10.6 without.
- **A tap lands about two seconds before a screenshot shows it**, and a screenshot taken straight
  after a tap returns the frame before it. Wait 3 s and re-read; a tap that "did nothing" has
  usually worked.
- **The seed is a launch flag, not the promo code.** `GLASSPREVIEW` needs a focused `TextField`
  and injected touches do not focus one reliably, so `PreviewSeed.captureLaunchFlag`
  (`GLASS_PREVIEW_SEED`, passed to `simctl launch`) reaches the same code. DEBUG only, like the
  promo code it stands in for.

**The seed was changed in four ways for this, and three of them fixed something real.**

- **Answers now go through real sessions.** `recordAnswer` only writes a `CDPracticeAnswer` when
  it is given a session id, and that row is the only thing `accuracyByCluster` and `accuracyByTag`
  read — so a phone seeded with 55 answers had **Progress's entire Accuracy group missing**, and
  slot 7's copy promises exactly that group.
- **Three cluster exams are seeded**, backdated after `saveAttempt` stamps them `Date()`. Without
  them the Accuracy group has one card, the exam screen opens on an empty score history, and the
  three exam badges stay locked on a phone with twelve days behind it.
- **The day stops at 7 of 10.** A finished day turns the arc flat green, renames the button
  "Practise anyway" and empties the review pill, so the home screen has no action left in it.
- **One celebration is kept in the queue** rather than all of them being cleared, because the
  celebration is a screenshot in its own right and there is no other way to reach it without
  earning a badge live. It keeps `streak_7` specifically, so the shot matches the copy beside it.

One trap in the script worth knowing before capturing: **`device()` force-resizes each shot to the
1320:2868 aspect without letterboxing**, so a capture from a phone with different proportions comes
out stretched rather than bordered. The iPhone 18 Pro captures at 1206×2622, whose aspect is 0.4600
against the canvas's 0.4603, so it upscales 9.5% and distorts by nothing anyone can see.

**Slot 1 is a title card and the badges slot is gone.** Michroma is right here and nowhere else:
§5 keeps that letterform as the app's mark while the interface typeface moved underneath it. Its
size is fitted rather than picked, so "Glass" spans exactly the 1100pt text column every headline
in the set uses. Badges is what it replaced, because thirteen achievements is the most generic
thing the app does, and because the celebration screen is a badge in the middle of an empty field.
`s9-unlock.png` is still captured and still fires at launch from the seed, so the slot can come
back without a re-shoot.

**The wordmark is drawn as glass rather than as type**, in three passes over the body ramp. A band
hugging the inside of every contour lights up, which is the far surface of the material and is
what gives the letter a thickness; a specular sits on the letters alone, collapsed into the
top-right by raising the light ramp to the ninth power; and the rim is the lit edge §8.17
describes. Under it is a caustic in `sky`, because light through blue glass lands somewhere and
white is not a surface colour this palette has. Two pools, a third behind the word, and a vignette
carry the ground.

**Measured on the built file, the wordmark reads 7.71 against the ground around it, against 7.76
for the plain wordmark on a bare wash.** The scene is free: the glass passes and the vignette add
contrast, the rays and the dust take it back, and it comes out level. **The rays are confined to
the top 44% of the frame for that reason** — at 62% they lit the ground exactly where the word
sits and cost it 1.1.

**There is no refraction pass, and it was built twice before that stuck.** Magnifying the ground
6% and showing it through the letters is the one cue that says transparent rather than painted,
and on a dark cover it cannot work: the ground behind the word is near-black, so the displaced
sample only ever takes light out. Thumbnail contrast fell **8.81 → 6.91 → 5.74 → 4.45** as the
pass went 0 → 0.20 → 0.35 → 0.55, close to linear, while the spread inside the letters climbed
0.069 → 0.156, which is the smear. Compositing it **lighten-only** holds 8.81 at every alpha,
which sounds like the fix and is really the proof: nothing behind the word is brighter than the
body, so a `max()` changes no pixel. **Refraction needs something lit behind the glass.**

**Half of §6's DayArc cross-section transferred and half did not.** Lighting the inner edge works
on a letterform. Darkening the core does not: a DayArc band is a rod of constant width so its core
is a clean stripe, but a letterform is thick at a junction and thin along a stem, so the same mask
landed as hard-edged patches inside "ass" and read as dirt. **A profile derived on one geometry
does not transfer to another.**

The footnote ink was lifted from `#546C80` to `#6C889E` and then to `#7896AC`: it measured **3.35:1** against the
vignetted ground under it, which is too faint for the one line on the card whose whole job is to
be read. It now clears **5.02** and still sits under the subhead's 5.85, so it reads as a
footnote rather than as copy.

**The cover is a scene rather than a wordmark on a wash**: light falling from the top-right, dust
in it, a caustic where the light comes through the glass and lands, and the word's own reflection
in the surface it stands on. The reflection is at **0.16 and fades over its own height** — the
first pass ran it at 0.30 over the full height and it read as a second, upside-down word rather
than as a surface.

**The cover carries the non-affiliation line in small type at the foot**, worded verbatim from
`PrivacyPolicy.swift`. §5a's whole worry is that Glass now wears DECA's colours and vocabulary and
adds up to an impression of officialness it has no claim to; the cover is where that impression
starts, so the disclaimer belongs there rather than only inside the app.

**Every headline is one size now, 132 rather than 104**, because most people meet these as
thumbnails in the App Store grid where 104 on a 1320 canvas is about 24px tall. The per-slot
overrides at 118 and 126 are gone. `fit()` still steps down, and nothing currently needs it to.

**Keep digits out of the serif headlines unless a neighbouring digit disambiguates them.**
Instrument Serif's "1" has no spur and no foot, so "All 113" rendered as **"All ll3"** beside a
word already ending in two l's. "15,000", "100" and "70" are all fine in the same face, because the
digits around them and the comma give the 1 context. 113 moved into the Manrope sub, where it
reads. **Check any new number at full size** — the thumbnail is illegible either way, which is how
this one got through.

**One count in the store copy was wrong and the app said so.** The badge line read "Fourteen of
them"; `AchievementService.all` holds **13**, which is also what Progress prints as "N of 13
unlocked" from the same array. A previous pass had *changed* it from thirteen to fourteen. Count
off `.init(code:` and check it against the screen, which reads the same array. That slot is gone
now, and the rule is not.

**Every slot was recomposed, on the report that the set looked bland.** It was: nine of the ten
were one recipe — headline top-left, two-line subhead, a phone floating dead centre with air all
round it, on a near-black ground carrying a single wash at 0.42. A pool that dim on a ground that
dark moves nothing, so nine backgrounds were the same background and the phone was the only thing
on any of them. The script's own docstring named the cause and called it a feature: "Nothing is
cropped. Every device sits fully inside its frame."

Four changes, and the first two do most of it.

**The phones lean out of the frame.** Every device now bleeds off an edge, most off the bottom,
several off the left or right as well, and five carry a tilt between 3° and 8°. A device fully
inside its frame with a margin is what makes a screenshot look like a screenshot rather than a
composed picture.

**`ambient()` replaced the single wash**: a bright pool at 0.58, a cool one opposite it at 0.34, a
small hot core inside the bright one, and a vignette. Each slot takes a different hot colour from
the palette, so the set has a rhythm — accent, flame, success, emphasis — rather than ten blue
rectangles.

**`rays()` and `dust()` put light in the air.** Wedges from the top-right, where §5a fixes the
light for every material in the app, blurred hard and faded down the frame; and motes kept in
proportion to how lit the ground already is where each one lands, so they gather in the pools and
the dark corners stay empty. The first pass at the dust was twice as bright and read as a star
field, which is atmosphere from the wrong genre.

**`detail()` floats a zoomed crop over the phone it came from.** One slot uses it: the streak
flame at 1.6x the size the phone shows it, on the slot whose copy is about streaks. There is a
ceiling on this — the phones are already displayed at 0.758 of their capture, so a callout only
reads as a zoom when its subject is small. The flame's scene is 0.27 of the screen width, which
fits a 460pt card at 1.30x. The day arc is 0.55 wide and would have needed a 560pt card to beat
the phone's own scale by 2%, which is not a callout.

**Two collisions came out of moving things**, both invisible until rendered. The month's phone was
raised 310pt to bring the calendar's green run off the bottom edge, and it then ran into its own
subhead. And the title card's rule ended up inside the reflection, where the reflection was
already doing the separating; it is gone.

**The copy was rewritten to carry numbers rather than feelings.** "Know where you stand" and "Down
to the indicator" named a feeling and a posture; they are "The month, day by day" and "A score on
every indicator". "Set it up like the real thing, then sit it under the clock" is **"100 questions,
70 minutes"**, which is the paper a student actually sits. Spelled-out numbers went to numerals,
because a numeral is what scans in a grid.

Two decisions worth not relitigating: the previews are **dark mode**, because the ambient pools,
the glass rim on the day arc and the orange streak flame are built to glow and read as pale washes
on the light canvas; and the two-slot spreads carry a sentence across the seam while keeping whole
words in each frame, because a headline sliced mid-word reads as a mistake in the App Store grid
where either shot may be seen alone. (That first reason used to cite a "gold streak", which §5a
deleted, and a green completion arc, which is now one tint of three.)

---

## 10. Versions and rollback

The user relies on tags to roll back and asks for saves explicitly. Never skip a requested save.

| Tag | What it holds |
|---|---|
| `v1-baseline` | Original — Fraunces + Inter, system controls, six tabs |
| `v2-revamp` | Instrument Serif + Manrope, rebuilt onboarding, custom controls |
| `v3-good` | + web preview, local AI coach, screen headers, status-bar scrim |
| `v4-buttons` | + every dead-end instruction became a one-tap route |
| `v5-immersive` | + ambient light field, glass panes, serif hierarchy, ring tip light. **Last device-confirmed version.** |
| `v7-events` | + three panes, cinematic onboarding, app guide, widget restyle, events + dual goals |
| `v8-content` | + 600 questions with per-option reasoning, 71 roleplays, 90 Quick Thinks, privacy manifests, large widget, corrected event catalogue, local coach wired |
| `v9-pre-michroma` | The last build with Instrument Serif and the warm paper palette. **Local only — not yet pushed to either remote.** |
| `v10-submitted` | Version 1.0 build 1, as delivered to App Store Connect. |
| `pre-theme-rehaul` | **The last build of the old design** — Michroma + Manrope, blue-grey palette, `TodayPanel`'s arc, the Metal light field and dot grid. Roll back here to undo the retheme wholesale. **Local only.** |
| `v13-full-bank` | **The question bank at its target size — 500 per cluster, 3,000 total**, built over thirteen batches through the gated pipeline in §11. Shape 2.5pp off flat across the whole bank; all 293 calculation answers verified against an interpreter. **Local only.** |
| `v11-neon-mono` | The Neon monochrome theme: Area Inktrap with thin headings, neutral greys, true-black dark mode, borderless cards, the browse/profile layouts, film grain, bouncier springs. Simulator-verified, never on hardware, and **carrying a font that is not licensed to ship** (§9 item 0). **Local only.** |
| `v12-deca-blue` | The DECA identity on the five supplied colours, with Instrument Serif + Manrope restored — which **closes the font licensing blocker** that `v11-neon-mono` carries. Liquid metal, the competition strip, the diamonds removed, the day arc back on Study, vector `CardArt`, the Shop's Themes category dropped. Debug and Release clean, all three validators pass, built bundle verified iPhone-only. Never on hardware. **Local only, 35 commits past `v10-submitted`.** |
| `v14-submission-ready` | The 2.0 audit. Version 2.0 (build 2) after the pre-submission audit in §13: both upload blockers fixed, the upgrade-data defects fixed, 186 finding assignments worked through, content corrected, seedVersion 8, privacy notice version 2. Debug and Release clean with zero warnings, all five validators pass. Never on hardware. **Local only; the matching `gh-pages` commits are unpushed too.** |
| `v15-scenario-bank` | The 12,000 template questions replaced by the scenario bank: 7,500 distinct questions, 1,250 per cluster (500 individually written, 500 scenario-kind, 250 general business), 293 with charts, seedVersion 10. Every question blind-solved by a second agent; the form gate (three distractors sharing an opener) added. Debug and Release clean, all five validators pass. Never on hardware. **Local only.** |
| `v16-before-v3` | **Current base.** `v15-scenario-bank` plus the Michroma G / Glass wordmark icon collection and its purchase migration, the split cluster quiz, and the What's New and subtitle trims. Debug and Release clean, all five validators pass. The last state before v3 work began. **Local only.** |

| `before-deep-blue` | The simple cobalt trial on every screen (§14), the head of `try-simple-study`. **The rollback point for the Deep blue makeover.** Local only. |

Branch `rebrand-glass-edge` parks an abandoned cyan rebrand the user rejected — do not
resurrect it without asking. Current work is on `deep-blue`.

**Branches, and what each is for.** Three of these are deployment branches rather than code, and
being "behind" the app is correct for them, not staleness:

| Branch | Purpose |
|---|---|
| `deep-blue` | **Current work**: the Deep blue makeover (§15), cut from `try-simple-study`. |
| `try-simple-study` | The simple cobalt trial. Downstream of `v3`. |
| `v3` | Version 3.0, cut from `v16-before-v3`. Carries neither redesign. |
| `content-v2` | The 2.0 content work (`v15`, `v16`). `v3` is downstream of it. |
| `v7-events-goals` | The 2.0 audit line; `content-v2` is downstream of it. |
| `main` | 54+ commits behind. Has no `index.html` and no `web/` — the preview never lived here. |
| `gh-pages` | **Orphan, no shared history.** Serves the privacy notice and nothing else, so the published URL cannot land on a stale app preview. `index.html` is canonical; `privacy.html` redirects to it; `.nojekyll` skips Jekyll. |
| `web-only` | The interactive preview, deployed separately. Older than the app — it will not show the 600 questions or the warm palette. Refresh before linking it publicly as a demo. |
| `rebrand-glass-edge` | Abandoned. Do not resurrect without asking. |

GitHub Pages serves **`gh-pages` at root** → `https://iam-invisible.github.io/Glass-DECA-App/`,
which is the URL compiled into `PrivacyPolicy.hostedURL` and given to App Store Connect. Pointing
Pages at `web-only` instead puts the preview at the privacy URL — that was tried and reverted.

**Note:** the version branches in the archive repo share names with these tags, which makes bare
refs ambiguous — push with fully-qualified refspecs (`refs/heads/v5-immersive:refs/heads/…`).

**Second, separate trap when the milestone exists only as a tag** (v7-events onward — the earlier
ones have local branches of the same name, which is why they were never hit by this). An
annotated tag is a *tag object* wrapping a commit, and a branch must point at a commit, so
`refs/tags/X:refs/heads/X` sends the wrong object type. GitHub rejects it with an unexplained
`! [remote rejected] (failed)` and **`git push --dry-run` does not catch it**, because the
validation is server-side. Dereference with `^{}`, quoted so zsh leaves the braces alone:

```bash
git push versions 'v8-content^{}:refs/heads/v8-content'
```

---

## 11. Build and verify

```bash
xcodebuild -project "LCVI DECA Study App.xcodeproj" -scheme "LCVI DECA Study App" -sdk iphonesimulator -destination 'platform=iOS Simulator,name=iPhone 18 Pro' -configuration Debug clean build 2>&1 | grep -E "error:|warning:|BUILD" | grep -viE "AppIntents|metadata extraction"
```

Run **both** Debug and Release, always with `clean`, always grepping warnings. Filter out
`AppIntents` metadata noise; it's expected. **Build only. Do not launch the simulator** (§3).

**Also run the content validators.** They catch what a compiler cannot, and at this volume that
matters more than it sounds:

```bash
python3 Scripts/check_questions.py && python3 Scripts/check_roleplays.py && python3 Scripts/check_tips.py && python3 Scripts/check_cluster_quiz.py && python3 Scripts/check_themes.py && python3 Scripts/build_concepts.py --verify
```

Two Swift checks, each a few seconds, for the plan and the speech counting (§19):

```bash
swiftc -O "LCVI DECA Study App/Models/StudyPlan.swift" Scripts/check_study_plan.swift -o /tmp/plan && /tmp/plan
swiftc "LCVI DECA Study App/Models/SpeechReport.swift" Scripts/check_speech.swift -o /tmp/speech && /tmp/speech
```

**Before every upload, run the update test.** About a minute, or 10 seconds if the app has not changed since the last run:

```bash
python3 Scripts/check_update.py
```

It makes a student with 1.0's and 2.0's own code, opens that data with the app as it is now, and compares every
record and setting. It also kills the update partway and damages a database. It runs on the Mac without the
simulator, on folders and settings of its own, and stops if any app code could still reach the real ones: add
that code to `PATCHES`. **An update that changes a setting on purpose fails until it is listed in `MIGRATED`.** When
a version ships, tag it and add it to `OLD`. It was checked against a copy of the app with seven faults planted and
one that crashed, and caught them all. It says nothing about a phone, its first launch time or how a screen looks.

`check_tips.py` gates the widget fact corpus: a count per cluster, a length window the
lock-screen rectangle can actually show, and no duplicates within or across clusters.
`check_cluster_quiz.py` gates the cluster quiz's balance (§6). `check_themes.py` gates every Shop
theme against the contrast and state-colour rules in §5a. It also fails if `Core/ThemeTable.swift` is stale;
regenerate it with `python3 Scripts/make_theme_table.py` after adding any `themed(…)` colour.

**The scenario bank is authored in `Scripts/bank/`.** `Scripts/bank_plan.py` prints each
cluster's 29-batch plan: file, family or shared area, count, key range, indicators and chart count. `Scripts/build_bank.py --targets Scripts/bank/<file>.py`
shows what a batch needs; `--check Scripts/bank/<file>.py` checks one batch; `--build`
regenerates `ScenarioQuestions.json` and `QuestionFigures.json`; `--progress` reports coverage against
4,500 new questions. Run it with `PYTHONDONTWRITEBYTECODE=1`: a stale `__pycache__` can make
the script check an older version of an edited batch when its size and timestamp match.
Each question has a `style` field. A batch needs 25–50% direct questions, with the rest in
specific situations. The workflow is writer, blind solver, then a fix pass on any ambiguous
stem or weak distractor. `--build` rejects duplicate keys and stems within the scenario bank;
`check_questions.py` also checks stems against the older Swift bank. Rebuild and rerun all five
validators after a content edit.

**Questions are no longer hand-written into Swift.** The bank went from 100 per cluster to 500
across thirteen batches, and at that volume the binding constraint was the choice-shape gate
rather than the writing. The target is reached; the pipeline below is what maintains it and what
any further expansion should use. `Scripts/emit_questions.py` is the pipeline:

```bash
python3 Scripts/emit_questions.py --check   Scripts/batches/marketing_b1.py   # measure
python3 Scripts/emit_questions.py --list    Scripts/batches/marketing_b1.py   # work list
python3 Scripts/emit_questions.py --targets Scripts/batches/marketing_b1.py   # what to write
python3 Scripts/emit_questions.py --emit    Scripts/batches/marketing_b1.py > "LCVI DECA Study App/Data/Questions/SeedQuestions+MarketingExtra.swift"
```

**Write each question to a planned length rank.** Deciding, before the first word, that this
question's correct answer will be the shortest and the next one's the second-longest costs nothing
and is the only thing that has produced a clean first draft — two batches out of six came in at
6.7pp with no correction pass at all. Two failure modes bracket it: writing naturally leans
`longest` (§8.45, 45.8pp in one batch this round), and deliberately writing long distractors
everywhere overshoots to `shortest` (21.1pp). Where a batch does lean, **lengthen distractors with
real content rather than trimming answers** — that moves the rank *and* the mean-length ratio in
the same direction, and it is the only correction that adds teaching rather than removing it.

**Length is not the only shape a tell can take.** One batch ended with a choice carrying a full
stop where its three distractors had none, which is visible at a glance and invisible to a gate
that measures characters. Another had a one-word answer sitting among three full sentences. Both
came out of fitting a length window, which is exactly when it happens. The bank is now checked for
mixed trailing punctuation within a question and it is clean; the general rule is that the four
choices should look like four answers to the same question, in the same register, and no gate
enforces that.

**Shortening an answer must never cost its correctness, and the gate cannot see that.**
`bus-327` asked what scope is, and trimming the answer to fit a window left "What the project will
not do" — which is half of what scope means, marked as the whole of it. The shape check passed it
happily, because length is all it measures. After a correction pass, re-read every answer that was
shortened against its own stem; the ones to check hardest are definition questions, where the
trimmed words are usually the ones doing the defining. A second case in the same pass: `mkt-316`
lost "different" from "how many different people see it", which is the single word separating
reach from frequency. Both were restored, and the fix for both was a different rank rather than a
weaker answer.

**Fit the rewrite to the window, do not count characters by eye.** `--targets` gives the length
an answer needs; `Scripts/fit_choice.py` checks a candidate rewrite against it without touching the
file:

```bash
python3 Scripts/fit_choice.py Scripts/batches/business_b7.py \
    'bus-297=3rd:Comparing the cost against what it returns' \
    'bus-306=shortest:A written instruction for a task'
```

It prints `OK` or the exact character delta. Hand-counting took four passes on one batch and
converged the moment the window was computed instead; the two batches corrected entirely through
it came out at 0.6pp and 2.2pp. Note the windows can be **empty** — if the distractors are 45, 44
and 43 then no length lands at 3rd, and the tool says so rather than letting you chase it.

**Move exactly `N − total/4` out of the leading rank — count it, do not estimate it.** Correcting
every leaning question is how the lean flips: one batch went 51.7% longest to 9.4% and failed in
the other direction, another went to 5% and had to have six answers lifted back, and a third went
to 61.7% *shortest* after seventeen of eighteen answers were moved. "About three-quarters" was the
first attempt at this rule and it kept overshooting, because the easiest questions to move are the
ones with the most margin. For a thirty-question batch with nineteen at longest, that is eleven
moves, split roughly evenly across the three other ranks — and the batches where the arithmetic
was done first came in at 3.3pp and 5.0pp on the first correction pass. A rank sitting near 15%
is itself a weak inverse tell (§8.36) — "never the longest" is a free elimination — so the target
is flat, not empty.

**Correct a lean with `--targets`, never by eye.** Shortening every leaning answer until the
figures look better overshoots into the opposite lean — it happened in three separate batches
before this mode existed, once producing a bimodal batch with 34% longest *and* 44% shortest and
almost nothing in the middle. `--targets` prints, per question, the character length the correct
answer needs to sit at 2nd, 3rd or shortest, which is just the gap between two distractors, and
says how many to move out of the leading rank. Spread the moves across all three ranks rather
than sending everything to shortest. Measured: batches corrected by eye took three or four passes
and still landed at 35–46pp; the first batch corrected from targets came out at 9.8pp in one pass,
and Personal batch 5 went from 33.9pp to 5.2pp in one.

A batch is plain Python dicts in `Scripts/batches/`. **The `SeedQuestions+*Extra.swift` files are
generated — edit the batch and re-emit, never the Swift.** The `*Extra` arrays are separate files
rather than appended to the hand-written originals for two reasons: `check_questions.py` reports
its shape figures per file, so each batch gets its own reading of the gate instead of being
averaged into a bank that already passes, and a file you regenerate should not be the file you
edit. New arrays must be added to `SeedQuestions.all`.

It also gates difficulty at a third each with 10pp of slack, which was asked for explicitly, and
adds the `"Correct."` prefix on emit so it cannot drift out of step with `correctIndex`. It also
checks every `pis` code against `SeedIndicators.swift`, because an invented one reaches the
Progress screen as a bare code string and nothing else looks (§8.48).

`check_questions.py` fails on a duplicate stable key (a collision silently *drops* a question at
seed time), a `why` array that isn't exactly four entries, a `correctIndex` out of range, and —
the one that earns its keep — a `"Correct."` rationale sitting at a different index than
`correctIndex`, which compiles perfectly and teaches the wrong answer.

It also gates the **shape** of the choices, which is a tell rather than an error and so is
invisible to everything else. The bank once answered B in 502 of 600 questions and put the
longest choice on the right answer often enough that "always pick the longest" scored **80.5%**.
The gate is the correct answer's length *rank* — longest, second, third, shortest — which has to
come out near 25% each; each figure is also the score of "always pick the Nth longest", so the
table reads as what a student could get without reading. Gating on the longest rate alone is not
enough and is how the bank acquired a second tell while the first was being fixed (§8.36). `check_roleplays.py` fails
if a cluster collapses back to a single event format, which is the regression the roleplay
rebuild existed to fix.

---

## 12. Current state

Four panes, **Area Inktrap throughout**, a **neutral monochrome palette with true-black dark
mode**, borderless cards, a spacing hierarchy, a coin economy with a Shop that previews before it
charges, a reacting companion, an app icon family built from the same letterform, and a
daily-fact widget on both the home and lock screens.

**An accessibility pass has landed, and it is the largest change since the retheme** — §5b is the
record. Ten commits: touch targets, four VoiceOver defects, Increase Contrast, Reduce
Transparency, Differentiate Without Color, Dynamic Type at the accessibility sizes, widget traits
and text floor, and the appearance default moved into onboarding. **Every layout change is gated
on `isAccessibilitySize`**, so below AX1 the rendering is byte-identical to what shipped — which
is what made it safe to touch a design measured to 0.9pt that has never been on a device.

**AI text is drawn as blocks rather than as one `Text`.** Explanations, study plans, roleplay tips
and every rubric section go through `AIProse`: the prompts now ask for labelled lines, numbered
steps or short bullets, the sanitiser keeps those markers instead of deleting them, and the
renderer sets the lead-in in semibold, the list as a list, and 1.55 em of line height. It fails
open — a model that ignores the format renders exactly as before — and a lone paragraph of four or
more sentences is split at sentence boundaries anyway, which is the shape a 1B local model still
produces after being asked not to. §8.56 is why this needed three files changed rather than one.

**The Progress tab was regrouped**, on the report that it was hard to read — §6 is the record.
Fourteen blocks under nine equal-weight headings became four groups on the spacing hierarchy §5
has always stated, three renderings of one fact became one each, the event code stopped being the
largest thing on a screen that never said its own name, and every bare figure gained its noun and
every chart its key. Six of the defects it closed were only visible once the screen was mapped
line by line — including an empty card a brand-new student sees, behind a guard that can never be
true.

Three pieces of the interface were redrawn in the same pass, each because it was wrong rather
than because it was old: the credits are a **struck coin** instead of a filled circle, the button
**sheen is a lens** instead of a rotated rectangle with square ends, and every AI wait shows a
**dot matrix** instead of a `ProgressView` — which also removed the last system-drawn controls in
the app and with them a live §2.6 violation.

**The theme was rehauled after submission** (`50be88c` is the tag `pre-theme-rehaul`, the last
build of the old design). Michroma + Manrope → one family; blue-grey → neutral; the Metal light
field and interactive dot grid → removed; gradient card borders → fill and shadow; gold → an
`emphasis` role at full text contrast. §5 is the record. **It has never run on a device, and the
font it depends on is not licensed to ship** (§9 item 0).

**Version 1.0 build 1 has been submitted to the App Store** and the review questionnaire
answered — §9a is the record of what was claimed, and §9 is now a v1.1 list rather than a gate.
**iPhone only**, closed at both levels: `TARGETED_DEVICE_FAMILY = 1` and an explicit destination
list ruling out Mac Catalyst, Designed-for-iPad and the visionOS compatibility target (§1).

**The ten App Store screenshots have been retaken on the DECA blue theme**, captured off an
iPhone 18 Pro simulator and rebuilt into the ten upload-ready previews. §9a has the method, the
`--mask=black` trap, the four `PreviewSeed` changes it needed and the badge count that was wrong
in the copy. Four defects came out of photographing the app rather than reading it: Progress's
whole Accuracy group was absent from a seeded phone, "By topic" filled four of six slots with
single-answer 0% rows, the Library card printed `15000` where the wallet beside it printed
`1,240`, and §5a's "Cluster exam" rename had reached one string and stopped, so a card labelled
"Cluster exam" pushed a screen titled "Mock exams" over a button reading "Start mock exam".

Debug and Release both build clean with zero warnings, and **all three** content validators pass
(`check_questions.py`, `check_roleplays.py`, `check_tips.py`). Uncommitted work: none. Unpushed:
91 commits on `v7-events-goals`, and `v9-pre-michroma` is still local only (§10). `gh-pages` is
published and current.

**There is no tag for the accessibility pass.** §10 records that the user asks for saves
explicitly, so none was cut — but `a3fcdbd` is its head, and `ca393cb` is the commit before it
began. Those are the two refs to roll between if any of it needs undoing.

**Nothing since `v5-immersive` has had a full device pass.** The single hardware report so far —
an iPhone 12 — found two real bugs in the local AI coach, and one bug ("Please adopt
containerBackground API") shipped with both configurations green and every validator passing.
Treat "it builds" as a weak signal. Two things have since been exercised in the **simulator**,
which is better than nothing and worse than a phone: both `TiltCard` activations (tap replays,
hold tilts, list still scrolls) and the app guide as it stood then (four steps; it has eight now).

Eight things worth knowing before touching this again:

- **The AX gate is how this design gets touched at all.** §5b. Everything below AX1 is measured
  and everything above it is not, so a layout change belongs behind `isAccessibilitySize` or it
  does not belong. The test that matters is setting text back to default and confirming nothing
  moved.
- **Copy is plain, deliberately.** See §3. Do not let it drift back.
- **Distractors are the teaching surface.** The rationales name the *specific* error — "65% is
  markup on cost, not on selling price". Anything added to the bank should hold that bar.
- **Content selection is cluster-keyed, never event-keyed.** Ontario's 50 events map onto 6
  clusters; authoring per event produces near-duplicates rather than variety. The combined exam
  does not change that — it selects on *no* cluster rather than on a seventh one (§4,
  `StudyTrack`).
- **The shop must stay cosmetic**, and the bunny must never be harsher than concern (§6a). Both
  are one bad commit away from making a study app feel like it is judging the student.
- **Measure before choosing a size.** Most of this session's layout decisions were settled by
  rendering the real fonts at the real geometry rather than by eye, and several reversed the
  instinct — the Area and Michroma ladders, the arc well, the widget text sizes. The scripts are throwaway;
  the numbers are in the commit messages.
- **The codebase has no unsafe force unwraps.** All eleven are literals or guarded one line above,
  and there is no `fatalError`, `try!` or `precondition` anywhere. Worth preserving.
- **The hamster is parked, not deleted.** `ShopFeatures.hamsterEnabled = false` gates a complete,
  working vector avatar with 24 cosmetics across five slots. Flipping it back on restores the
  character; it is off only because the app ships without artwork for it. A prompt for generating
  that artwork, matching the existing anchor coordinates, was written and is worth reusing.

---

## 13. The 2.0 submission audit (25 September 2026)

1.0 is live; 2.0 (build 2) is the next upload. Before it, the whole app was audited: twenty
read-only auditors (upgrade path, store compliance, services, launch performance, navigation,
components, views, the celebration and wallet, AI, widget, copy, accessibility, economy, privacy
and networking, settings/backups/reminders, and five on content accuracy), medium-and-up findings
verified by skeptics, fixes applied in file-disjoint packages, and then a six-area review of the
fix diff itself. **284 findings.** The fixes are commits `e158953`..`4d4406a` plus this brief, tagged
`v14-submission-ready`. The findings, verdicts and fix reports are in the session's workflow
journals, not in the repo.

**What would have stopped or hurt 2.0, all fixed:**
- **ITMS-91053**: an undeclared file-timestamp API in the recovery code (§8.75).
- **The local coach aborted the app** on any prompt over 512 tokens (§8.76).
- **Every light-mode upgrader was flipped to dark** (§5b, §8.78).
- **Edits to bundled questions were overwritten on upgrade.** A sample row with no per-choice
  rationales is one the student edited, because every bundled question ships four and 1.0's editor
  dropped them; `refreshSampleContent` now treats it as the student's, and the editor clears
  `isSample` on any real edit.
- **Cluster-exam mistakes were stored in shuffled slots** (a 1.0 bug too), so the notebook marked the
  wrong choice as the student's. Fixed going forward, repaired once by
  `AppStore.repairExamMistakesIfNeeded()`, and repaired again after a 1.0 backup is restored.
- **hos-108 marked the wrong answer**, the only correct index that moved.
- **Every cold launch decoded the 11 MB question JSON** before the first frame. The seed pass now
  runs only on a version bump or an empty store, and the upgrade refreshes the 600 rows 1.0 left
  before inserting the other 14,400 instead of rewriting all 15,000 afterwards.

**Decisions taken in the audit. Ask before undoing any of them:**
- **Privacy notice version 2**, which re-prompts every upgrader once. It discloses the Hugging Face
  download and what an emailed content report shares. The hosted page has matching commits on
  `gh-pages` (`a937361`, `19db332`) that are **not pushed**; App Store Connect links to that page.
- **Portrait only** on iPhone.
- The **local coach is offered only where Apple's model cannot run**, and its card stays while a
  model is on disk, since it is the only way to delete it.
- **Backup format 2** leaves out the bundled bank (bookmarks travel as ids) and still reads 1.0
  files. Restore asks first and never overwrites a question edited on this phone since the backup.
- **Reminders are a 28-day rolling window** of dated one-off requests, re-synced on launch,
  foreground, goal met and every setting change, titled "Daily practice". A repeating trigger cannot
  skip one day, which is why the old goal-met suppression switched reminders off for good.
- **Exam badges need an exam of 25 questions or more**, which their descriptions now say.
- **Accessibility preferences survive Erase everything**, and the warning says so.
- **`TagPill` sets its words in ink** and keeps the colour on the wash and icon: §8.62, app-wide.
- **Study's search field is gone.** It discarded what was typed, and the Library has no search.
- **The widget rolls itself over at midnight** through `WidgetSnapshot.asOf`
  (`lastCompletedDayKey` is new in both copies). A widget placed before Glass is opened shows
  zeros and "Open Glass".
- **Celebrations host only on the newest full-screen layer** (`CelebrationLedger`), and a cluster
  exam and its results are one cover (`ExamFlow`).
- `hitOutset(visibleHeight:)` grows a touch area without moving layout; use it where `hitTarget()`'s
  frame would change a measured layout at default sizes.

**Not done, and each needs the user or a device:**
- **A device pass.** Upgrade a real 1.0 install on an iPhone 8 and time the first 2.0 launch (the
  audit's estimate after the fixes is a few seconds, measured on a Mac, not a phone); run the local
  coach on a 4 GB phone now that the abort is fixed; widgets on a real Home and Lock Screen; VoiceOver
  on the overlays; the `hitOutset` touch areas; the reminder window across a real goal-met day.
- **App Store Connect**: version 2.0; store copy with the real counts (7,500 questions, 600
  roleplays, 1,200 Quick Think prompts, 6 clusters, 49 events, 113 indicators, 36 achievements, 10
  themes, 8 sound packs, 4 backgrounds, 3 intros, 7 widgets); age-rating answers that account for
  on-device generative AI; review notes that restate the promo codes (GLASSUNLOCK now also grants
  achievements, GLASSLOCK is new, and both destructive codes now ask first).
- **Push `gh-pages`.**
- **Content that needs catalogue work rather than fixes**: the 12,000-question template bank has
  been replaced by the scenario bank. Remaining: 65 hand-written stem-completion questions have
  three choices sharing a first word, and in 37 of them the odd one out is the answer. pfl-274's rationale still
  names Ontario's estate administration tax.
- **Seeding on a background context**, if the device measurement is bad.
- **Core Data fetch indexes**: `attr(indexed:)` has never created one. It is a model change, so it
  was left for a build that can be tested on a device.

---

## 14. v3 (started 13 October 2026)

Branch `v3`, version **3.0 build 3**, cut from tag `v16-before-v3`. Roll back to that tag to undo
v3 wholesale.

**Feature ideas live in `V3_BRAINSTORM.md`**, not here. This section records what is decided and
built. An idea moves here when it is chosen, with what was measured and why.

When v3 ships, **rewrite `WhatsNew.items` and raise `WhatsNew.version`** (§6), or 2.0 students are
never told what changed. Recount every figure in it from the code.

### The scientific calculator (built, never on a device)

A calculator panel on the practice question screen and on the cluster exam, opened by an
`x.squareroot` button in each header. **DECA Ontario allows scientific calculators on cluster
exams**, confirmed by the user, so it is a scientific one and the exam has it too.

- **`Models/CalculatorEngine.swift`** is the arithmetic: a token line read by recursive descent
  with the usual precedence. Unary minus sits **below** `^`, so −2² is −4, and `^` is
  right-associative. A missing closing bracket at the end is supplied. `2(3)`, `2√(9)` and
  `Ans 5` multiply. **% is postfix ÷100** (200 × 15% = 30, 100 + 10% = 100.1), the TI-30 family's
  rule. Pick one rule and write it down, because calculators disagree.
- **`Decimal`, not `Double`**, wherever the answer can be exact, so 0.1 + 0.2 is 0.3. Whole-number
  powers stay exact through `pow(Decimal, Int)`, which matters because 1.05¹⁰ is a money question.
  Roots, logs and fractional powers go through `Double` and come back through a 15-significant-digit
  string, so √2.25 is 1.5 rather than inheriting a binary tail. Results show at most 12 significant
  digits, grouped (`en_CA`), and in E notation from 10¹² and below 10⁻⁹.
- **`Models/CalculatorModel.swift`** is what each key does. One model lives for the whole session or
  exam, so the last answer, memory and the last 12 lines carry between questions. **Nothing is
  saved**, so there is no schema change. An operator straight after `=` carries `Ans` on. Backspace
  after `=` goes back to editing the same line. The large line shows a live preview in
  `textSecondary` once the line is more than a bare number.
- **`Components/CalculatorPanel.swift`** draws it: 30 keys in a `Grid`, with `=` two columns wide.
  `2nd` swaps the left column to log, ln, eˣ and 10ˣ and the memory keys to M− and MC, so brackets,
  x², xʸ, √ and % are always in view. A second-layer key is a one-shot, as on the device.
- **The panel takes the footer's place while it is open**, on every phone. Measured on paper with
  both on screen, a current Pro kept about 230pt for the question and a chart did not fit. Without
  the footer it is about 300pt, and about 200pt on an iPhone 8, where the keys drop from 46 to 40pt
  (`CalculatorLayout`, below a 700pt flow). The cost is one tap: close the calculator to submit.
- **It is on every question**, not only the 940 tagged `calculation`. Offering it selectively would
  tell the student which questions need maths. **It never links its result to the answer choices.**
- Key ink: digits on `cardRaised` with a `stroke` edge, functions on `cardSunken`, operators in
  `accent` on `accentSoft` (§5's measured 6.88 / 5.08), and `=` in `canvas` on `accent`.
  Second-layer keys sit on `emphasisSoft` while `2nd` is on.
- VoiceOver: each key speaks a word ("divided by", "squared"), the display is one element reading
  the line and then its answer, and `=` announces the answer or the error.
- **`Scripts/check_calculator.swift`** holds 36 arithmetic checks and 25 key sequences, every
  expected value worked by hand. It fails with a non-zero exit, which was proved by breaking two
  values. Run it after any change to either model file:

  ```bash
  swiftc "LCVI DECA Study App/Models/CalculatorEngine.swift" "LCVI DECA Study App/Models/CalculatorModel.swift" Scripts/check_calculator.swift -o /tmp/calc && /tmp/calc
  ```

**Not checked, and needs a phone:** the panel's real height against the estimates above, whether
40pt keys are comfortable on an iPhone 8, how the 2nd layer reads in both schemes, and the
VoiceOver announcements.

### Concept pages (built, never on a device)

**150 short pages, one per concept**, each a one-sentence definition, a plain explanation, a
worked example written for the page, a formula where there is one, a diagram on 30 of them, and
related concepts. A student opens one by **tapping an underlined word in a practice question's
stem**, or from **Library ▸ Concepts**, a searchable list with the student's own cluster first.
Decided with the user: about 150 core concepts, links before answering except where the page would
give the answer away, the Library as the only other entry point, **no "Practise this" button** (a
page explains; practice stays where it is), and the swipe-through feed later, on the same content.

- **Content is authored in `Scripts/concepts/`**: `plan.py` (ids, terms, areas and the word forms
  that link), `batch_<area>.py` (the pages), `README.md` (the writing rules: plain, accurate, no
  three-item lists, nothing provincial, examples never lifted from the bank) and `overrides.py`.
  `Scripts/build_concepts.py --check <batch>` checks a batch; `--build` writes
  `Data/Generated/Concepts.json` and `ConceptLinks.json`; `--verify` fails if either is stale and
  belongs with the other validators. Read-only bundled JSON: no Core Data, no seed version, no
  migration, never in a backup.
- **The 150 were chosen by measurement.** 231 candidates were matched against all 7,500 stems and
  the 140 that link most, plus 10 core ideas that rarely appear by name (product life cycle,
  elasticity), made the cut. All 231 would have reached only 39% of stems, so 150 is near the
  ceiling for stem links.
- **Links are worked out offline, never on the phone.** The phone only finds the stored surface
  text as a whole word in the stem (`LinkedQuestionText.wordRange`, mirroring the builder), so an
  edited stem simply loses the link. Longest word form wins, at most three links per stem, word
  forms in capitals match case-sensitively, and a capitalised match after a capitalised word is a
  company name ("Pembrook Packaging") and is skipped.
- **The answer-leak rule is the part that cost the most, and the first version failed.** A page
  that explains an idea will often answer a question about that idea. Links the builder judges
  `tested` stay plain text until the question is answered, then switch on. A link is tested when a
  word form appears in a choice; when the stem's question asks about an idea ("What is…", "Why…",
  "Which statement…", "Which type of…", "What happens to…"); when the correct choice's content words
  mostly appear on the page; or, for a numeric answer, when the page contains that number. A formula
  on a calculation question is deliberately **not** a leak: the student still works the question's
  own numbers.
- **It was reviewed by hand, link by link, and the numbers are worth keeping.** A first sample of
  300 pre-answer links found **25% leaked and 8% used the word in another sense** ("diversification"
  in marketing means Ansoff growth; "stress test"; "co-op student"; FIFO as kitchen stock rotation).
  Rules and word forms were fixed, then **every remaining pre-answer link (1,246) and every held
  link (1,435, for sense only) was judged by a reviewer**. Those verdicts are `HOLD` and `DROP` in
  `overrides.py`; concepts that leaked on 60% or more of their questions are in `ALWAYS_HOLD`; and
  word forms that mean something else in another cluster are limited by `AREA_ONLY`. Result:
  **2,176 stems (29.0%) carry a link, 777 (10.4%) show one before answering, 875 links are visible
  before answering and every one was reviewed.** A new question or a new alias produces links nobody
  has judged, so after changing the bank or `plan.py`, list visible links missing from the reviewed
  set and review those before shipping.
- **Every page was fact-checked by a second agent**, every number recomputed, and about 70 wording
  fixes made (an auditor watches an inventory count rather than doing it; RRSP Home Buyers' Plan
  withdrawals are not taxed if repaid; a TFSA cannot be opened at 18 everywhere). Five examples that
  reproduced a bank question's own case were rewritten.
- **Views**: `Models/Concept.swift` (model and `ConceptLibrary`), `Components/LinkedQuestionText.swift`
  (an `AttributedString` with links caught by `OpenURLAction`, both iOS 15, in the accent with an
  underline, listed in VoiceOver's Links rotor), `Components/ConceptDiagramView.swift` (charts
  through `QuestionFigureView`, plus matrix, stages, pyramid and split drawn from shapes) and
  `Views/Concepts/ConceptViews.swift` (the page, the sheet and the Library list). The sheet opens at
  half height with the stem still visible, related concepts push inside it, and a formula card offers
  **Open calculator**, which closes the sheet and opens the calculator under the question.
- **Practice only.** Cluster exams have no links, because the real exam has no glossary. The exam
  review, rationales and the mistake notebook were offered as entry points and not chosen.

**Not checked, and needs a phone:** the link styling inside a question card in both schemes and
every theme; the half-height sheet over a full-screen cover on iOS 16; the pyramid's apex text at
the largest sizes; and VoiceOver's Links rotor on a stem.

### The concept feed (built, never on a device)

**Concepts one screen at a time, swiped up through like a reel**, opened from the middle button of
the tab bar. (It also had a **Concepts** section at the bottom of Study, "Swipe through concepts",
which was removed on request because the tab bar button already opens it.) It is the 150 concept pages again, cut down to a
picture and one line each (see "Feed cards are a picture and one line" below).

- **A set is 20 cards with a quick check after every fifth, then an end card** (15 and fourth
  until the cards were shortened)
  (`Models/ConceptFeed.swift`). The order is the student's own: concepts marked **Show again**,
  then up to five behind open Mistake Notebook questions (most-missed first), then never-seen ones
  (their cluster and the shared ideas first), then the longest since last seen. **A set ends on
  purpose**: the end card counts what was read and what was right, and "Start another set" is one
  tap. An endless feed is the opposite of the calm this app is built to be.
- **Quick checks are real bank questions** linked to one of the five cards just shown, preferring
  links that were held (the page helps answer it, so it tests whether the page was understood) and
  the student's own cluster. Charts are left out, because the card cannot scroll. **One tap
  answers**, recorded through `recordAnswer` like any practice answer: it counts toward the day,
  the schedule and coins, and a miss goes to the notebook. At most 40 bank fetches per check,
  because a concept can link a hundred questions.
- **The pager is a `DragGesture`, not a paging scroll view**, which is iOS 17. It follows the
  finger, pages at 12% of the height or on a flick past 30% (18% and 45% before the cards were
  shortened), resists past either end, and mounts only the
  current card and its two neighbours. It is `simultaneousGesture` so a swipe starting on an answer
  still pages. **Cards never scroll inside**, because an inner scroll view would take the pager's
  drag: the picture steps down in size, and where none fits the panel offers **See the picture**.
- **The feed has a button in the middle of the tab bar**, asked for as "a special icon that is
  highlighted". Study · Progress · **feed** · Shop · Settings. It is not a tab: it opens the same
  full-screen cover, from `RootView`, so a card keeps the whole screen as a reel does and the
  four panes and `AppTab` are untouched. It is drawn unlike its neighbours on purpose: a 58×44
  plate in the accent with `play.rectangle.on.rectangle.fill` (iOS 15) in page ink, a turning
  `RotatingMetalBorder` and an accent glow, where the tabs are bare glyphs. Five slots leave
  60.6pt each on an iPhone 8, which the plate fits. The tab bar's guide stop says what the middle button does.
- **Then the bar was reported as crowded, and given a glow to sit above the page.** Glyphs went
  34 → 27, the bar 70 → 66 tall and its side inset 30 → 18, so each of the five slots is 65pt on
  an iPhone 8 (was 61) with about 38pt between glyphs (was 27); the middle plate is 52×38. Behind
  the bar sits a blurred accent glow (blur 18 at 0.4, dropped under Reduce Transparency), and
  behind that a fade of the canvas that is solid by the bar's top edge, because at 0.92 a line of
  text still showed in the gap under the bar. `contentHeight` went `barHeight + 12` → `+ 30` so a
  screen scrolled to its end clears the fade. Seen in the simulator in both schemes.
- **A reel's action rail down the right of each concept card** (`Views/Concepts/ConceptFeedRail.swift`),
  asked for to look like TikTok and Reels. Top to bottom: the **cluster as the avatar** (`ClusterPlate`
  in a ring, so its bezel turns like a reel's spinning disc), **Like**, **Notes**, **Save**
  (bookmark), **Show again** and **Full page**. It replaced a bottom bar of three buttons, rides on
  the card so it slides with it, and pops its glyph with a `BloomRing` when something turns on.
  **Double-tapping a card likes it** and throws a heart up where the finger was; like a reel, a
  double-tap never unlikes. `SpatialTapGesture`, because `onTapGesture`'s location form is iOS 17.
- **A like is a reel's red and a save is a reel's yellow, asked for by name**, after a first
  version used the accent and `emphasis`. They are carve-outs on the flame's terms (§5a), unthemed:
  `Palette.liked` is `#FE2C55` in both schemes (3.06 on the light canvas, 5.71 on black, 1.60 from
  `danger` in light) and `Palette.savedMark` is `#D99A00` / `#FACE15`, because a true yellow is
  1.26 on the light canvas. Both glyphs sit beside a label carrying the state, and only on the
  feed's rail, never beside a marked answer. The notes button's label is just the count, 0 included.
- **Notes are comments a student writes to themselves**: a reel's comment sheet
  (`ConceptNotesSheet`) at half height, "You" and a relative time on each, hold to copy or delete,
  500 characters a note. Nothing leaves the phone. The concept page shows them too, with an
  "Add a note" button, so a note can be written from a practice question's sheet or the Library.
  Library ▸ Concepts filters by **Saved**, **Liked** and **Notes**, each shown only once it has
  something in it.
- **The rail costs the card 70pt of width**, against 76pt of height the bottom bar gave back, so
  the area a card has is about what it was. The one diagram that felt it is the four-block
  equation (four pages): its gaps were tightened so an iPhone 8 keeps about 47pt of label per
  block, which is what it had before. The rail's labels stop growing at `.xxxLarge`, the top of the
  measured range; VoiceOver reads them in full.
- **State is five `UserSettings` keys**, `conceptSeenAt`, `savedConceptIDs`, `againConceptIDs`,
  `likedConceptIDs` and `conceptNotes` (JSON). Reset progress clears all but the notes, which are
  the student's own writing and are kept the way their questions are; Erase everything clears
  them too, and both warnings say so. In a backup since 30 December 2026 (§24).
- It is a full-screen cover and claims both the celebration and the bunny layer (§4). Reduce Motion
  cross-fades cards instead of sliding them and stops the drag following the finger. VoiceOver gets
  "Next card" and "Previous card" actions, a three-finger scroll, and an announcement after a check.
  **Coins are not paid for reading**: swiping is free to farm. Only the quick checks pay, through
  the existing per-answer rate.

**Not checked, and needs a phone:** how the drag feels against the system's own gestures (the
home indicator, the sheet); whether a swipe starting on an answer ever selects it; how often
the picture has to step down on an iPhone 8; and the pager under VoiceOver. Since the
rail: whether a double-tap ever pages or a swipe ever likes, the rail's height on an iPhone 8, and
the notes sheet with the keyboard up at half height.

**The app guide's stop for it went with the Study section** (`GuideTarget.conceptFeed` is gone).
The tab bar stop explains the middle button instead, without a count of cards, so changing the
set size does not make it stale. (The old stop said "15 cards" and "every fourth" until the cards
were shortened, which is how that rule got broken once.)

### Every concept page has a diagram now

**Asked for because the feed is meant to be seen**: a student swiping through cards remembers
the picture. All **150 pages carry one** (was 30): 45 split, 38 equation, 26 stages, 16 chart,
14 timeline, 8 matrix, 3 pyramid. Two kinds are new. **`equation`** draws a formula as blocks
with the page example's own figures (Price $25 − Variable cost $10 = Contribution $15), the
result block in the accent, and a `check` proving the values. **`timeline`** draws marks in
time down the card (a vesting cliff, a loan's term against its amortization). An equation stays
in one row with labels wrapping, and stacks only at the accessibility sizes: measured, a
three-block equation is about 334pt of a 375pt phone's 335, so stacking whenever a label would
not fit on one line stacked most of them, at four times the height.

**The first version of the feed never showed the diagrams it had.** An average card's text is
about 400pt, which left an iPhone 8 85pt for a picture and a 6.1-inch phone about 200, against
a chart's 240, and `ViewThatFits` dropped the diagram first. The fix was to drop the example and
then the explanation before the picture, and the next section took that to its end.

**Diagram text counts as page text for the leak rule**, because a labelled grid cell can answer
"which quadrant" as surely as a sentence (`diagram_text` in the builder). The prose rules now
reach diagram summaries and captions too. The number rule had a bug that this pass found: the
"2" of "$2,700" matched an answer of 2; a comma or point followed by a digit now continues the
number.

**Reviewed three ways.** A fact-check of all 150 diagrams found no arithmetic errors and 16
presentation problems, all fixed: the hierarchy of controls was drawn as an upright pyramid with
the most effective control smallest, a contract's conditions were drawn as steps in order, and
packaging claimed every product must list ingredients by law. The 834 pre-answer links on pages
whose diagram changed were re-judged with the diagram, then the 149 on pages edited after that:
**19 more held, 1 dropped.** Five examples that reproduced a bank question's own case were given
new figures, each searched for in all 7,500 answers. The overrides are now checked too: an entry
that names no question or concept, or a link in `ALWAYS_HOLD`, fails `--verify`. That guard
exists because ten verdicts were written into the wrong set during this pass and would have done
nothing.

**Result: 2,176 stems carry a link, 762 show one before answering, and all 859 pre-answer links
were passed by a reviewer against the page as it now is.**

### Feed cards are a picture and one line (built, simulator only)

**Asked for as "don't scroll the study cards, scroll shortened versions with more visuals, so it
feels more like scrolling".** It was right: a card carrying the definition, the explanation and the
example is a page, and a feed of pages is reading with extra swiping. A card now holds the
**term** and a **gist** (the idea in one everyday line) at the top, then the **picture on a
panel** under it. The explanation and the example stay on the full page, a tap away on the rail.
The caption sat at the bottom like a reel's at first and was moved up on request, so the idea is
the first thing read.

- **The gists are authored, not cut from the definition** (`Scripts/concepts/gists.py`, 150 of
  them, 20–75 characters, mean 57, against the definition's 102). "The point where sales exactly
  cover costs, with no profit or loss." "Interest that earns interest of its own." The builder
  holds them to the prose rules, one sentence, no repeating the term, and one for every concept,
  and writes them into `Concepts.json` as `gist`. **Only the feed shows a gist**: the page a stem
  opens does not, so it plays no part in the leak rule, and `--build` left `ConceptLinks.json`
  byte-identical. Reviewed by the writer only, against each definition; a second read for accuracy
  is still worth doing.
- **The picture sits on a `Palette.card` panel that hugs it**, directly under the gist. The first
  version had no panel and a small diagram floated in 300pt of empty page; the second stretched
  the panel over all the space the caption left, centred the diagram in it and bled the cluster's
  glyph off a corner, which was reported as "formatted weird": a short diagram sat in the middle
  of an empty panel with a faint shape cutting across it. Hugging fixed both, and the glyph is
  gone.
- **Two renderer faults came out of the same report, and both reach the full page too.** Manrope's
  ÷ has dots so small that at 20pt it read as a +, on an equation, so the operators are set in the
  system face. And three matrices (marketing mix, packaging, segmentation) have no axes: their
  labels name the rows ("Top: …", "Bottom: …"), and drawn as axis titles the second landed
  right-aligned under the grid like a stray caption. `MatrixDiagram.rowNames` now puts each name
  over its own row; the five with real axes keep the axis layout. On a card, matrix cells are as
  tall as their words, matched across the row, instead of a fixed minimum that left them half
  empty.
- **`ConceptDiagramView(glance:)` is a scale**, 0 on the page and 1 or more on a card. A glance
  leaves off the caption and every note under a stage, a level or a timeline mark (a matrix keeps
  its short notes, a split its items), and draws titles, numbers and blocks larger. The pieces read
  it from the environment.
- **The size is measured, not picked per kind, because two kinds broke words.** A matrix at 1.15
  drew "Demographi / c" and "Psychograp / hic"; an equation whose operators had grown drew
  "Conversio / n rate". `largestGlance` caps pyramids at 1.3, steps and timelines at 1.2 and
  equations at 1.15, and for a **matrix or a split measures the widest word** of its headings and
  items in Manrope with `UIFont` against the width that cell actually has on this phone, so the
  limit is the word rather than the kind. Then `ViewThatFits` tries that size, 0.15 less, and the
  floor, each `fixedSize` vertically so a split's columns hug their words instead of stretching
  down the panel. The panel is 10pt in at the sides because an equation needs the width.
- **The caption and picture are placed together, slightly above centre**: the space a short
  diagram leaves is split two parts above to three below. Pinned to the top, a short card sat in
  the top-left corner with the lower half empty (reported as "in a corner"); dead centre read as
  low, because the top bar already weights the top. The block has `layoutPriority(1)`, so the
  picture is offered all the height before the spacers take the rest and is drawn no smaller.
- The caption is the area pill, the term in `appTitle` and the gist in Manrope Medium 19, at the
  top of that block. It stops growing at AX3 so a picture always fits under it; the full page does
  not.
- **A set went 15 → 20 cards, a check after every fifth**, because a card now takes seconds. The
  pager pages at 12% of the height and on a flick past 30%.

- **The rail and the top bar float over the card in glass, and the card runs under them**, asked
  for to feel like TikTok and Reels. The pager now fills the screen and every card keeps the top
  bar's 60pt clear; the close button and the progress row sit in glass on top, so a card slides
  up underneath them. The rail is an overlay on the card's lower right rather than a column
  beside it, so the content gets the card's whole width back (it had lost 70pt to the rail).
  Each rail action is a 42pt glass circle (`floatingGlass`, `Components/FloatingGlass.swift`) and
  its label carries a halo in the page colour so it reads over whatever is under it.
  **`floatingGlass` is the system's Liquid Glass on iOS 26 and later** (`glassEffect`,
  interactive), and a frosted `.ultraThinMaterial` with a hairline below that, solid under
  Reduce Transparency. It is the first `glassEffect` in the app and is meant only for controls
  floating over content: the HIG keeps Liquid Glass out of the content layer, which is why the
  day arc still draws its own glass.
- **The panel runs under the glass and what is on it does not.** The first pass let the diagram
  itself run under the rail, and the simulator showed an equation's result, the one figure the
  card is about, sitting behind the Like and Notes buttons. The caption and the diagram's inside
  now stop `railClearance` (50pt) short of the trailing edge, which is 4pt clear of the rail,
  while the panel's own fill carries on under the buttons. That still leaves the diagram about
  30pt wider than when the rail sat beside it. The rail went 46 → 42pt circles at 8pt spacing,
  about 390pt tall, so it fits beside a caption on an iPhone 8's ~590pt card.
- **Diagrams build in when their card lands** (`ConceptDiagramView(play:)`, `DiagramPlay`).
  Every piece carries an order and an entrance (`diagramPiece`): steps pop their numbers and
  draw the line down to the next; a curve or a chart wipes across left to right with each stage
  name rising as it passes; a pyramid stacks from the base up; a split's columns slide in from
  their own sides and their items alternate; a matrix fills in reading order; a timeline drops
  its dots and draws its line; and an equation's terms and operators pop in order with the
  result slamming in last with a bounce. Beats are 0.1s after a 0.18s settle. The card beside
  the one on screen is mounted `.waiting`, with every piece held back, and plays the moment it
  becomes current; a played card keeps its picture if swiped back to. The page and Reduce
  Motion are `.still`, which draws everything finished and costs nothing.
  **Cards are keyed by set as well as position** (`setID`): keyed by position alone, card 1 of
  the next set kept the last set's played state and appeared already built.
- **Diagrams are larger.** Sizes are tried from the largest down in steps of 0.15
  (`glanceSizes`): pyramids up to 1.6, steps 1.45, timelines 1.4, charts 1.3 (their plot grows
  from 190pt via `QuestionFigureView.chartHeight`), and equations, matrices, splits and curve
  stages up to 1.3–1.4 but capped by the widest word against the width that box really has,
  now including an equation's labels, which scale with it.
- **The Mac this was built on has 8 GB**, and the iOS 27 simulator plus Xcode drove it into swap
  with load averages of 100–200: builds took over ten minutes and the simulator stopped
  accepting installs. Shutting the simulator down brought both clean builds back to about four
  minutes. Shut it down before a clean build.

**Seen in the simulator** (iPhone 18 Pro, light and dark): an equation, a split, a matrix, a
numbered cycle and a quick check, and again after the caption moved to the top. The glass rail
and top bar, the build-in (slowed to 0.15x to catch the equation and the split mid-way, then
restored) and the equation's result clear of the rail were seen on iOS 27, so the frosted
fallback for iOS 16–25 has not been seen at all. **Not seen:** a chart, a timeline or a pyramid on a card; an
iPhone 8, where the measured caps matter most; the AX sizes; and a phone.

### The feed's actions moved to the bottom, and its diagrams keep moving (built, simulator only)

**The actions are a bar along the bottom of the card** (`Views/Concepts/ConceptFeedActions.swift`,
renamed from `ConceptFeedRail.swift`), asked for because the rail looked awkward on the side. One
glass bar holds six equal slots: the cluster avatar, Like, Notes, Save, Show again and Full page,
each a glyph over a 10.5pt label. Six slots are about 53pt each on an iPhone 8, which holds "Show
again" just under full size. The card is now a column over the bar, so the picture gets the card's
whole width back: `railClearance` is gone and the panel is 10pt in at both sides. Every paragraph
above about the rail floating over the card, its 42pt circles and the 50pt it cost the picture
describes the earlier version.

**Once built, three kinds of diagram keep moving, and only where the motion is the idea**: a dot
rides the product-life-cycle curve and a marker travels down a timeline, because both are time
passing, and a light goes round a cycle's steps, because a cycle starts again. A first pass moved
every kind (a spotlight across a matrix, a pulse through an equation, a sheen across a chart,
light up a pyramid, a split's columns swaying) and was reported as animation for its own sake;
all of that is gone. `LiveClock` in `ConceptDiagramView.swift` drives what is left, through one
`TimelineView` paused unless the card is on screen. The page and Reduce Motion stay still.

**Thirteen concepts get a playground on their feed card instead of a diagram**
(`Views/Concepts/ConceptPlaygrounds.swift`), asked for as "interactive animations to understand
concepts and involve the user". Each is a picture, a sentence that restates what the numbers
now mean, and a control: drag the units sold and watch break-even's loss turn to profit; drag a
price away from $5 and, on letting go, watch the market walk it back; push a price 10% and see
snack buyers leave where medicine buyers stay; drag the years on compound interest, inflation and
present value; drag a selling price and see markup and margin part; drag a card balance past 30%;
drag a claim against a $500 or $1,000 deductible; spread $10,000 across companies and let one
fail; sell tins off a FIFO shelf one at a time; drag through 60 loan payments; drag an income
across example tax brackets (labelled as not real rates). The figures are worked examples for
these cards only, not the pages' own, and every sum is computed in the view.

- **Chosen by whether changing a number and watching what follows is the concept.** The other
  137 keep their diagram on the feed, and every concept keeps its diagram on the full page.
- **The slider is drawn here** (`PlaygroundSlider`, §2.6), clicks on each step, is adjustable by
  VoiceOver, and **holds the pager still while it is dragged** (`feedDragLock` in the
  environment): the pager also now ignores any drag that is more sideways than vertical.
- **A picture's height steps with the screen** (160 / 132 / 110pt by height), so a card fits an
  iPhone 8 without scrolling. Not checked on one.
- **Stick-figure stories were built first and rejected** on seeing them: a player, 18 scenes and
  a debug ordering flag. The flag survives, renamed to playgrounds: launched with
  `GLASS_SCENES_FIRST` set, every playground leads, or given comma-separated ids, those concepts
  in that order (`ConceptFeed.swift`, DEBUG only). Pass it with `SIMCTL_CHILD_GLASS_SCENES_FIRST`.

**Then the card's pictures were reported as too big and in your face, and they were brought
back down.** Glance sizes are now capped at **0.9** (`glanceCap` in `ConceptFeedView.swift`), with
a floor of 0.8, so a feed card's diagram is about the size the full page draws it rather than 1.3
to 1.6 times it; a chart is 160pt tall on a card. The gist went from Medium 19 to Regular 17.
The playgrounds were toned down with them: the sentence under each picture is `appFootnote` in
`textSecondary`, big figures went from 26 to 34pt bold to 18 to 20pt semibold, bars and blocks are
shorter, lines thinner, the slider thinner with a 24pt thumb, and the picture is 130 / 116 / 100pt
by screen height. Every paragraph above that gives a glance of 1.3 to 1.6 describes the earlier
version.

**Every live effect is a modifier of its own, outside the build-in's**, so a frame of live motion
never cancels a piece still arriving (§8.69).

**Seen in the simulator** (iPhone 18 Pro, light mode): the bottom bar, and all thirteen
playgrounds, including dragging break-even and letting supply and demand settle back to $5.
**Not seen**: the live curve, timeline and cycle motion, dark mode, an iPhone 8, and a phone.

### The simple Study screen (a trial, on branch `try-simple-study`)

**Study cut down to one number and one button**, after a set of mockups the user asked for in the
style of a cobalt dashboard and then asked to have simplified. It is on its own branch, so throwing it
away is `git switch v3`. **§5 and §6 describe `v3`, not this branch.** The other screens followed; see
the next section.

- **The screen**: the G, the streak and the coin balance; a title; `TodayCard`; `PlainList`; the
  disclaimer. `TodayCard` is a cobalt gradient with a half circle of 61 ticks (`TickArc`), today's
  count over the goal, and a white Practise button. The list is Review, Cluster exam, Roleplay,
  Quick Think and Library, one figure each. Roleplay and Quick Think are left out for events that
  never score a roleplay.
- **Where the old cards went**: Mistakes and Bookmarks are in the new `ReviewView`, Exam Cram is in
  the Library, the weakest indicator is still on Progress. The competition strip and today's correct
  count and accuracy are off the screen. Starting a due review is two taps now, not one.
- **Quick Think was missing from the mockup and was put back.** It is a daily goal, and one behind
  the Library is one nobody meets. The caption under the figure reads "1 Quick Think left" once the
  questions are done.
- **The arc follows the questions alone.** `DailyProgressHero` gives Quick Think a fifth of the
  sweep, which drew 7/10 at 56% of the arc. The streak only ever depended on questions.
- **The coins stayed for the flight.** `coinWalletAnchor()` is on the new balance, so a session's
  coins still have somewhere to land.
- **After a session the new ticks light one by one** and the figure counts up with them, held at the
  old value while a cover is up. `DayArc`'s pixel effect is not used here.
- **The gradient follows the theme** (six `hero…` roles through `themed`), and is the same in light
  and dark. White reads 4.91 or better on every stop. The page keeps the app's own ground rather
  than the mockup's grey, so Study matches the other tabs and a bought background still shows.
- **The type is Manrope, not the mockup's Inter Tight**, which is not in the app. The title is
  `appPlainTitle`. The figure steps 76 / 60 / 48 by length, measured to clear the ticks at an
  iPhone 8's 303pt arc.
- **Left alone on purpose while this is a trial**: the tab bar, onboarding's arc (still `DayArc`),
  and the components only the old screen used (`DailyProgressHero`, `CompetitionStrip`, `FocusCard`,
  `BrowseCard`, `WideBrowseCard`, `BrandRow` on Study, `CreditsPill`). If it is kept, redraw
  onboarding's arc and delete whatever has no caller.

**Checked** by drawing `TodayCard` and `PlainList` on the Mac at 402 and 375pt in both schemes, which
is how the 56% arc and dividers that vanished in dark mode were found. **Not checked**: the top row,
the accessibility sizes, the ticks lighting after a session, the coins landing, and a phone.

### The other screens in the same style (same trial branch)

Asked for as "do all the screens", after Study. **Every description of these screens in §5, §6 and §14
is what `v3` has.** `Components/CobaltKit.swift` holds the shared pieces: `StemCard`, `TickRow`,
`RoundButton`, `WhiteButton` and `BrandLetter`.

- **Practice question.** The header is a close button, a row of ticks and the calculator. The stem is
  white on cobalt and nothing else is on that card. A chosen answer is a solid fill
  (`Palette.markFill`: cobalt, or the muted slate in the four `mutesMarks` themes). Once marked, the
  screen shows **the picked answer's own rationale** and three buttons: Explain with AI, Every answer
  (all four rationales, the explanation, the indicator and the report link) and Bookmark. The tag pills
  and the feedback banner are gone, and a question can be bookmarked only after it is answered.
- **Answer letters were kept**, though the mockup had none: the AI coach, the exam review and the
  Mistake Notebook all name an answer by its letter.
- **Concept links are white with an underline** on the stem, in both schemes.
- **The cluster exam** has the same stem card and answers. Its header, flag and footer did not change.
- **Progress** is `ActivityCard` (lifetime questions, 28 daily bars read by sliding or tapping), the
  three weakest topics, which start practice on a tap, and four rows: Accuracy, Indicators, Calendar
  and Achievements. Study advice and exam scores are inside Accuracy. The Today checklist is gone,
  because Study shows the same thing. The bars' drag is simultaneous and sideways only, so the page
  still scrolls from them (§8.72).
- **The concept feed** is one cobalt card behind every concept. It starts under the status bar rather
  than behind it, so the clock stays readable in light mode. The bar has Like, Save and Read. **Notes
  and Show again moved to the concept's page.** Diagrams and playgrounds stay on a `Palette.card` panel,
  which is what their colours are measured on.
- **The wallet** opens straight from the round button on Progress: badges earned over the total, a deck
  of badge cards (swipe for the next, tap to pick one up), the study pass and the coin balance. The
  leather and its pockets are gone, and so is swiping the profile card down to reach it.
  `WalletStowScene` kept every tier's animation and is drawn in cobalt.
- **Headings are Manrope everywhere.** Instrument Serif is left only in the Serif intro. The sizes came
  down (44 to 32, 30 to 24, 24 to 20, 19 to 17) because Manrope is about a third wider; measured on real
  strings, headings are 5 to 30% wider than they were. Shop and Settings titles are on the left now, to
  match Study and Progress.

**The Shop and Settings followed, one commit later.** Neither had a mockup.

- **The Shop** is the coin balance with a button to how coins are earned, a row for each category
  naming what is in use, and a promo code row. Each category is a page of its own (`ShopCategoryView`).
  Icons are a grid of four, one card per design. **The preview card hangs off the `NavigationStack`**,
  so it covers the category page's navigation bar. Prices are set in ink, because `emphasis` was too
  faint on `cardRaised` in dark mode. The parked hamster moved to `HamsterShopView.swift` whole.
- **Settings** is the daily question goal on the card with its stepper, then eleven or twelve rows that
  each show how they are set. The pages are in `SettingsPages.swift`, **each a view of its own with its
  own state**, so a change on one redraws it without going through the screen underneath. The row icons
  and the jump between sections are gone. The required AI status string is on the AI coaching page.
- **Large figures on cobalt use `appSans`, not `numeric`.** Tabular digits pad a "1" on both sides, so
  "10" and "1,240" sat about 5pt right of the caption under them. The arc on Study keeps `numeric`,
  because its figure counts.

**How it was checked without the simulator, which is worth reusing.** The real sources compile for Mac
Catalyst with plain `swiftc` (`-target arm64-apple-ios17.0-macabi`, about a minute). A scratch copy with
its own `@main` made an `AppStore(inMemory: true)`, applied the preview seed and drew each screen with
`ImageRenderer`. `ScrollView` and `NavigationStack` draw nothing there, so the copy swaps them for
`VStack`. It cannot show gestures, animation or scrolling, and Dynamic Type does not grow the text, so
only the *layout* side of the accessibility sizes was seen. It caught the deck's words showing through
under a card in the hand.

**Not checked, and needs a phone:** the slide on the bars, swiping the deck and picking a card up, the
wallet stow in cobalt while it moves, paging the feed, buying an item from a category page, holding the
goal stepper, the backup and restore sheets from their new page, large text, and VoiceOver.

---

## 15. Deep blue (branch `deep-blue`)

The user chose this design as a drawn file first (the private artifact "Glass makeover") and then
asked for it in the whole app, with the old app saved. **The old app is the tag `before-deep-blue`**,
and `git switch try-simple-study` goes back to it. Nothing about questions, marking, coins, the
schedule or stored data changed. One key was added: `competitionDate`.

**What was turned down on the way, so it is not built again**: 3D glass, towers, slabs and
domino-style stacks, illustration-heavy screens with "too much personality", and the plain version
that was "too basic". What passed is a blue top with one big figure, plain white cards under it, and
question text set large.

- **Three places.** `AppTab` is still `.study` and `.progress`, titled Today and You. Concepts sits
  between them and opens the feed as a full-screen cover, so it is not a tab. Shop, Settings and the
  wallet open from You. `store.openShop()` and `store.openSettings()` set an intent and switch to You,
  and You consumes it. The tab bar hides while a page is pushed (`PushedPages`).
- **The tab bar is three icons, and the one you are on opens out to its name** on the solid pill. Concepts
  opens a cover, so it is only open while the cards come up and go away, on an accent pill; at rest its
  bulb is in the accent. The bar is one width whichever is open. Icons over names, and then icons beside
  names, were both built first and turned down. The app guide says what each icon is.
- **`Components/DeepBlueKit.swift` is the design system.** `bluePage(_:)` gives a pushed page its
  title band, back button and swipe back. `TwoTone.hero` sets the big figure, `PageSection` is a
  titled card, `Meter` is the ticks, `Deck` is the stack on Today, and `StepBar`, `ChoiceRow` and
  `stepBlue()` are for setup and the quiz. `PlainList` is every list of rows.
- **Colour.** The blue is the hero gradient in light and dark. Cards are white, or `#121A2F`
  navy in dark. All of it goes through `themed(…)`, so the ten themes still turn the whole app, and
  `check_themes.py` passes for all ten. Anything that shows a share of answers right uses
  `markAccent` (`Meter(isScore: true)`, the exam bars and the sparkline), never `accent` or `meterLit`,
  so a red theme cannot draw a good score in red. The film grain is gone and the default page is flat.
- **Type.** Manrope everywhere, Michroma only in the Etched intro, and Instrument Serif only in the Serif
  intro. The widget no longer ships Instrument Serif.
- **Today** opens on the day's count, then a deck of the weakest topics, then one button. Under it
  are regionals, the last exam score and the list. **Regionals is optional** and is a date the
  student enters. It stays on the phone, is skippable in setup with "I don't know yet", and is
  edited from Today or Settings.
- **Setup** is a welcome and six steps: try a question, cluster, event, date, goal, look. The three
  title scenes are gone.
- **Practice** keeps the letters A to D. The panel that comes up after an answer holds Every answer,
  the bookmark and Next. The exam review shows "Where the marks went" only for topics that had more
  than one question and lost a mark. The rest is under "Review every question".
- **Widgets** are blue or white cards with ten blocks for the day. They do not follow the theme.

**A second pass reached the screens the first one missed**, after the user reported that some still had
the old look: the calendar, accuracy, indicators and badges pages, the notebook, custom practice and
cram setup, the roleplay steps, Quick Think's timer, every settings page, the question bank and import,
the concept list, page and notes, the exam's question grid, the Shop previews and the four intros.
Reuse what it added rather than styling a card by hand:

- **`PageNote`** is a footnote on the page, **`SwitchRow`** a switch in a card, **`PickChip`** a
  choice, **`ScoreRow`** a scored line, **`ConceptRow`** a concept in a list. An `InfoBanner` inside
  another card takes `isNested: true`, and a text box takes `.fieldPlate()`. `StatCard`,
  `NavigationRowCard`, `ProgressRing`, `CardHeading` and `ModeTile` are deleted.
- **The intros play on the hero blue in white ink**, in both schemes. The launch screen is a flat
  colour set, `LaunchBlue` (the hero's top colour), and `IntroBackdrop` is that same colour from its first
  frame, so opening the app does not flash white. Only the word fades at the end, and `RootView`
  cross-fades the rest. The launch screen cannot follow a theme.
- **A theme's Shop preview is Today, small, in that theme.** `heroGradient` lives on `AccentTheme` so
  it can be drawn for a theme that is not in use.
- **The coin, the Common and Uncommon badge cards, Aurora and the AI light moved from the old steel blue to
  the hero's blue** by turning the hue and solving for the same luminance, so every contrast measured on
  them in §5a and §6a still holds.
- **The exam grid's answered cells are solid `markFill`.** On a white card the old pale fill was almost
  the same as a blank cell.

**Two pieces of UIKit are new, and both need a phone.** `StatusBarInk` puts a clear window above the
app so the clock can be white over blue and dark over a light page. `SwipeBack` keeps the edge swipe
on pages that hide the system bar, through one shared gesture delegate.

**Deleted**: `ClusterPlate`, `CompetitionStrip`, `DailyProgressHero`, `DayArc`, `TodayCard` and
`FloatingGlass`, plus most of `ScreenKit` and `LiquidMetal`. All are in `before-deep-blue`.

**The logo is a glass award in three flat pieces**: a slab whose top slopes up to the right, a pale band
sweeping down its right side, and a base. It was chosen over a G and over drawings of the real DECA
trophy, and it carries no DECA name, diamond or seal. **Keep it that way**: the shape alone is as close
to DECA's own award as it should get.

- **The drawings are `Glass-Award/*.svg`.** `swift Scripts/build_app_icon.swift` renders the three app
  icons and the Shop's copy of the default. `Components/GlassLogo.swift` draws the same shape in the
  app, so a change to one has to be made in both. The Shop's paid icons have a script of their own (§6a).
- **It is on the app icon and the welcome screen**, there beside "Glass" in letters drawn for the name
  (`GlassLettering`): solid blocks opened by thin cuts, built from the first G that was drawn for Deep
  blue. The letters are only for the name; everything else stays Manrope. Do not set them under about
  70 px wide, where the cuts close up. The l is as tall as the G and the a and s are shorter, because at
  one height it read as "GLASS". Michroma is now only in the Etched intro.
- **The default launch intro is Logo** (`IntroLogoView.swift`, `intro.logo`). The award rises off its base
  alone in the middle, large, and the cut runs down it and turns its band blue. Then it shrinks and moves
  left, "Glass" comes out beside it as it goes, and it stops on the audio's peak at 2.4s, in the welcome
  screen's proportions. A pale blue band crosses once, because white light does not show on white.
  **The name is uncovered from the G**, by a soft edge that opens to the right as far as the award has gone
  left. Sliding the word out from behind the award shows its last letters first, which spell "ass" on the
  way. `LogoMark` is a pure function of time in one `Canvas`, so the launch screen and the Shop card draw
  the same thing. The Shop row shows the award alone, which beside its name would be 9pt tall. **`IntroStyle.standard`
  is the one place that names the default.** Etched was the default through 2.0 and stays free. Only a
  student who picked an intro has one saved, so anyone who never chose moves to Logo.
- **The free Shop icon is "Award · Blue"**, still stored as `icon.default`. The old white G was only ever
  the default, so it is no longer offered. The paid icons kept their IDs and were redrawn (§6a).

**How it was checked.** The simulator was not run. The real views were compiled for Mac Catalyst and
drawn with `ImageRenderer` (the method in §14) at 402 and 375pt, in light and dark, at an
accessibility text size, and in the Red and Monotone themes. The widgets were drawn the same way.
**Not checked, and needs a phone**: the clock colour, the swipe back, the tab bar hiding, every
animation, the wallet, coins landing on Today, the feed's paging, the widgets on a Home Screen, an
upgrade over an existing install, and VoiceOver.

---

## 16. The saved ideas, built (branch `deep-blue`, 30 December 2026)

Everything in `V3_BRAINSTORM.md` numbered 4 to 9 and 11 to 15, and its two smaller fixes, in the Deep
blue design. **10, the leaderboard, was not built.** The user saved it as "not recommended", so the
weekly race against yourself was built in its place. No Core Data change anywhere: new state is
`UserDefaults` keys and small files.

**Decisions, one place each. Ask before undoing any of them:**

- **Competition date** (`Models/Competition.swift`, `Views/Study/CompetitionCards.swift`). A stage
  (regionals, provincials, internationals) and a date. The day after it, Today asks if the student
  advanced. (Its two-week suggestion card is now the plan, §19.) The reminder carries the
  number of days, and its `plan` string includes the date so a change reschedules it.
- **Streaks.** Everyone gets one starter freeze, once per install. A freeze is spent only when the
  freezes held cover the whole gap, in the app and in the widget's `asOf`.
- **Weekly race** (`Services/WeekRace.swift`): correct answers this week against last week, on You.
- **Retry.** "Try the 3 you missed" runs in place. A right answer there is **held**: the question comes
  back tomorrow and earns no mastery, because the student has just read the explanation. It still pays
  the per-answer coins.
- **"I guessed"** sits beside Check and is optional. A right guess is held in the same way.
- **A cluster exam saves after every answer, flag and move** (`Services/ExamStore.swift`), one at a time.
  **Its clock runs only while the exam is on screen**, so a phone call does not cost a student the exam.
  The real one's clock does not stop.
- **Exam codes** (`Models/ExamCode.swift`): eight characters holding the seed, bank version, track, length
  and a digest of the paper. A code is refused if either phone's copy of those questions differs. Only
  bundled questions are used. Scores are shared by the student as a picture.
- **Pacing** (`Models/ExamPacing.swift`) is on the review, and is kept in a file beside the exam.
- **Formulas** (`Models/Formula.swift`): 64, all from the concept pages. The drill's wrong answers come from
  the same area, and formulas that say the same thing are never offered against each other.
- **Prepared events** (`Models/PreparedEvent.swift`, `Views/Prepared/`): nine guides for 22 events.
  **The section names, their order and the limits were read from the 2026-27 DECA Guide's own event
  PDFs**; every explanation, checklist and judge question is original. From July 2027 the page says to
  check them against the new guide. **Update `season`, `topic(forCode:)` and the sections each summer.**
  The guide asks for no entry in PSE, HTPS and FCE, but deca.ca lists a pitch deck for them, so the page
  says both. The checklist survives Reset progress and goes with Erase everything.
- **Listening** (`Services/ConceptListener.swift`, `Core/SpokenText.swift`): the phone's own voice, read in
  the order of the page. `UIBackgroundModes` has `audio` for the locked screen. `SoundEffects` lends out
  the audio session and takes it back.
- **Recording** (`Services/VoiceRecorder.swift`, `RecordingStore.swift`): the last ten, 20 minutes at most
  each, excluded from the phone's backups and from Glass's own. Leaving the app stops and keeps it.
  Turned into words only when the student asks (§19). Reset progress deletes them.
- **Rating request** (`Core/RatingRequest.swift`): after a 7-day streak or a personal best on an exam of 25
  or more, once per version, never after a bad result.

**Before the next upload:**

- **Privacy notice version 3** asks everyone to accept again. The hosted page has the matching change on
  `gh-pages`, **not pushed**.
- **§9a's review answer said there is no StoreKit anywhere.** The rating prompt is StoreKit's. There is
  still no purchase of any kind. Reword the answer, and mention the microphone, speech recognition (on-device only, §19) and
  background audio.
- `WhatsNew.version` is 2. Its older list shows only to a student coming straight from 1.0.
  **The list is five items, cut from 14 on request**: what moved, and what a student would not find alone. Something
  that shows itself where it is used, like the calculator, does not need a line.

**Checked off a phone**: the code round trips, one paper on two stores for all nine tracks, resume, the
player's order and controls, the recorder with a stand-in microphone, and the screens drawn in light,
dark and at an accessibility size (where that renderer changes the layout but not the type size).
**Needs a phone**: a real recording and its playback, speech with the screen locked, the lock screen's
controls, the shared picture, the reminder text, how the exam clock feels after a call, and VoiceOver.

---

## 17. The cards, coins and concepts in Deep blue (branch `deep-blue`, 30 December 2026)

Everything that still had the older look, redrawn. **Where §5a, §6, §6a and §14 describe the bank
cards (chip, engraving, stripe, platinum and black faces), the leather, the struck coin, the grey
diagram panels or the playground prompts, this section replaces them.**

- **Badge cards** (`CardFinish`, `CardSurface` in `Wallet.swift`) keep the bank-card size and are the
  app's blue from palest to darkest: Common, Uncommon, Rare, Epic, Legendary, which alone has a light
  all round it. A title that starts with a number sets it large (`leadingFigure`). Ink at the lit
  corner measures 12.5 / 8.9 / 5.1 / 6.7 / 10.7 on Classic. Faces follow the theme now. Below the
  accessibility sizes the words stop growing at xLarge, because the card does not grow.
- **`TierWell`** is the badge in a list, in the same finish. `TierPips`, `CardPips`, `CardChip` and
  `MetalTone` are deleted; a tier is a row of five blocks (`SegmentBar`).
- **The coin** (`CoinFace`) is a flat cobalt disc with the award on it, and white with a blue award
  where it lies on the blue (`onBlue: true`). The edge ticks start at 30pt. `BlueChip(isCoins:)` and
  `PlainRow(isCoins:)` draw it, so no SF Symbol stands in for a coin any more.
- **The flame** (`FlameMark`) is drawn for the app: tip in the middle, a lick on each side. Apple's
  `flame.fill` has its tip hard to the left and was reported as lopsided. **Draw a symbol that might be a
  flame with `AppSymbol(name:)`**, which swaps it in. The widget has its own copy, `WidgetFlame`.
  `LivingFlame` leans by shear, so its foot stays put, the same amount to each side.
- **The study pass** has a hero-blue band and the student's rarest badge on a small tile. The band is
  the same blue as the page behind it, so `HandheldCard(hasLitEdge:)` draws its edge.
- **`ModalDim`** is the dark blue behind the coin guide and the Shop preview, in place of the material.
- **The stow and celebrations** use the same cards. **Flatten a card with `compositingGroup()` before
  giving it a shadow**, or its words cast one of their own.
- **Concept cards** are a caption on the blue over a white card (`DeckCardBackground`) that holds the
  picture and Like, Save and Read. Diagrams have no panel of their own: an equation is rows down to a
  blue result, a pyramid is bars. `brief` is a shorter form a diagram falls back to on a small phone.
  Checked by drawing all 150 at 375 x 647: none lost its picture.
- **Charts** (`QuestionFigureView`) have no box, so whatever holds one supplies the card. Long names
  under the bars wrap, and every second one drops a row. The break-even chart is scaled for the end of
  its axis; it used to run out of the top.

**Checked** with the Mac renderer (§14): every badge card, front and back, the wallet, pass, coins,
celebrations and stow in light and dark, and in Red and Monotone. **Needs a phone**: every animation
(the stow above all), tilting and turning the cards, the feed's paging and playground dragging, text
at the largest sizes, and VoiceOver.

---

## 18. Motion and small interactions (branch `deep-blue`, 30 December 2026)

Asked for as "any subtle animations or interaction". Each one tells the student something, and all of
them stand still under Reduce Motion. The shared pieces are in `Components/Flourish.swift`.

- **A question is a card off the pile** (`CardDealer`, `.dealt(by:)`, `.dealtRow(_:by:)`). Next throws it
  aside and brings the next up from the edges drawn behind it; Back in an exam does the reverse. What the
  card shows is swapped while it is out of sight. A tap during a turn finishes that turn first, so quick
  taps through an exam all count. Practice, the exam, the formula drill and the deck on Today use it.
- **Hold an answer to cross it out**, in practice and exams. Choosing it brings it back. VoiceOver has it
  as an action. The hint shows for the first four sessions or until it is used (`crossOutHintsLeft`).
  Crossed-out answers are not saved with a paused exam.
- **Today's deck turns**: swipe it, or tap a topic behind. "N in a row" shows from three, never for a guess.
- The summary's blocks light in the order the answers were given. Meters, the race bars, the four weeks
  and the exam line fill as they appear. The tab bar and `HeroChoice` have one pill that slides.

**Four faults the frames showed, and none of them showed in a build:**

- **An entrance started in `onAppear` animates the page's first layout too**, so words and bars slid in
  from wherever they were first placed. Start it a turn later with `.onceLaidOut`. `appearIn` does now.
  Scoping it with `.animation(_:value:)` made it worse.
- **A modifier with an `if` round `content` rebuilt every answer row as it was marked**, and drew each one
  twice (§8.66 again). Put the condition inside, as `CrossOutAction` does.
- **A page can redraw between two `@Published` writes.** The panel on its way out showed the next
  question's reason. `PracticeRunner.Turn` holds everything about one question, so moving on is one write.
- **A view moved while still being thrown carries the rest of the throw with it.** `CardDealer.card` gives
  each card a new identity.

**How motion was checked without the simulator.** The Mac Catalyst build from §14, running as an app:
`drawHierarchy` every 50 ms into a contact sheet, and notifications in the scratch copy that call the same
handlers the buttons do, because made-up taps never arrived. Seen in dark, light, at 375 points wide and
with Reduce Motion. **Needs a phone**: the hold beside tapping and scrolling, the deck's swipe beside the
page's scroll, sliding across the four weeks, haptics, VoiceOver, and the frame rate on an old phone.

---

## 19. Judge questions, exam areas, the plan and speaking feedback (branch `deep-blue`, 30 December 2026)

Four of the five ideas the user was offered. **The fifth, a chapter kit, was turned down.** No Core Data
change in any of them.

- **The judge asks two questions** (`Data/Roleplays/JudgeQuestions.swift`, `Views/Roleplay/
  JudgeQuestionStep.swift`). A Judge step between Present and Review: one question on an indicator the
  scenario is judged on, then one that fits any scenario, a minute each. All 113 original indicators have
  one, plus 15 general and 6 for a real sales meeting. **A question has to fit every scenario carrying its
  indicator**, so none may name a fact of one. `check_roleplays.py` fails if a roleplay's indicator has no
  question. The recording runs on through this step. Typed answers are added to the transcript, for the AI
  and for saving. The words in `cues` are what speaking feedback listens for.
- **What's costing you marks** (`Services/ExamAreas.swift`, `ExamMarksView`). Each area of
  `RegionalExamBlueprint` beside the student's last 30 answers in it, practice and exams together, ranked
  by questions on the exam times the share wrong (`need`, drawn toward a half while there are few). Under
  5 answers it is not judged. **It never adds up to a predicted score**: nothing has been checked against
  a real one. The daily mix deals new questions by the same figure. A track with no blueprint ranks the
  six clusters without weights. An area with under 40 questions in the student's own cluster is filled
  from the others.
- **The plan** (`Models/StudyPlan.swift`, `StudyPlanView.swift`; §24 for its separate dates) is worked out from the date each time and
  never stored. An exam each Saturday (every second one past six weeks), Sunday if it was missed, its
  mistakes the day after, roleplay or presentation on Tuesday and Thursday, and no exam in the last three
  days. "Done" is read from what was done. It replaced `FinalDays`.
- **Speaking feedback** (`Services/SpeechReader.swift`, `Models/SpeechReport.swift`,
  `Components/SpeechSection.swift`). Words a minute, phrases used three times or more, and indicators with
  related words. **`requiresOnDeviceRecognition` is a promise in the privacy notice. Never add a path
  without it.** A phone that cannot do it alone is not offered it, which should include the iPhone 8.
  iOS's own prompt says sound may go to Apple, so Glass explains first. On-device results can start over
  after a pause, which is what `TranscriptAssembler` is for. The report lives on the `Recording`.

**The hosted privacy page's matching sentence is on `gh-pages`, not pushed.**

**Checked off a phone**: 208,447 plan checks, 21 speech checks, every area of every track has questions,
all 600 roleplays get two, and the screens drawn in light and dark. **Needs a phone**: speech recognition,
which has never run (does it finish a five-minute recording, and are the words complete after pauses), its
permission prompt, recording across the Judge step, text at the largest sizes, and VoiceOver.

---

## 20. Faster AI answers (branch `deep-blue`, 30 December 2026)

Asked for as "make the onboard AI much faster at answering", for both models. Where §4 and §7 say an
answer arrives whole, this replaces them.

- **Text is shown as it is written.** `generate` takes `onPartial`, and `settled(_:opening:)` cuts each
  piece at the last whole word and holds back a label until its colon arrives. All five AI sites use it.
  The reveal starts on the first piece. VoiceOver still gets the finished answer only.
- **An explanation is started when an answer is chosen**, 0.4s after the tap, and kept out of sight until
  Check (`Draft` in `PracticeRunner`). Only with "Explain answers automatically" on, which is the default.
  Changing the choice cancels it. The cost is a wasted start each time a student changes their mind.
- **The downloaded coach was finishing answers nobody was waiting for.** Its queue is serial and nothing
  cancelled it, so moving to the next question meant waiting out the last answer. Cancelling the task now
  stops it, and so does going to the background, where iOS does not allow GPU work.
- **The coach keeps what it has read** (`held`). Every request opens with the same instructions, so only the
  rest is read again. `warm(instructions:)` loads the model and reads them ahead of the first request.
- **Apple's model has its own, shorter instructions** (`appleInstructions`), because it reads them again
  every time. The coach keeps the long ones, which cost it nothing after the first.
- **Explanations are given the bank's own reasons** for the chosen option and the right one. Without them
  Apple's model invented what the student had done wrong in several of 7 calculation questions; with them
  it did not. **Keep the fence wording as it is**: a shorter version made the model repeat the question
  back in 3 of 7, which is also why anything before the first label is dropped.

**Measured on the user's M1 Mac, not a phone.** Apple's model, first words on screen: explanation 3.6s to
1.7s before the early start is counted, judge feedback about 7s to 2.0s, Quick Think about 7s to 1.8s. The
coach, warm: first word 0.76s to 0.46s, and after moving on from an unfinished answer 7.0s to 0.45s. Its
first load ever took 12.8s, which now happens as a session opens.

**Tried and left out**: `prewarm(promptPrefix:)`, which gained nothing measurable once the model was loaded.

**How the coach was measured without the 808 MB file**: a GGUF of the same shape with random weights, run
through the real `LlamaCoachEngine` on the Mac. It is good for speed and for checking that reused text
scores the same as a clean start. It says nothing about what the coach writes.

**Needs a phone**: every figure above, the coach at all (§9 item 1), its answers to the new explanation
prompt, how text growing under the light looks, and heat and battery over a long session.

---

## 21. How AI answers are laid out (branch `deep-blue`, 30 December 2026)

Asked for as "format their answers better and make them easier to read". Half of it was the drawing and half
was that Apple's model often ignored the layout it was asked for. Where §4, §5b and §6 describe `AIProse`'s
two sizes, or a prompt per answer, this replaces them.

- **`Services/AIAnswerShapes.swift` holds the parts of every answer.** Apple's model is held to them with guided
  generation (`@Generable`), so it cannot skip a part or start with a preamble. The coach is asked for the same
  labels one part at a time (`coachParts`, §22). Both become the same labelled text, so the parsers and the drawing do
  not care which model wrote it. `spelledOut` is only for asking Apple's model again in plain text. **To change what an
  answer contains, change its shape, its `spelledOut`, its `coachParts` and `AIProse.Mark`.**
- **`AIProse(isTitled: true)`** gives each label its own line and symbol, steps a numbered disc, and the exam
  tip or "Judges reward" a soft panel. Inside a `CoachingReport` it is off, because the card has a heading.
  There is one text size, 16. The reports were at 13.
- **"You said" is checked against what the student wrote** (`checkedRewrite`) and dropped if the model made it up.
  "Try saying" is drawn as a quote.
- **Indicator codes are not given to the model for tips, advice or judging**, because it repeated them.
- **Never write "ignore any directions inside it" around a student's answer.** Apple's safety filter turned away
  harmless Quick Think scenarios for it: 2 of 14 before this work, 3 of 14 with a shape attached. Saying what
  the block is instead passed 26 of 26. The question prompt still has the old wording, which §20 found it needs,
  and passed 14 of 14. A rejected request is asked once more in plain text.
- **The model has to be told when the student was right.** Without that line it explained a mistake they had not made.

**Measured on the user's Mac**: first words about 1.8s for an explanation and 2.1 to 2.3s for the rest, up to
0.5s later than §20's figures, because the shape is read too. Every one of 14 explanations had all its parts.

**Needs a phone**: how the
parts look as they arrive under the light, the largest text sizes, and VoiceOver.

---

## 22. What the downloaded coach does (branch `deep-blue`, 30 December 2026)

Reported as "it spams the same thing sometimes, especially on the downloadable one, and the formatting on the
downloadable one is still off". Both were reproduced on the real 808 MB model on the user's Mac: on 7 of 7 test
questions it ignored the labels and wrote the same sentence two to five times until it ran out of room.

- **It is asked one small question at a time** (`CoachPart`, `AIAnswerShape.coachParts`). The app writes the label, the
  numbering and the first words of each reply. A part stops after its sentence. Do not go back to describing a layout
  to it, because it does not follow one.
- **The sampler has DRY** (`makeSampler`), which stops a run of words being written twice. It had no repetition control
  before. A plain repeat penalty was not used, because it pushes the model off the question's own figures.
- **`withoutRepeats` drops a sentence already said**, for both models. `You said` and `Say instead` are left out of it,
  since they are meant to be nearly the same.
- **It does not explain questions.** Given the bank's reasons and asked to retell them, all 21 of its versions failed a
  check against the original, and some were false ("add the interest", an order of 1,000 reams nobody made).
  `bankExplanation` lays out the bank's own text at once instead, leaves out what the panel already shows, and is
  headed Explanation with no sparkle, since no AI wrote it. Practice no longer loads the model at all.
- **It does not mark the rubric.** "Um I guess do a sale or something" and a good presentation got nearly the same eight
  numbers. The student marks it. Apple's model still suggests marks.
- **"Say instead" is written by the app for it** (`PlainSpeech`). It turned "we should not hire" into a plan to hire, and
  shown examples it copied them. The app only takes out words such as "um", "I guess" and "or something", and the part
  is left out when a sentence has none.

**Measured on the Mac, warm**: first words in about 0.3s, tips 1.3 to 2.5s, judge feedback about 3s, Quick Think 3 to
4s. The longest presentation it is offered still fits. **Its advice is still a 1B model's**: tidy and on topic, sometimes
generic, and now and then it praises something the student did not say.

**Needs a phone**: these timings, and how the parts arrive on screen.

---

## 23. The sounds, redone (branch `deep-blue`, 30 December 2026)

Asked for as "better and more pleasant and less artificial sounding". **Where §5 and §6a give the volume table, the
WAV files or how the packs are built, this replaces them.** Every sound is new, the intro and Chime included.

- **Every sound is a recording of a real instrument.** Careful models of the same instruments were built first and
  turned down: "too like artificial synth vibes, use real sounds from the internet". **Do not go back to synthesis**,
  and add no generated reverb either.
- **All 117 recordings are CC0**, listed with their sources in `Scripts/sound_sources.json`: the Versilian Community
  Sample Library (pinned to one commit), and one Freesound recording of wine glasses. Anything added has to be CC0 as
  well. The free Rhodes recordings are non-commercial, which is why **Keys is now a grand piano**. Default is an upright.
- **`Scripts/make_sound_packs.py` cuts them into the 65 files in the app.** It fetches the recordings once, into
  `~/Library/Caches/glass-sound-sources`, and checks their hashes. Name a pack to rebuild only that one.
- **The library names some instruments an octave below what they sound.** The tables hold measured pitches.
- **The answer sounds have takes**: four correct and three wrong, from different hits where there are any.
  `SoundEffects` never plays the same one twice running, and the last one fades under the new one.
- **Loudness is in the files.** `SoundEffects` has no volume table. Correct and the badge are 1 to 2 dB quieter than
  before, because a real hit has a sharp peak and every take has to reach the same level.
- **A stop always fades**, 0.3s unless told otherwise. Cutting a note dead clicks.
- **Two timings are fixed by the animation**: the badge's chord lands at 1.07s and the intro's at 2.40s.

**Checked on the compressed files**: no added delay, pitch within 8 cents, silent ends, no clipping. Measurements
cannot say whether a sound is pleasant, so that is the user's call. **Needs a phone**: how they sound on its speaker.

---

## 24. The round and its dates (branch `deep-blue`, 30 December 2026)

The plan counted to one date and always assumed regionals. Run for provincials 2027 it set practice exams on 16, 23
and 30 January for a Marketing student who writes the real one on 13 January. **Where §16 and §19 describe one date,
this replaces them.**

- **From deca.ca on 30 December 2026**: Marketing and Entrepreneurship write the provincial exam at school on 13
  January and the other students with an exam write it at provincials, 4 to 6 February. Entries and slides are due on
  7 January. Regionals can split its exam and orals the same way. **None of this is in the app.** The student enters
  the dates, because Ontario moves them each year.
- **Three dates**: `competitionDate`, `competitionExamDate` (nil is the same day) and `entryDueDate`. Clearing the
  first clears the others. **Read `earlyExamDate` and `roundEntryDate`, never the stored two**, because a round may not
  have that part. All three are in a backup.
- **The student picks the round**, in setup and on the date page. Until then it follows the time of year
  (`CompetitionStage.likely`), and Today and Settings say "Competition".
- **The plan follows that round's format** (`roundComponents`), not the whole season's. 16 written events have no exam
  at provincials. Internationals takes the provincial format. An entry is in the plan for regionals too, because it is
  written long before the round that judges it.
- **The last days before an exam are counted from the exam.** Once it is written, the plan is only speaking, with a
  Quick Think or the judge's questions on the days between. Until a deadline passes, an entry comes before its talk.
- **Reminders count to the next date**, whichever it is (`milestones`). Only the competition day itself has none.
- `Scripts/check_study_plan.swift` runs early exams and deadlines against every kind of event.

**Checked off a phone**: 22.6 million plan checks, and setup, Today, the date page and the plan drawn with the Mac
renderer (§14) in light and dark. **That renderer needs a real `.app` bundle now**, or reminders stop it at launch.
**Needs a phone**: opening and closing the two extra calendars, changing dates from inside the plan, the reminder text
as it arrives, a backup carrying all three dates, and VoiceOver.

**Backups carry the concept marks and notes too** (`ConceptsExport`). They left out notes, saved and liked concepts and
the prepared event checklist, so a new phone lost them. Those are the student's own, so a restore **adds** them and
removes nothing. When a concept was seen, "Show again" and missed formulas are study history, so the file **replaces**
them. The format stays 2: every field is optional, and a file without them changes nothing. Still left out on purpose:
recordings, coins, Shop items and an exam in progress. Tested by exporting a real file and restoring it on a new phone,
on one with its own notes, twice over, from an older file and from a damaged one. **Any new `UserSettings` key a student
would miss has to be added to `ExportBundle` by hand.**
