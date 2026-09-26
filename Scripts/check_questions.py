#!/usr/bin/env python3
"""Structural checks on the seeded question bank.

Catches the mistakes that are easy to make at volume and invisible on a build:
a duplicate stable key (silently drops a question at seed time), a `why` array
that is not exactly four entries, a correctIndex out of range, and a rationale
list whose "Correct." line does not sit at the correct index.

It also gates the *shape* of the choices, which is a different class of bug and
was measured rather than guessed. The bank once answered B in 502 of 600
questions and put the longest choice on the right answer 85.9% of the time,
against a chance rate of 25% for both. A student could score in the eighties
without reading a question. Position is now dealt at random per presentation
(Models/ChoiceOrder.swift), so only length is left for this file to police:

  * no single question where the correct choice runs away from the field
  * no cluster where "pick the longest" beats chance by a wide margin
  * choices that are peers in length, so the eye has nothing to sort by

A distractor that is obviously a throwaway teaches nothing, and per the brief
the distractors are the teaching surface. These thresholds are the bar for
anything added to the bank.
"""
import collections
import json
import pathlib
import re
import statistics
import sys

PROJECT_ROOT = pathlib.Path(__file__).resolve().parents[1]
ROOT = PROJECT_ROOT / "LCVI DECA Study App" / "Data" / "Questions"
EXPANDED = PROJECT_ROOT / "LCVI DECA Study App" / "Data" / "Generated" / "ExpandedQuestions.json"
SCENARIO = PROJECT_ROOT / "LCVI DECA Study App" / "Data" / "Generated" / "ScenarioQuestions.json"
INDICATORS = PROJECT_ROOT / "LCVI DECA Study App" / "Data" / "SeedIndicators.swift"

EXPECTED_CLUSTERS = {
    "marketing", "finance", "hospitality", "businessManagement",
    "entrepreneurship", "personalFinancialLiteracy",
}
# The bank is moving from 15,000 (3,000 individually written plus 12,000
# template questions) to about 7,500 distinct ones (the same 3,000 plus 3,000
# scenarios and 1,500 general business questions, built by build_bank.py).
# While ExpandedQuestions.json is still in the bundle it must be whole and the
# scenario bank may be partial; once it is removed the scenario bank must be
# complete. Keep these in step with build_bank.TARGETS.
WRITTEN_PER_CLUSTER = 500
LEGACY_PER_CLUSTER = 2_000
SCENARIO_TARGETS = {"scenario": 500, "general": 250}

BANNED = (
    "not just", "additionally", "crucial", "delve", "fostering", "intricate",
    "pivotal", "showcase", "tapestry", "testament", "underscore", "vibrant",
    "serves as", "stands as", "boasts", "in order to", "it is important to note",
    "—", "“", "”",
)

STRING = re.compile(r'"(?:[^"\\]|\\.)*"')

# --- choice-shape thresholds -------------------------------------------------
# Chance is 25% for any rule based on shape alone. These allow real headroom
# above that, because some correct answers require a few more words;
# they are a ceiling on "obvious", not a demand that all four match to the byte.

MAX_LEAD = 25          # chars the correct choice may lead the longest distractor by
MAX_RANK_DEVIATION = 0.15  # how far the length-rank spread may sit from flat
MAX_MEAN_RATIO = 1.25    # mean correct length / mean distractor length, per cluster

# Gate the correct answer's length rank across all four positions. The target
# is a useful balance, not equal byte counts; fixed terminology can vary.

# All six clusters clear the bar, so the thresholds now fail the run. Anything
# added to the bank has to hold the same line.
ENFORCE_SHAPE = True


def split_top_level(body):
    """Split a Swift array literal body into top-level string entries."""
    return STRING.findall(body)


def unquote(s):
    return s[1:-1].replace('\\"', '"').replace('\\\\', '\\')


def fingerprint(text):
    return " ".join(re.findall(r"[a-z0-9]+", text.casefold()))


def known_indicator_codes():
    return set(re.findall(r'code: "([A-Z]{2}:\d+)"', INDICATORS.read_text(encoding="utf-8")))


def check_prose(label, text, problems):
    lowered = text.casefold()
    for phrase in BANNED:
        if phrase.casefold() in lowered:
            problems.append(f"{label}: banned prose pattern {phrase!r}")
    if "  " in text:
        problems.append(f"{label}: repeated space")

def main():
    total, keys, problems = 0, {}, []
    per_file = {}
    per_cluster = collections.Counter()
    difficulty = collections.defaultdict(collections.Counter)
    shapes = collections.defaultdict(list)
    stems = {}
    known_pis = known_indicator_codes()

    for path in sorted(ROOT.glob("*.swift")):
        src = path.read_text(encoding="utf-8")
        name = path.name
        blocks = re.split(r'\n        q\("', src)[1:]
        per_file[name] = len(blocks)
        for b in blocks:
            total += 1
            key = b[:b.index('"')]
            if key in keys:
                problems.append(f"{name}: duplicate key {key} (also in {keys[key]})")
            keys[key] = name

            cm = re.match(r'[^\"]+",\s*\.(\w+),\s*\.(\w+),', b)
            if not cm:
                problems.append(f"{name}/{key}: cannot read cluster and difficulty")
                continue
            cluster, diff = cm.groups()
            per_cluster[cluster] += 1
            difficulty[cluster][diff] += 1

            m = re.search(r'correct:\s*(\d+)', b)
            if not m:
                problems.append(f"{name}/{key}: no correct index")
                continue
            correct = int(m.group(1))
            if not 0 <= correct <= 3:
                problems.append(f"{name}/{key}: correct index {correct} out of range")

            wm = re.search(r'why: \[(.*?)\],\n\s+tags:', b, re.S)
            if not wm:
                problems.append(f"{name}/{key}: missing why array")
                continue
            entries = split_top_level(wm.group(1))
            if len(entries) != 4:
                problems.append(f"{name}/{key}: why has {len(entries)} entries, expected 4")
                continue
            # The rationale for the correct choice should announce itself.
            marked = [i for i, e in enumerate(entries) if e.startswith('"Correct.')]
            if marked != [correct]:
                problems.append(
                    f"{name}/{key}: 'Correct.' at {marked}, correctIndex is {correct}")

            # The four choices sit between the question text and `correct:`.
            head = split_top_level('q("' + b[:b.index('correct:')])
            if len(head) >= 6:
                question_text = unquote(head[1])
                choice_texts = [unquote(s) for s in head[2:6]]
                shapes[cluster].append((key, [len(s) for s in choice_texts], correct))
                fp = fingerprint(question_text)
                if fp in stems:
                    problems.append(
                        f"{name}/{key}: duplicate stem (also {stems[fp]})"
                    )
                stems[fp] = f"{name}/{key}"
                if len(set(choice_texts)) != 4:
                    problems.append(f"{name}/{key}: choices are not unique")

    sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
    import figures

    legacy_present = EXPANDED.exists()
    kind_counts = collections.defaultdict(collections.Counter)
    for source_path in (EXPANDED, SCENARIO):
        if not source_path.exists():
            continue
        try:
            items = json.loads(source_path.read_text(encoding="utf-8"))
        except (OSError, json.JSONDecodeError) as error:
            problems.append(f"cannot read {source_path.name}: {error}")
            continue
        per_file[source_path.name] = len(items)
        for item in items:
            total += 1
            key = item.get("key", "<missing key>")
            source = source_path.name
            if key in keys:
                problems.append(f"{source}: duplicate key {key} (also in {keys[key]})")
            keys[key] = source

            cluster = item.get("cluster")
            diff = item.get("difficulty")
            if cluster not in EXPECTED_CLUSTERS:
                problems.append(f"{source}/{key}: invalid cluster {cluster!r}")
                continue
            per_cluster[cluster] += 1
            difficulty[cluster][diff] += 1
            if source_path == SCENARIO:
                kind = item.get("kind")
                if kind not in SCENARIO_TARGETS:
                    problems.append(f"{source}/{key}: kind {kind!r} is not one of {sorted(SCENARIO_TARGETS)}")
                kind_counts[cluster][kind] += 1
                if "figure" in item:
                    problems.extend(f"{source}/{p}" for p in figures.figure_problems(key, item["figure"]))

            choices = item.get("choices", [])
            rationales = item.get("choiceRationales", [])
            correct = item.get("correctIndex", -1)
            if len(choices) != 4 or len(set(choices)) != 4:
                problems.append(f"{source}/{key}: choices are not four unique entries")
                continue
            if correct not in range(4):
                problems.append(f"{source}/{key}: correct index {correct!r} out of range")
                continue
            if len(rationales) != 4:
                problems.append(f"{source}/{key}: rationale count is {len(rationales)}, expected 4")
            else:
                marked = [i for i, value in enumerate(rationales) if value.startswith("Correct.")]
                if marked != [correct]:
                    problems.append(
                        f"{source}/{key}: 'Correct.' at {marked}, correctIndex is {correct}"
                    )
            unknown = set(item.get("performanceIndicators", [])) - known_pis
            if unknown:
                problems.append(f"{source}/{key}: unknown indicators {sorted(unknown)}")
            text = item.get("text", "")
            for field in (text, item.get("explanation", ""), *rationales):
                check_prose(f"{source}/{key}", field, problems)
            fp = fingerprint(text)
            if not fp:
                problems.append(f"{source}/{key}: empty stem")
            elif fp in stems:
                problems.append(f"{source}/{key}: duplicate stem (also {stems[fp]})")
            stems[fp] = f"{source}/{key}"
            shapes[cluster].append((key, [len(value) for value in choices], correct))

    # What each cluster should hold, given where the migration stands.
    expected_per_cluster = {}
    for cluster in EXPECTED_CLUSTERS:
        built = sum(kind_counts[cluster].values())
        for kind, target in SCENARIO_TARGETS.items():
            have = kind_counts[cluster][kind]
            if have > target:
                problems.append(f"{cluster}: {have} {kind} questions, the plan is {target}")
            elif not legacy_present and have != target:
                problems.append(f"{cluster}: {have} {kind} questions; with the template bank "
                                f"removed the scenario bank must be complete ({target})")
        expected_per_cluster[cluster] = (WRITTEN_PER_CLUSTER
                                         + (LEGACY_PER_CLUSTER if legacy_present else 0)
                                         + built)
    expected_total = sum(expected_per_cluster.values())

    print("questions per file:")
    for k, v in per_file.items():
        print(f"  {v:4d}  {k}")
    print(f"total: {total}")
    print(f"unique keys: {len(keys)}")

    print("\nquestions per cluster:")
    for cluster in sorted(EXPECTED_CLUSTERS):
        count = per_cluster[cluster]
        mix = difficulty[cluster]
        print(f"  {count:5d}  {cluster:28s} {dict(mix)}")
        if count != expected_per_cluster[cluster]:
            problems.append(f"{cluster}: {count} questions, expected {expected_per_cluster[cluster]}")
        if sum(mix.values()):
            for level in ("easy", "medium", "hard"):
                share = mix[level] / sum(mix.values())
                if not 0.25 <= share <= 0.45:
                    problems.append(f"{cluster}: {level} share is {share:.1%}, expected 25–45%")
    if total != expected_total:
        problems.append(f"whole bank: {total} questions, expected {expected_total}")
    print(f"\nscenario bank: " + ", ".join(
        f"{c} {kind_counts[c]['scenario']}+{kind_counts[c]['general']}" for c in sorted(EXPECTED_CLUSTERS))
        + ("" if not legacy_present else "  (template bank still present)"))

    shape_problems = report_shape(shapes)

    if problems:
        print(f"\nPROBLEMS ({len(problems)}):")
        for p in problems:
            print("  " + p)
        sys.exit(1)
    if shape_problems and ENFORCE_SHAPE:
        print(f"\nSHAPE PROBLEMS ({len(shape_problems)}):")
        for p in shape_problems[:40]:
            print("  " + p)
        if len(shape_problems) > 40:
            print(f"  ... and {len(shape_problems) - 40} more")
        sys.exit(1)
    print("\nall structural checks passed")


def rank_spread(rows):
    """Share of questions where the correct answer is the Nth longest choice.

    Returns four figures, longest first. A tie splits its credit across the
    ranks it spans, so four equal-length choices contribute 25% to each rank
    rather than pretending to an order the student cannot see. Flat is 25%
    across the board; each figure is also the expected score of the strategy
    "always pick the Nth longest".
    """
    if not rows:
        return [0.0] * 4
    spread = [0.0] * 4
    for _, lens, correct in rows:
        longer = sum(1 for L in lens if L > lens[correct])
        tied = sum(1 for L in lens if L == lens[correct])
        for rank in range(longer, longer + tied):
            spread[rank] += 1.0 / tied
    return [s / len(rows) for s in spread]


def worst_deviation(spread):
    """How far the most lopsided rank sits from an even 25%."""
    return max(abs(s - 0.25) for s in spread)


def report_shape(shapes):
    """Prints the choice-shape report and returns the list of violations."""
    problems = []
    print("\nchoice shape — can a student score without reading the question?")
    print("  share of questions where the correct answer is the Nth longest choice")
    print(f"  {'cluster':<18} {'longest':>8} {'2nd':>7} {'3rd':>7} {'shortest':>9}"
          f" {'off flat':>9} {'ratio':>7} {'lead':>6}")

    all_rows = [r for rows in shapes.values() for r in rows]
    for name, rows in sorted(shapes.items()):
        if not rows:
            continue
        cluster = name

        spread = rank_spread(rows)
        deviation = worst_deviation(spread)

        cor = [lens[correct] for _, lens, correct in rows]
        wrong = [L for _, lens, correct in rows
                 for i, L in enumerate(lens) if i != correct]
        ratio = statistics.mean(cor) / statistics.mean(wrong) if wrong else 0.0

        leads = [(lens[correct] - max(L for i, L in enumerate(lens) if i != correct), key)
                 for key, lens, correct in rows]
        worst, worst_key = max(leads)

        flag = ""
        if deviation > MAX_RANK_DEVIATION:
            flag += " !spread"
            worst_rank = max(range(4), key=lambda r: abs(spread[r] - 0.25))
            label = ["longest", "2nd longest", "3rd longest", "shortest"][worst_rank]
            problems.append(f"{cluster}: correct answer is the {label} choice "
                            f"{spread[worst_rank]:.1%} of the time, should be near 25%")
        if ratio > MAX_MEAN_RATIO:
            flag += " !ratio"
            problems.append(f"{cluster}: correct choice averages {ratio:.2f}x the "
                            f"distractors, limit {MAX_MEAN_RATIO:.2f}x")
        print(f"  {cluster:<18} " + " ".join(f"{s:7.1%}" for s in spread)
              + f" {deviation:8.1%} {ratio:6.2f}x {worst:+5d}{flag}")

        for lead, key in leads:
            if lead > MAX_LEAD:
                problems.append(f"{cluster}/{key}: correct choice leads the field by "
                                f"{lead} chars, limit {MAX_LEAD}")

    if all_rows:
        over = sum(1 for _, lens, correct in all_rows
                   if lens[correct] - max(L for i, L in enumerate(lens) if i != correct) > MAX_LEAD)
        spread = rank_spread(all_rows)
        print(f"\n  whole bank: " + "  ".join(
            f"{label} {s:.1%}" for label, s in
            zip(["longest", "2nd", "3rd", "shortest"], spread)) + "   (flat = 25.0%)")
        print(f"  questions leading by more than {MAX_LEAD} chars: {over}")
        if not ENFORCE_SHAPE:
            print("  (reporting only — ENFORCE_SHAPE is off while the bank is "
                  "brought up to standard)")
    return problems

if __name__ == "__main__":
    main()
