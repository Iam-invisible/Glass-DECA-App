# Handoff: remake the ten App Store preview images

For Codex. Written 27 September 2026 by Claude, which will review the result. Read the
whole file first, then read `~/Desktop/Glass-AppStore-Previews/CAPTURE.md`. That file is the
existing capture guide and most of its method still holds. `CLAUDE.md` §9a has the
background on the preview set.

Code work happens on the branch `content-v2` (tag `v15-scenario-bank` is the current state).
Do not push, tag, or switch branches. **Do not upload anything to App Store Connect.** The
user does that.

---

## 1. Why the set has to be remade

The ten previews in `~/Desktop/Glass-AppStore-Previews/` were built on 20 September 2026.
Since then, two things have made them wrong.

1. **The copy makes a false claim.** Slots 2 and 3 (the question pan) say **"15,000
   questions"** and **"2,500 in each of the six clusters."** The template questions were
   retired, and the bank is now **7,500 questions, 1,250 per cluster**. Uploading these
   images as they are would advertise twice the questions the app has.
2. **The screens have changed.** The 2.0 audit (25 September) changed several screens:
   - Study lost its search field (§6 of the brief).
   - Settings was regrouped into eight cards with a row of jump chips.
   - Progress and the wallet changed.

   Every capture from 20 September predates that. Treat all nine raw captures as stale, and
   retake all nine (plus `s9-unlock.png`).

There is also something new worth showing. **Questions can now carry a chart** (a Pareto
chart, a control chart, a break-even chart and so on). The question pan should show one.

## 2. Keep the design, change the content

The ten-slot structure, the layouts, the ambient light, the tilts, the grain, and the
**1284×2778** output size all stay as they are. They were tuned carefully and CAPTURE.md and
§9a explain why. Do not redesign any slot. The work is:

- fresh captures of the current app;
- corrected copy;
- a chart question in the pan.

Current slots, from `build-previews.py`:

| Out file | Slot | Uses |
|---|---|---|
| 01-title.png | Title card, drawn by the script | nothing |
| 02/03-pan-*.png | Question pan | s2a-question, s2-every-option |
| 04-ten-a-day.png | Daily goal and streak | s1-study |
| 05-roleplays.png | Roleplays | s5-roleplay |
| 06/07-pan-*.png | Cluster exam pan | s8-mocksetup, s4-mock |
| 08-the-month.png | Progress calendar | s6-progress |
| 09-indicators.png | Indicator card (cropped) | s6b-indicators |
| 10-no-account.png | Privacy closer | s7-settings |

## 3. Step 1: back up, then make the app reach one exact question

1. **Back up first.** Copy the current ten previews and the nine raw captures into
   `~/Desktop/Glass-AppStore-Previews/archive-2026-09/` and
   `~/Desktop/Glass-AppStore-Screenshots/archive-2026-09/`. Nothing gets overwritten
   without a copy.

2. **Add a DEBUG-only launch argument that opens one chosen question.** Practice sessions
   pick questions at random, so there is currently no way to land on a specific question
   for the pan. Add it next to `PreviewSeed.captureLaunchFlag` in
   `Services/PreviewSeed.swift`:
   - `GLASS_PREVIEW_QUESTION <key>` (the next launch argument is a bank key such as
     `gb-mkt-145`). After the seed runs, it opens a practice session containing just
     that question, through the normal path that presents `PracticeSessionView`.
   - Build the session with the existing `PracticeSessionService` (`buildFromIDs` exists).
     The id is `UUID.stable("question-\(key)")` (`Data/StableID.swift`). Do not add a
     second way of presenting a session.
   - Wrap it **entirely in `#if DEBUG`**, like `captureLaunchFlag` and the `GLASSPREVIEW`
     promo code (§6a). It must not exist in a Release build. Verify that with
     `nm`/`strings` on the Release binary, or by the build itself.
   - Follow the brief's rules: `SWIFT_DEFAULT_ACTOR_ISOLATION = MainActor`, no warnings, and
     a **clean** build in both configurations with warnings grepped (§11).
   - Commit: "Add a DEBUG launch argument that opens one question for store captures".

3. **Check the seed still produces the right state.** `seedVersion` is now 10 and the bank
   changed, so the first launch after install inserts 7,500 questions. Wait for it to finish
   before capturing.
   - Confirm the phone shows **no** What's New prompt, **no** "Want a quick tour?" invitation
     and **no** privacy gate. `PreviewSeed` writes the flags for these.
   - If one appears, fix the seed (DEBUG only) rather than tapping past it: a real phone would
     not show it again, but a fresh capture phone will on every run.

## 4. Step 2: capture, following CAPTURE.md

The no-simulator rule in `CLAUDE.md` §3 is lifted **for this capture only**, as it was last
time (§9a).

Follow CAPTURE.md exactly for:
- launching `DeviceHub.app`;
- the `simctl status_bar` override (9:41, full signal, **discharging** at 100%);
- **dark mode**, **default Dynamic Type**;
- `--mask=black` on every screenshot;
- the three-second wait after each tap.

Use an iPhone 18 Pro simulator, whose 1206×2622 aspect is right for the canvas.

Save into `~/Desktop/Glass-AppStore-Screenshots/` under the same names:

| File | Screen and state |
|---|---|
| `s1-study.png` | Study, scrolled to the top. The day arc part-filled (the seed stops at 7 of 10), the streak fire burning, the "N due" pill visible. **There must be no search field**: if you see one, you are on a stale build. |
| `s2a-question.png` | Launch with `GLASS_PREVIEW_SEED GLASS_PREVIEW_QUESTION gb-mkt-145`. The question unanswered, with the **Pareto chart fully visible** and all four choices on screen. If the four choices and the whole chart do not fit on one screen, scroll to keep the whole chart and the choices, and record what you did. |
| `s2-every-option.png` | The **same question** after choosing the correct answer (Shade mismatch), scrolled so the chart's lower edge and at least three whole rationales show. These two are one pan, so both halves must be the same question. |
| `s4-mock.png` | A cluster exam running: the timer counting, one question flagged and not answered. |
| `s5-roleplay.png` | A roleplay brief: the scenario, your role, the judge's role, the indicators. |
| `s6-progress.png` | Progress, framed on the stat strip with the calendar's run of days below it. |
| `s6b-indicators.png` | Progress, the What to practise card, placed between 0.10 and 0.64 of the screen height (this slot is cropped). |
| `s7-settings.png` | Settings, scrolled to the top. The header, the jump chips and the first card visible. |
| `s8-mocksetup.png` | Cluster exam setup with the **Official** preset selected (100 questions, 70 minutes). |
| `s9-unlock.png` | The `streak_7` celebration the seed queues at launch. Nothing uses it now; keep capturing it. |

**Why gb-mkt-145.** It is a Marketing question, and the seed's student is in Marketing
(Marketing Communications Series). It is a scenario with a short stem and short choices, and
its Pareto chart is the kind of chart the old question bank never had.
- Open it once in the app before capturing and check that it reads well: `Scripts/bank/general_marketing_b06.py`.
- If the chart and choices cannot share a screen legibly, the fallback is another Marketing
  question with a chart and short choices. Search `ScenarioQuestions.json` for `"cluster":
  "marketing"` with a `figure`. Name the one you used in the report.

## 5. Step 3: correct the copy in `build-previews.py`

**Every number is recounted from the code, never copied from this file or the old copy**
(CAPTURE.md, "The copy, and where its numbers come from"). Current values, which you must
verify:

| Claim | Where to count it | Expected |
|---|---|---|
| Questions in the bank | `python3 Scripts/check_questions.py` (in the repo) | 7,500, 1,250 per cluster |
| Roleplays | `python3 Scripts/check_roleplays.py` | 600 |
| Indicators | `SeedIndicators.swift` (cluster indicators, not counting the shared areas) | 113 |
| Exam length | `MockExamPreset.official` | 100 questions, 70 minutes |
| Daily goal default | `UserSettings.swift` | 10 |
| Freezes cap | `StreakService` / `UserSettings` | 2 |

**Indicators.** The shared business indicators (EC, EI, CO…, `SeedIndicators.shared`) were
added with the scenario bank. Count what the **Progress indicator list actually shows**.
- If that count is no longer 113, the slot 9 copy ("All 113 of them") is wrong: fix it to
  the true number, keeping it in the Manrope sub.
- Say in the report how you counted.

**Changes to make:**

- `pan_questions()`:
  - The left headline becomes `["7,500", "questions,"]`. Instrument Serif has no digit-1
    problem here (CAPTURE.md's rule), but check it at full size anyway.
  - The left sub becomes two lines saying the per-cluster count and that some come with a
    chart. For example `["1,250 in each cluster, some", "with a chart to read."]`.
  - The right headline and sub ("every option explained." / "A reason under all four,
    including the three you ruled out.") stay, as long as they are still true. They are:
    every question has four rationales.
- `slot_private()`, "Your work never leaves the phone. It all works on a plane.":
  - Check this against `Data/PrivacyPolicy.swift` (privacy notice version 2). Version 2
    discloses the optional model download and what a student chooses to share in an emailed
    content report.
  - The claim stays true only if nothing about a student's study record leaves the phone
    without them choosing to send it.
  - If it is not exactly true, rewrite the sub so it is. The App Review answer in §9a says the
    only outbound request is the user-started model download.
- Every other slot: keep the copy unless a recount contradicts it.
- **Copy rules** (brief §3, CAPTURE.md):
  - no "not just X, but Y";
  - no three-item lists;
  - no em dashes;
  - plain words;
  - numerals, not spelled-out numbers.

Also update CAPTURE.md:
- the date of this capture;
- the new `s2a`/`s2` instructions (the launch argument and gb-mkt-145);
- the copy table's counts.

## 6. Step 4: build and check every image

```bash
cd ~/Desktop/Glass-AppStore-Previews
python3 build-previews.py ~/Desktop/Glass-AppStore-Screenshots ~/Desktop/Glass-AppStore-Previews
sips -g pixelWidth -g pixelHeight *.png | grep -E "png|pixel"
```

All ten must be exactly **1284×2778**.

Then **open and look at every one of the ten at full size**. A passing script does not mean a
good image; §9a has three defects that were only visible that way. Check each for:

- stale UI (a search field on Study, the old Settings layout);
- a What's New prompt, the tour invitation, or a celebration on a screen that should not have one;
- the Dynamic Island region as dark as the status bar around it (the `--mask=black` trap);
- 9:41, full bars, no charging bolt;
- the pan halves showing the same question, and the seam not cutting a word;
- the chart legible at the size the phone is drawn;
- headline digits reading correctly at full size;
- the phone in slot 10 whole and centred.

## 7. Report

Write `SCREENSHOTS_REPORT.md` in the repo root, uncommitted. It should give:

- the commit hash for the launch argument;
- the question used for the pan, and why if not gb-mkt-145;
- every recounted figure and where it came from, including how the indicator count was taken;
- the final copy for every slot that changed, and whether the slot 10 privacy line was kept or
  rewritten;
- the `sips` output;
- any defect you saw and fixed, and anything you were unsure about.

Claude will then look at all ten images before the user uploads them.

## 8. Do not

- Redesign slots, change the output size, or touch the layout coordinates beyond what a new
  capture strictly needs.
- Add or drop slots.
- Change anything in the app other than the DEBUG launch argument (and the seed, only if it
  shows a prompt it should not).
- Upload, push, or tag.
- Leave the simulator's status-bar override or dark mode set when you finish. Clear them with
  `xcrun simctl status_bar <udid> clear` and `xcrun simctl ui <udid> appearance light`.
