# App Store preview remake report

27 September 2026. The ten previews in `/Users/shail/Desktop/Glass-AppStore-Previews/` have been rebuilt from the current dark-mode captures in `/Users/shail/Desktop/Glass-AppStore-Screenshots/`. The current presentation uses a white-to-pearl background throughout. Earlier previews and raws are preserved in each folder's `archive-2026-09/`; later iterations are backed up in `Glass-AppStore-Previews/archive-before-background-refresh/`, `archive-before-cover-refresh/`, `archive-before-white-minimal/`, `archive-before-spacing-pass/`, `archive-before-3d-frames/`, `archive-before-aluminum-frame/`, `archive-before-editorial-refresh/`, `archive-before-cover-hero/`, and `archive-before-product-set/`. The unused `s9-unlock.png` remains the 20 September capture. No upload, push, or tag was done.

## Code and source checks

- DEBUG capture launch argument commit: `7a5b182` — “Add a DEBUG launch argument that opens one question for store captures.” The route uses `PracticeSessionService.buildFromIDs` and the normal Study presentation. The earlier clean Debug and Release builds succeeded without relevant warnings; the flag is wrapped in `#if DEBUG`.
- `python3 Scripts/check_questions.py`: 7,500 questions, 1,250 in each of six clusters.
- `python3 Scripts/check_roleplays.py`: 600 roleplays.
- Marketing Progress indicator list: 66 codes. `SeedIndicators.swift` has 20 Marketing codes and 46 shared codes, and `PerformanceIndicatorService.stats(cluster:)` includes both groups for the Marketing selection. The 159 distinct seed codes across all clusters are not the count shown in that list.
- `MockExamPreset.official`: 100 questions and 70 minutes, shown in the UI as **Full length**.
- `UserSettings.swift`: daily goal defaults to 10. `StreakRules.maxFreezes`: 2.

## Pan and copy

The question pan uses `gb-mkt-138`, a Marketing control-chart question with legible chart labels and short choices. The first candidate, `gb-mkt-145`, had overlapping Pareto category labels in the app. `s2a-question.png` shows the full chart and all four unanswered choices. `s2-every-option.png` shows the same question after the correct **Night 8** answer, the Correct banner, and three complete option rationales. The chart's lower edge could not share that answered frame with three rationales because the answer rows and general explanation sit between them.

Changed preview copy in `build-previews.py`:

| Slot | Final copy |
|---|---|
| 02 | “7,500 questions,” / “1,250 in each cluster, some with a chart to read.” |
| 09 | “All 66 of them, sorted weakest first. Tap one to drill it.” |
| 10 | “Your study is stored on this phone. Practise offline, even on a plane.” |

Slot 10's former absolute line was rewritten after checking `PrivacyPolicy.swift`: the student may choose to export data or send a content report. Other slot copy was retained. No preview contains the old 15,000 or 2,500 claims.

## Visual QA and crop changes

All ten outputs were opened at full size. The status bars show 9:41, full signal, a black Dynamic Island, and no charging bolt. The serif headline numbers 7,500, 100, and 70 read correctly. The question and exam pan pairs have the intended matching screen states and no word cut at the canvas seam. Slot 10's phone is whole and centered.

- Slot 04: the earlier floating streak crop was removed for the white layout. The centered phone shows the **7 of 10** arc, **11 day streak**, and **8 due** pill together.
- Slot 09: the crop includes the whole revised “What to practise” card, all three rows, and “See all 66”. Its card was lowered slightly to balance the white space above and below it.
- Slot 10: the jump chips and first Settings card fit below the preview headline. The phone was raised slightly to match the copy-to-phone spacing elsewhere.
- Slot 08: the phone is centered in the white layout. The September green date row is partly covered by the app's tab bar **in the raw capture**. The stat strip, Today's progress, calendar header, and first calendar rows remain visible.

Remaining visual limits from the supplied raws: slot 02 starts with the last word of the question stem (“cause?”) above the chart, while keeping the whole chart and four choices; slot 03 cannot show the fourth rationale in the source capture at this framing. No raw was retaken or altered for this handoff.

## Background refresh

An earlier renderer pass added colored light bands behind the content. Its review grid remains at `Glass-AppStore-Previews/QA/background-refresh-grid.png` for comparison.

## Cover refinement

The title card was then simplified: the metallic lettering, reflection, rays, and dust were removed. That intermediate cover is backed up in `archive-before-white-minimal/`; its review grid remains at `Glass-AppStore-Previews/QA/cover-refresh-grid.png`.

## White minimal redesign

All ten cards now use pure white backgrounds and dark editorial type. The phone cards place the existing dark-mode captures in restrained device frames. Colored light effects, background grain, and the floating streak crop were removed. Phones remain within the side margins; slot 09 retains the enlarged indicator card. The cover uses a flat dark Michroma wordmark and keeps the independence disclaimer. The raw captures and app code were not changed.

## Spacing check

The question, daily goal, roleplay, exam, Progress, and privacy cards now leave 162–188 authoring pixels from the lowest supporting-copy ink to the phone top. Their centered device frames have at least 164 pixels of side margin and at least 30 pixels below the frame. Slot 09's shorter indicator card has 427 pixels above it and 488 below it. All headings and supporting lines stay inside the 110-pixel text gutters. The whole set was checked again in the updated `QA/white-minimal-grid.png`; the chart, answers, streak, calendar, indicator rows, and Settings controls remain visible.

## Selected 3D frames

Slots 04 (Study), 05 (roleplay), and 10 (Settings) now have a modest perspective turn and a matte side rail that follows the rounded frame. The question, explanation, exam, and Progress screens remain straight for legibility. The three altered cards were inspected at full size and in the updated `QA/white-minimal-grid.png`; the other seven previews match the prior exports byte for byte.

## Satin aluminum finish

Every phone card now has a narrow silver rim with a soft vertical light falloff and subtle surface texture. The three angled phones also show a shaded aluminum sidewall and physical side buttons. Their restrained lighting keeps the frames distinct from the dark app screens without making the white layout glossy. The ten exports were checked as a set in `QA/white-minimal-grid.png`; representative flat and angled phones were inspected at full size. Slots 01 and 09, which have no phone frame, remain byte-identical to the previous exports.

## Editorial type and background refresh

That pass added tracked blue Manrope SemiBold section labels above the Instrument Serif headlines, retaining Manrope for the supporting copy and Michroma for the Glass wordmark. A white-to-pearl gradient, soft blue-gray halo, and thin circular contours gave the backgrounds more depth while keeping the app screens legible. At that stage, the cover placed the wordmark over a larger optical motif, with a prominent two-line statement and the original factual explainer and independence disclaimer. The device framing, phone positions, raw captures, and app code were not changed. The ten-card `QA/editorial-grid.png` and full-size checks of the cover, question, and Study cards showed no text collisions or clipped devices.

## Product-led cover

The current cover replaces the prior title-slide composition with a large Study screen in the satin aluminum 3D frame. The Michroma wordmark and short Instrument Serif headline lead directly into the app image. The concentric contours, section label, and generic slogan were removed from slot 01; a soft white-to-pearl field remains. The factual line about cluster exams and roleplays and the independence disclaimer are readable. `QA/cover-hero-grid.png` shows the complete set. Slot 01 was checked at full size; slots 02–10 remain byte-identical to the prior exports.

## Product-led full set

Slots 02–10 now use the cover's white-to-pearl studio light, a small Michroma Glass signature, larger Instrument Serif headlines, and the existing Manrope supporting copy. The blue section labels and circular background contours are gone. Slots 02–03 and 06–07 retain straight phones for chart and exam legibility; the three existing angled phones keep their satin aluminum sides. Slot 09 now shows the entire indicator screen in a phone instead of a detached crop, including all three weakest-indicator rows and “See all 66.” The feature cards retain their alternating alignment and phone spacing. The cover remains byte-identical to the approved hero version. `QA/product-set-grid.png` is the current set review image.

## Built files and dimensions

`python3 build-previews.py /Users/shail/Desktop/Glass-AppStore-Screenshots /Users/shail/Desktop/Glass-AppStore-Previews` reported **built 10 previews**. `sips -g pixelWidth -g pixelHeight` confirmed **1284×2778** for every file:

| File | Dimensions | Bytes |
|---|---|---:|
| `01-title.png` | 1284×2778 | 1,785,072 |
| `02-pan-questions.png` | 1284×2778 | 2,399,898 |
| `03-pan-explained.png` | 1284×2778 | 2,526,166 |
| `04-ten-a-day.png` | 1284×2778 | 2,489,303 |
| `05-roleplays.png` | 1284×2778 | 2,709,801 |
| `06-pan-hundred.png` | 1284×2778 | 2,553,783 |
| `07-pan-seventy.png` | 1284×2778 | 628,341 |
| `08-the-month.png` | 1284×2778 | 2,267,096 |
| `09-indicators.png` | 1284×2778 | 2,394,697 |
| `10-no-account.png` | 1284×2778 | 2,243,187 |

`SCREENSHOTS_REPORT.md` remains uncommitted. The application code and simulator were left alone during this build-and-QA pass.
