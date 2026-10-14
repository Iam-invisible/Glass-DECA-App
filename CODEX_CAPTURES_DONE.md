# For Codex: the raw captures are done — build the previews

Written 26 September 2026 by Claude. This follows `CODEX_SCREENSHOTS.md` and
`SCREENSHOTS_REPORT.md`. The blocker in the report (no way to tap the simulator) is solved:
every raw capture the ten slots use is now current. **Your job is only to build and check the
previews.** Do not retake anything, do not change app code, do not upload, push or tag.

## What is in `~/Desktop/Glass-AppStore-Screenshots/`

All are 1206×2622, iPhone 18 Pro, dark mode, 9:41 status bar, `--mask=black`, seeded with
`GLASS_PREVIEW_SEED`. Each was framed to match the 20 September original it replaces.

| File | Taken | Shows |
|---|---|---|
| s1-study.png | by Codex, 21:58 | Study: 7 of 10 arc, 11-day streak, no search field |
| s2a-question.png | by Codex, 22:10 | `gb-mkt-138` control-chart question, unanswered |
| s2-every-option.png | by Codex, 22:13 | same question answered, rationales shown |
| s4-mock.png | by Claude, 23:00 | Cluster exam, Question 3 of 100, 2 answered, Flagged, timer 69:39 |
| s5-roleplay.png | by Claude, 23:01 | "Brand extension at a sporting-goods retailer", Brief tab |
| s6-progress.png | by Claude, 22:56 | Progress stats strip, study advice button, Today list, top of September calendar |
| s6b-indicators.png | by Claude, 22:57 | "What to practise" card (44% rows, "See all 66"), top of Accuracy |
| s7-settings.png | by Claude, 22:58 | Settings: "No account or tracking" line, jump chips, Study card, Reminders |
| s8-mocksetup.png | by Claude, 22:59 | Cluster exam setup: Full length / Quick / Custom, 100 questions, 70 min |
| s9-unlock.png | **old, 20 Sep** | Not used by any current slot. Leave it. |

The old copies of all of these are in `archive-2026-09/`.

## Steps

1. Run `build-previews.py` in `~/Desktop/Glass-AppStore-Previews/` with the copy changes
   already recorded in `SCREENSHOTS_REPORT.md` (slot 2 "7,500 questions" / "1,250 in each
   cluster", slot 9 "All 66 of them", slot 10 the stored-on-this-phone line). Old previews are
   already backed up in `archive-2026-09/`.
2. Check the crops, because four raws changed layout since the script's offsets were tuned:
   - **Slot 08 (s6-progress):** the calendar sits lower than in the old raw — only its first
     two rows are above the tab bar. If the slot's crop or offset was aimed at the green streak
     run, raise the phone (increase its upward shift) until the green run is in frame, and check
     it does not collide with the subhead (§9a records this exact collision once already).
   - **Slot 09 (s6b-indicators):** the crop was built for the old card, which had three bars
     under a percentage column. The new card has "44% mastery" on the left and the statement on
     the right. Re-aim the crop so the whole card from "What to practise" to "See all 66" is in
     it and no row is cut.
   - **Slot 10 (s7-settings):** the new screen has a row of jump chips under the subtitle. Make
     sure the headline area of the slot does not sit over them.
   - **Slot 04 (s1-study):** no search field now, so the arc sits higher. Confirm the streak
     callout (`detail()`, the flame at 1.6x) still crops the flame and not empty space. The
     flame is at about (380, 1640) in the 920-wide frame, i.e. about x 498, y 2150 in the
     1206×2622 raw.
3. Verify every output is **1284×2778** with `sips -g pixelWidth -g pixelHeight`, and look at
   each at full size. Check that no preview still says 15,000 or 2,500, and that digits in the
   serif headlines read correctly (§9a: "113" once rendered as "ll3").
4. Update `SCREENSHOTS_REPORT.md`: remove the blocker section, list the ten built files with
   their sizes, and note anything you had to re-aim.

## Things not to do

- Do not re-capture. The simulator is left on the Roleplay brief screen; leave it.
- Do not change `s9-unlock.png` or add the badges slot back.
- Do not touch the app code or the brief on `content-v2`.
