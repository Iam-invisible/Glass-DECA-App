#!/usr/bin/env python3
"""Builds the scenario bank (Data/Generated/ScenarioQuestions.json) from batches.

The bank that replaces the 12,000 template questions is written the way the
3,000 individually written ones were: in batches of about 30, each question
whole, each batch gated before it lands. It is emitted as JSON rather than
Swift because a few thousand more Swift literals is build time for nothing.

Two kinds of batch live in Scripts/bank/:

  scenario  a real situation for one of the catalogue's concepts, replacing
            the 25 template wordings of a definition. Key "sc-<slug>-NNN".
  general   the shared business areas every DECA exam tests (Economics,
            Emotional Intelligence, Communications, Quality Management and
            the rest; SeedIndicators.shared). Filed under one cluster and
            written in that cluster's world. Key "gb-<slug>-NNN".

A batch file:

    CLUSTER = "marketing"
    KIND = "general"
    QUESTIONS = [dict(key=, diff=, text=, choices=[4], correct=, explain=,
                      why=[4], tags=[], pis=[], figure={...}?, figure_check=?,
                      check=?), ...]

`why` is typed without the "Correct." prefix; it is added here, as
emit_questions.py does. `check` is the calculation gate (§8.47); `figure` and
`figure_check` are Scripts/figures.py.

    python3 Scripts/build_bank.py --check Scripts/bank/general_marketing_b01.py
    python3 Scripts/build_bank.py --targets Scripts/bank/general_marketing_b01.py
    python3 Scripts/build_bank.py --build
    python3 Scripts/build_bank.py --progress
"""
import argparse
import importlib.util
import json
import pathlib
import re
import sys
from collections import Counter, defaultdict

HERE = pathlib.Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))

import emit_questions as eq          # noqa: E402  the gates the 3,000 passed
import figures                       # noqa: E402
from check_questions import BANNED, ROOT as WRITTEN, fingerprint, split_top_level, unquote  # noqa: E402

PROJECT = HERE.parent
BATCHES = HERE / "bank"
OUTPUT = PROJECT / "LCVI DECA Study App" / "Data" / "Generated" / "ScenarioQuestions.json"
# Figures again, keyed by question key: the app reads this small file to draw
# a chart rather than decoding the whole bank to find one.
FIGURES = PROJECT / "LCVI DECA Study App" / "Data" / "Generated" / "QuestionFigures.json"

CLUSTERS = {
    "marketing": "mkt", "finance": "fin", "hospitality": "ht",
    "businessManagement": "bm", "entrepreneurship": "ent",
    "personalFinancialLiteracy": "pf",
}
KINDS = {"scenario": "sc", "general": "gb"}
# Per cluster, when the bank is complete. check_questions.py holds the same
# numbers; they are the plan the user agreed (about 7,500 distinct questions).
TARGETS = {"scenario": 500, "general": 250}

MIN_STEM = 60   # a scenario names someone and gives a fact before it asks
# Every question declares its style. Scenarios are how real DECA items read;
# direct concept questions ("Which pricing method adds a standard markup to
# cost?") are asked for as well, so a student can check an idea before being
# asked to apply it. Asked for alongside a gentler difficulty mix.
STYLES = {"scenario", "direct"}
DIRECT_SHARE = (0.25, 0.50)  # per batch


def load(path):
    spec = importlib.util.spec_from_file_location(path.stem, path)
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod.CLUSTER, mod.KIND, mod.QUESTIONS, getattr(mod, "STYLE_MIX_EXEMPT", False)


_WRITTEN_STEMS = None


def written_stems():
    """Stems of the 3,000 individually written questions, so a short direct
    question ("What is a tariff?") is caught at --check rather than only when
    check_questions.py reads the whole bank."""
    global _WRITTEN_STEMS
    if _WRITTEN_STEMS is None:
        _WRITTEN_STEMS = {}
        for path in sorted(WRITTEN.glob("*.swift")):
            for b in re.split(r'\n        q\("', path.read_text(encoding="utf-8"))[1:]:
                head = split_top_level('q("' + b[:b.index('correct:')])
                if len(head) >= 2:
                    _WRITTEN_STEMS[fingerprint(unquote(head[1]))] = b[:b.index('"')]
    return _WRITTEN_STEMS


def prose_problems(key, text):
    lowered = text.lower()
    return [f"{key}: uses {term!r}, which the copy rules ban" for term in BANNED if term in lowered]


def batch_problems(path, cluster, kind, questions, mix_exempt=False):
    out = []
    if cluster not in CLUSTERS:
        return [f"{path.name}: CLUSTER {cluster!r} is not one of {sorted(CLUSTERS)}"]
    if kind not in KINDS:
        return [f"{path.name}: KIND {kind!r} is not one of {sorted(KINDS)}"]
    prefix = f"{KINDS[kind]}-{CLUSTERS[cluster]}-"
    out += eq.structural_problems(questions) + eq.verify_calculations(questions)
    for q in questions:
        key = q.get("key", "<no key>")
        if not re.fullmatch(re.escape(prefix) + r"\d{3}", key):
            out.append(f"{key}: key must look like {prefix}NNN for a {kind} batch in {cluster}")
        twin = written_stems().get(fingerprint(q.get("text", "")))
        if twin:
            out.append(f"{key}: same stem as the individually written {twin}; ask it another way")
        style = q.get("style")
        if style not in STYLES:
            out.append(f"{key}: style must be one of {sorted(STYLES)}")
        elif style == "scenario" and len(q.get("text", "")) < MIN_STEM:
            out.append(f"{key}: stem is {len(q.get('text', ''))} characters; a scenario "
                       f"needs a situation before the question (at least {MIN_STEM})")
        # A form tell: three distractors opening on the same word ("Only...",
        # "To...") beside an answer that does not. A student can pick the odd
        # one out without reading. Articles are exempt; they carry no signal.
        choices, correct = q.get("choices", []), q.get("correct")
        if len(choices) == 4 and isinstance(correct, int) and 0 <= correct < 4:
            opener = lambda s: s.split()[0].lower() if s.split() else ""
            others = {opener(c) for i, c in enumerate(choices) if i != correct}
            if len(others) == 1 and opener(choices[correct]) not in others \
                    and not others & {"a", "an", "the"}:
                out.append(f"{key}: every distractor starts with {others.pop()!r} and the answer "
                           f"does not, so the answer stands out by form")
        for field in [q.get("text", ""), q.get("explain", ""), *q.get("choices", []), *q.get("why", [])]:
            out += prose_problems(key, field)
        if "figure" in q:
            shape = figures.figure_problems(key, q["figure"])
            out += shape
            if not q.get("figure_check"):
                out.append(f"{key}: a question with a figure needs a figure_check stating the fact "
                           f"its answer reads off the chart")
            elif not shape:
                # Only a well-formed figure can be asked what it shows.
                out += figures.run_figure_check(key, q["figure"], q["figure_check"])
        elif q.get("figure_check"):
            out.append(f"{key}: figure_check without a figure")
    if not mix_exempt:
        share = sum(q["style"] == "direct" for q in questions) / len(questions)
        lo, hi = DIRECT_SHARE
        if not lo <= share <= hi:
            out.append(f"{path.name}: {share:.0%} of questions are direct; aim for "
                       f"{lo:.0%} to {hi:.0%} so the batch mixes both styles")
    return out


def record(cluster, kind, q):
    why = list(q["why"])
    why[q["correct"]] = "Correct. " + why[q["correct"]]
    rec = {
        "key": q["key"], "cluster": cluster, "kind": kind, "difficulty": q["diff"],
        "text": q["text"], "choices": q["choices"], "correctIndex": q["correct"],
        "explanation": q["explain"], "choiceRationales": why,
        "tags": q["tags"], "performanceIndicators": q["pis"],
    }
    if "figure" in q:
        rec["figure"] = q["figure"]
    return rec


def all_batches():
    return sorted(BATCHES.glob("*.py")) if BATCHES.exists() else []


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("batch", nargs="?")
    ap.add_argument("--check", action="store_true", help="gate one batch")
    ap.add_argument("--targets", action="store_true", help="length targets for a leaning batch")
    ap.add_argument("--build", action="store_true", help="gate every batch and write the JSON")
    ap.add_argument("--progress", action="store_true", help="counts against the plan")
    args = ap.parse_args()

    if args.check or args.targets:
        path = pathlib.Path(args.batch)
        cluster, kind, questions, exempt = load(path)
        problems = batch_problems(path, cluster, kind, questions, exempt)
        if problems:
            print(f"PROBLEMS ({len(problems)}):")
            for p in problems:
                print("  " + p)
            sys.exit(1)
        if args.targets:
            # Same arithmetic emit_questions.py prints; reuse its loader path.
            sys.argv = ["emit_questions.py", str(path), "--targets"]
            eq.load_batch = lambda _p: (cluster, "", questions)
            eq.main()
            return
        failures = eq.shape_report(questions, path.name)
        if failures:
            print(f"\n  SHAPE PROBLEMS ({len(failures)}):")
            for f in failures:
                print("    " + f)
            sys.exit(1)
        print("\n  batch is clean")
        return

    records, problems, seen_keys, seen_stems = [], [], {}, {}
    counts = defaultdict(Counter)
    for path in all_batches():
        cluster, kind, questions, exempt = load(path)
        problems += batch_problems(path, cluster, kind, questions, exempt)
        for q in questions:
            key = q.get("key")
            if key in seen_keys:
                problems.append(f"{key}: in {path.name} and {seen_keys[key]}")
            seen_keys[key] = path.name
            stem = re.sub(r"\W+", " ", q.get("text", "").lower()).strip()
            if stem in seen_stems:
                problems.append(f"{key}: same stem as {seen_stems[stem]}")
            seen_stems[stem] = key
            counts[cluster][kind] += 1
            if not problems:
                records.append(record(cluster, kind, q))

    if args.progress or not args.build:
        print(f"{'cluster':28s}{'scenario':>12}{'general':>12}")
        for c in CLUSTERS:
            print(f"{c:28s}{counts[c]['scenario']:>7}/{TARGETS['scenario']:<4}"
                  f"{counts[c]['general']:>7}/{TARGETS['general']:<4}")
        total = sum(sum(v.values()) for v in counts.values())
        print(f"total {total} of {len(CLUSTERS) * sum(TARGETS.values())}")

    if problems:
        print(f"\nPROBLEMS ({len(problems)}):")
        for p in problems[:60]:
            print("  " + p)
        sys.exit(1)

    if args.build:
        OUTPUT.write_text(json.dumps(records, ensure_ascii=False, indent=1) + "\n", encoding="utf-8")
        figs = {r["key"]: r["figure"] for r in records if "figure" in r}
        FIGURES.write_text(json.dumps(figs, ensure_ascii=False, indent=1, sort_keys=True) + "\n",
                           encoding="utf-8")
        print(f"wrote {len(records)} questions to {OUTPUT.relative_to(PROJECT)}, "
              f"{len(figs)} figures to {FIGURES.relative_to(PROJECT)}")


if __name__ == "__main__":
    main()
