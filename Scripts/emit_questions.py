#!/usr/bin/env python3
"""Turn authored question data into a Swift seed file, balanced for length rank.

Why this exists
---------------
`check_questions.py` gates the *shape* of the choices, and that gate is the
hard part of adding questions at volume. Position is dealt at random per
presentation (Models/ChoiceOrder.swift), so the only tell left is length: if
the correct answer is reliably the longest — or reliably the second longest,
which is the tell the bank acquired while the first one was being fixed — a
student can score without reading. The gate is the correct answer's length
*rank* across longest / 2nd / 3rd / shortest, which has to come out near 25%
each.

Writing to that by hand does not work. A correct answer is naturally the
most complete statement on the screen, so an unbalanced batch lands around
40-50% longest without anyone intending it. This script measures a batch
before it becomes Swift and reports exactly which questions to re-word, so
the fix happens in the authoring data rather than in 12 lines of Swift.

It does NOT pad or trim text automatically. Padding a distractor to hit a
metric is how the second tell got created (§8.36), and terminology questions
have an irreducible floor — the BCG cells are "cash cow", "star", "question
mark" and "dog", and stretching those to match wrecks the question. The
script's job is to tell the author where the batch is leaning; the author
re-words the question.

Authoring format
----------------
A batch is a Python list of dicts, one per question:

    {
      "key":   "mkt-101",              # unique across the whole bank
      "diff":  "medium",               # easy | medium | hard
      "text":  "...",                  # the stem
      "choices": ["...", "...", "...", "..."],
      "correct": 2,                    # index into choices
      "explain": "...",                # shown after answering
      "why":   ["...", "...", "...", "..."],   # one per choice, in order
      "tags":  ["pricing", "margin"],
      "pis":   ["MK:002"],
    }

The "Correct." prefix on why[correct] is added here rather than typed, so it
can never drift out of step with `correct` — which is one of the failures
check_questions.py exists to catch.

Usage
-----
    python3 Scripts/emit_questions.py --check  batchfile.py
    python3 Scripts/emit_questions.py --emit   batchfile.py > out.swift
"""
import argparse
import importlib.util
import io
import os
import re
import sys
from collections import Counter

DIFFICULTIES = {"easy", "medium", "hard"}
MAX_LEAD = 25            # matches check_questions.py
MAX_RANK_DEVIATION = 0.15
MAX_MEAN_RATIO = 1.25
# Asked for explicitly: an even spread of easy, medium and hard rather than the
# medium-heavy mix a batch drifts toward on its own. 10pp of slack off a third,
# because forcing an exact split would mean promoting a question to "hard" for
# arithmetic reasons rather than because it is harder.
MAX_DIFF_DEVIATION = 0.10


def load_batch(path):
    spec = importlib.util.spec_from_file_location("batch", path)
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod.CLUSTER, mod.SWIFT_NAME, mod.QUESTIONS


SEED_INDICATORS = os.path.join(
    os.path.dirname(os.path.dirname(os.path.abspath(__file__))),
    "LCVI DECA Study App", "Data", "SeedIndicators.swift")


def known_indicator_codes():
    """The codes SeedIndicators.swift actually defines.

    An invented code is invisible to every other check: it compiles, it seeds,
    and `PerformanceIndicatorService.makeRow` falls back to
    `SeedIndicators.text(forCode:) ?? code` — so the Progress screen grows an
    indicator row, and a live focus chip, labelled with the bare string
    "FI:085" where a sentence should be. Caught here because nothing else can.
    """
    with io.open(SEED_INDICATORS, encoding="utf-8") as fh:
        return set(re.findall(r'code: "([A-Z]{2}:\d+)"', fh.read()))


KNOWN_PIS = known_indicator_codes()


def structural_problems(questions):
    """Everything check_questions.py would fail on, caught before emitting."""
    problems, seen = [], {}
    for q in questions:
        k = q.get("key", "<no key>")
        if k in seen:
            problems.append(f"{k}: duplicate key within this batch")
        seen[k] = True
        if q.get("diff") not in DIFFICULTIES:
            problems.append(f"{k}: difficulty {q.get('diff')!r} not one of {sorted(DIFFICULTIES)}")
        if len(q.get("choices", [])) != 4:
            problems.append(f"{k}: {len(q.get('choices', []))} choices, expected 4")
            continue
        if not 0 <= q.get("correct", -1) <= 3:
            problems.append(f"{k}: correct index {q.get('correct')} out of range")
        if len(q.get("why", [])) != 4:
            problems.append(f"{k}: why has {len(q.get('why', []))} entries, expected 4")
        if any(w.startswith("Correct.") for w in q.get("why", [])):
            problems.append(f"{k}: do not type the 'Correct.' prefix — it is added on emit")
        if not q.get("tags"):
            problems.append(f"{k}: no tags")
        if not q.get("pis"):
            problems.append(f"{k}: no performance indicators")
        for code in q.get("pis", []):
            if code not in KNOWN_PIS:
                problems.append(
                    f"{k}: {code} is not in SeedIndicators.swift — an invented "
                    f"code renders as the bare string on the Progress screen")
        if len(set(q["choices"])) != 4:
            problems.append(f"{k}: duplicate choice text")
    return problems


NUMBER = re.compile(r"-?\d[\d,]*(?:\.\d+)?")
APPROX = ("about", "roughly", "approximately", "around", "~")


def verify_calculations(questions):
    """Check that a calculation question's arithmetic produces its answer.

    This exists because of one real failure. A present-value item asked whether
    $3,000 now beat $3,600 in two years at 8%, and the wrong option was marked
    correct — $3,600 / 1.08^2 is $3,086, so waiting wins. `check_questions.py`
    passed it without complaint, and it could not have done otherwise: it
    verifies that the "Correct." rationale sits at `correctIndex`, which says
    nothing about whether that index is the right one. Nothing downstream of
    the author was checking the sums.

    So any question tagged `calculation` must carry a `check` expression that
    evaluates to the number the correct choice displays. The tool evaluates it
    and compares against the numbers parsed out of that choice — numerically,
    not as text, so $1,234.50 and 1234.5 compare equal. Where the choice hedges
    with "about" or "roughly" a 5% tolerance applies, because those answers are
    deliberately rounded.

    It cannot catch a question whose stem is ambiguous or whose distractors are
    wrong. It does catch the answer being in the wrong place, which is the
    error that actually happened and the one a student would learn from.
    """
    problems = []
    for q in questions:
        is_calc = "calculation" in q.get("tags", [])
        expr = q.get("check")
        if not is_calc:
            if expr:
                problems.append(f"{q['key']}: has a check but is not tagged 'calculation'")
            continue
        if not expr:
            problems.append(f"{q['key']}: tagged 'calculation' but carries no check expression")
            continue
        try:
            # min/max/abs/round are the arithmetic a bottleneck or a
            # variance question genuinely needs; everything else stays out.
            raw = eval(expr, {"__builtins__": {
                "min": min, "max": max, "abs": abs, "round": round}}, {})
        except Exception as exc:
            problems.append(f"{q['key']}: check {expr!r} did not evaluate — {exc}")
            continue

        # Some calculation questions have a prose answer the arithmetic
        # supports rather than a number it produces — "demand is inelastic",
        # "Project A". Those carry a boolean check instead, which has to come
        # out true.
        if isinstance(raw, bool):
            if not raw:
                problems.append(f"{q['key']}: boolean check {expr!r} is false")
            continue
        value = float(raw)

        answer = q["choices"][q["correct"]]
        found = [float(m.group().replace(",", "")) for m in NUMBER.finditer(answer)]
        if not found:
            problems.append(f"{q['key']}: correct choice {answer!r} contains no number to check")
            continue
        loose = any(w in answer.lower() for w in APPROX)
        # 5% where the choice hedges, 0.5% otherwise — enough to accept an
        # answer rounded to one decimal place, far too tight to accept a
        # different calculation.
        tol = abs(value) * (0.05 if loose else 0.005)
        tol = max(tol, 0.005)
        if not any(abs(f - value) <= tol for f in found):
            problems.append(
                f"{q['key']}: check {expr!r} gives {value:,.2f}, which is not the "
                f"correct choice {answer!r}")
    return problems


def rank_spread(questions):
    """Share of questions where the correct answer is the Nth longest choice.

    Mirrors check_questions.rank_spread exactly, ties included: a tie splits
    its credit across the ranks it spans, so four equal-length choices count
    25% toward each rank rather than being scored as "longest". That detail
    matters — a naive sorted().index() scores the *best* possible shape as the
    worst, and correcting against it would manufacture the second tell that
    §8.36 warns about.
    """
    spread = [0.0] * 4
    for q in questions:
        lens = [len(c) for c in q["choices"]]
        mine = lens[q["correct"]]
        longer = sum(1 for L in lens if L > mine)
        tied = sum(1 for L in lens if L == mine)
        for rank in range(longer, longer + tied):
            spread[rank] += 1.0 / tied
    return [s / len(questions) for s in spread]


def rank_of_correct(q):
    """Whole-number rank, for the per-question listing only."""
    lengths = [len(c) for c in q["choices"]]
    return sorted(lengths, reverse=True).index(lengths[q["correct"]])


def shape_report(questions, label):
    n = len(questions)
    names = ["longest", "2nd", "3rd", "shortest"]
    shares = rank_spread(questions)
    worst = max(abs(s - 0.25) for s in shares)

    correct_mean = sum(len(q["choices"][q["correct"]]) for q in questions) / n
    distractor_lens = [len(c) for q in questions
                       for i, c in enumerate(q["choices"]) if i != q["correct"]]
    ratio = correct_mean / (sum(distractor_lens) / len(distractor_lens))

    over = []
    for q in questions:
        lens = [len(c) for c in q["choices"]]
        correct_len = lens[q["correct"]]
        longest_other = max(l for i, l in enumerate(lens) if i != q["correct"])
        if correct_len - longest_other > MAX_LEAD:
            over.append((q["key"], correct_len - longest_other))

    print(f"\n  {label}: {n} questions")
    print("  length rank of the correct answer (flat = 25% each)")
    for i, nm in enumerate(names):
        bar = "#" * round(shares[i] * 60)
        print(f"    {nm:>9}  {shares[i]*100:5.1f}%  {bar}")
    print(f"    worst deviation from flat: {worst*100:.1f}pp "
          f"(limit {MAX_RANK_DEVIATION*100:.0f}pp) "
          f"{'OK' if worst <= MAX_RANK_DEVIATION else 'OVER'}")
    print(f"    mean correct / mean distractor: {ratio:.2f}x "
          f"(limit {MAX_MEAN_RATIO:.2f}) {'OK' if ratio <= MAX_MEAN_RATIO else 'OVER'}")

    difficulty = Counter(q["diff"] for q in questions)
    diff_shares = {d: difficulty.get(d, 0) / n for d in ("easy", "medium", "hard")}
    diff_worst = max(abs(v - 1 / 3) for v in diff_shares.values())
    print("    difficulty: " + ", ".join(
        f"{d} {difficulty.get(d, 0)} ({diff_shares[d]*100:.0f}%)"
        for d in ("easy", "medium", "hard"))
        + f"  worst off-third {diff_worst*100:.1f}pp "
          f"(limit {MAX_DIFF_DEVIATION*100:.0f}pp) "
          f"{'OK' if diff_worst <= MAX_DIFF_DEVIATION else 'OVER'}")
    pis = Counter(p for q in questions for p in q["pis"])
    print(f"    indicators touched: {len(pis)} "
          f"(busiest {pis.most_common(1)[0][0]} x{pis.most_common(1)[0][1]})")

    failures = []
    if diff_worst > MAX_DIFF_DEVIATION:
        lean = max(diff_shares, key=lambda d: abs(diff_shares[d] - 1 / 3))
        failures.append(f"difficulty leans '{lean}' at {diff_shares[lean]*100:.0f}% — "
                        f"the mix is meant to sit near a third each")
    if worst > MAX_RANK_DEVIATION:
        # Name the direction so the author knows which way to re-word.
        lean = names[max(range(4), key=lambda i: shares[i])]
        failures.append(f"rank spread leans '{lean}' by {worst*100:.1f}pp — "
                        f"re-word stems so the correct answer sits elsewhere")
    if ratio > MAX_MEAN_RATIO:
        failures.append(f"correct answers average {ratio:.2f}x the distractors — "
                        f"lengthen distractors with real content, do not trim answers")
    for key, lead in over:
        failures.append(f"{key}: correct choice leads the field by {lead} chars "
                        f"(limit {MAX_LEAD})")
    return failures


def swift_string(s):
    return '"' + s.replace("\\", "\\\\").replace('"', '\\"') + '"'


def wrap(text, indent, width=96):
    """Break a long Swift string literal across lines at the author's own
    sentence boundaries is not possible — Swift has no implicit concatenation
    — so long literals simply run long. Kept as one line deliberately."""
    return text


def emit(cluster, swift_name, questions, header):
    out = [header, "", "import Foundation", "", "extension SeedQuestions {", ""]
    out.append(f"    static let {swift_name}: [QuestionData] = [")
    for q in questions:
        why = list(q["why"])
        why[q["correct"]] = "Correct. " + why[q["correct"]]
        a, b, c, d = q["choices"]
        out.append(f'        q("{q["key"]}", .{cluster}, .{q["diff"]},')
        out.append(f'          {swift_string(q["text"])},')
        out.append(f'          {swift_string(a)}, {swift_string(b)}, '
                   f'{swift_string(c)}, {swift_string(d)},')
        out.append(f'          correct: {q["correct"]},')
        out.append(f'          explanation: {swift_string(q["explain"])},')
        out.append(f'          why: [{swift_string(why[0])},')
        for w in why[1:]:
            out.append(f'                {swift_string(w)},')
        out[-1] = out[-1][:-1] + "],"
        out.append('          tags: [' + ", ".join(swift_string(t) for t in q["tags"]) + '],')
        out.append('          pis: [' + ", ".join(swift_string(p) for p in q["pis"]) + ']),')
        out.append("")
    out.append("    ]")
    out.append("}")
    return "\n".join(out) + "\n"


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("batch")
    ap.add_argument("--check", action="store_true")
    ap.add_argument("--emit", action="store_true")
    ap.add_argument("--targets", action="store_true",
                    help="for each leaning question, the character length the "
                         "correct answer needs to sit at each rank — turns the "
                         "correction pass from guesswork into arithmetic")
    ap.add_argument("--list", action="store_true",
                    help="per-question length ranks, worst lead first — the "
                         "work list for correcting a leaning batch")
    args = ap.parse_args()

    cluster, swift_name, questions = load_batch(args.batch)

    problems = structural_problems(questions) + verify_calculations(questions)
    if problems:
        print(f"STRUCTURAL PROBLEMS ({len(problems)}):", file=sys.stderr)
        for p in problems:
            print("  " + p, file=sys.stderr)
        sys.exit(1)

    if args.targets:
        # Correcting a lean by eye reliably overshoots into the opposite lean —
        # it happened three times before this was written. The fix is to work
        # out what length the correct answer actually needs to be, which is
        # just the gap between two distractors.
        names = ["LONGEST", "2nd", "3rd", "shortest"]
        counts = [0, 0, 0, 0]
        rows = []
        for q in questions:
            lens = [len(c) for c in q["choices"]]
            mine = lens[q["correct"]]
            other = sorted((l for i, l in enumerate(lens) if i != q["correct"]),
                           reverse=True)
            rank = sum(1 for l in other if l > mine)
            counts[rank] += 1
            rows.append((rank, q["key"], mine, other,
                         (other[0] + other[1]) // 2,
                         (other[1] + other[2]) // 2,
                         other[2] - 2))
        rows.sort(key=lambda r: (r[0], -r[2]))
        print(f"{'key':<10}{'rank':>9}{'len':>5}   {'distractors':<18}"
              f"{'->2nd':>6}{'->3rd':>6}{'->short':>8}")
        for rank, key, mine, other, t2, t3, t4 in rows:
            print(f"{key:<10}{names[rank]:>9}{mine:>5}   {str(other):<18}"
                  f"{t2:>6}{t3:>6}{t4:>8}")
        target = round(len(questions) * 0.25)
        print(f"\ncurrent {dict(zip(names, counts))}, flat would be {target} each")
        for i, nm in enumerate(names):
            if counts[i] > target:
                print(f"  move about {counts[i] - target} out of '{nm}'")
        return

    if args.list:
        rows = []
        for q in questions:
            lens = [len(c) for c in q["choices"]]
            mine = lens[q["correct"]]
            other = max(l for i, l in enumerate(lens) if i != q["correct"])
            rows.append((rank_of_correct(q), mine - other, q["key"],
                         sorted(lens, reverse=True)))
        rows.sort(key=lambda r: (r[0], -r[1]))
        names = ["LONGEST", "2nd", "3rd", "shortest"]
        print(f"{'key':<10}{'rank':>9}{'lead':>6}  lengths (desc)")
        for rank, lead, key, lens in rows:
            print(f"{key:<10}{names[rank]:>9}{lead:>+6}  {lens}")
        longest = sum(1 for r in rows if r[0] == 0)
        target = round(len(rows) * 0.25)
        print(f"\ncorrect-is-longest: {longest} of {len(rows)} "
              f"(near {target} would be flat) — "
              f"re-word about {max(0, longest - target)} of the widest leads")
        return

    if args.emit:
        header = (
            "//\n"
            f"//  SeedQuestions+{swift_name[0].upper() + swift_name[1:]}.swift\n"
            "//  LCVI DECA Study App\n"
            "//\n"
            f"//  {cluster[0].upper() + cluster[1:]} cluster — additional practice items.\n"
            "//\n"
            "//  Sample practice questions written for this app.\n"
            "//  These are NOT official DECA Ontario or DECA Inc. exam questions — they are\n"
            "//  original practice items modelled on the style of cluster exams so the app is\n"
            "//  usable the moment it is installed. Import your own bank from Settings ▸\n"
            "//  Question Bank Manager to study material from your own class or club.\n"
            "//\n"
            "//  Generated from an authored batch by Scripts/emit_questions.py. Edit the\n"
            "//  batch and re-emit rather than editing this file by hand.\n"
            "//"
        )
        sys.stdout.write(emit(cluster, swift_name, questions, header))
        return

    failures = shape_report(questions, args.batch)
    if failures:
        print(f"\n  SHAPE PROBLEMS ({len(failures)}):")
        for f in failures:
            print("    " + f)
        sys.exit(1)
    print("\n  batch is clean — safe to emit")


if __name__ == "__main__":
    main()
