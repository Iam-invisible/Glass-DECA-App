#!/usr/bin/env python3
"""Check every bundled roleplay and Quick Think prompt.

The compiler cannot catch stable-key collisions, missing event codes, invalid
performance indicators, bad timings, or a cluster that missed its target.
This script checks those conditions across the Swift and JSON banks together.
"""

import collections
import json
import pathlib
import re
import sys

from content_catalog import EVENTS


PROJECT_ROOT = pathlib.Path(__file__).resolve().parents[1]
DATA = PROJECT_ROOT / "LCVI DECA Study App" / "Data"
ROOT = DATA / "Roleplays"
GENERATED = DATA / "Generated"

EXPECTED_CLUSTERS = set(EVENTS)
EXPECTED_ROLEPLAYS = 600
EXPECTED_ROLEPLAYS_PER_CLUSTER = 100
EXPECTED_QUICK_THINK = 1_200
EXPECTED_QUICK_THINK_PER_CLUSTER = 200

PRINCIPLES = {"PBM", "PEN", "PFN", "PHT", "PMK"}
TEAM = {"BLTDM", "BTDM", "ETDM", "FTDM", "HTDM", "MTDM", "STDM", "TTDM"}
SELLING = {"FCE", "HTPS", "PSE"}

BANNED = (
    "not just", "additionally", "crucial", "delve", "fostering", "intricate",
    "pivotal", "showcase", "tapestry", "testament", "underscore", "vibrant",
    "serves as", "stands as", "boasts", "in order to", "it is important to note",
    "—", "“", "”",
)


def fingerprint(text):
    return " ".join(re.findall(r"[a-z0-9]+", text.casefold()))


def known_indicator_codes():
    source = (DATA / "SeedIndicators.swift").read_text(encoding="utf-8")
    return set(re.findall(r'code: "([A-Z]{2}:\d+)"', source))


def app_event_clusters():
    source = (DATA / "DECAEvents.swift").read_text(encoding="utf-8")
    pairs = re.findall(
        r'DECAEvent\(code:\s*"([A-Z0-9]+)".*?cluster:\s*\.(\w+),',
        source,
        re.S,
    )
    return dict(pairs)


def expected_format(code):
    if code in PRINCIPLES:
        return "Principles", 10, 10
    if code in TEAM:
        return "Team Decision Making", 30, 15
    if code == "PFL":
        return "Personal Financial Literacy", 10, 10
    if code in SELLING:
        return "Professional Selling", 10, 15
    return "Individual Series", 10, 10


def check_prose(label, text, problems):
    lowered = text.casefold()
    for phrase in BANNED:
        if phrase.casefold() in lowered:
            problems.append(f"{label}: banned prose pattern {phrase!r}")
    if "  " in text:
        problems.append(f"{label}: repeated space")


def read_json(path, problems):
    if not path.exists():
        problems.append(f"missing {path.relative_to(PROJECT_ROOT)}")
        return []
    try:
        value = json.loads(path.read_text(encoding="utf-8"))
    except (OSError, json.JSONDecodeError) as error:
        problems.append(f"cannot read {path.name}: {error}")
        return []
    if not isinstance(value, list):
        problems.append(f"{path.name}: root value is not an array")
        return []
    return value


def check_judge_questions(known_pis, generated_roleplays, problems):
    """Every indicator a roleplay is judged on needs a question and its cues."""
    source = (ROOT / "JudgeQuestions.swift").read_text(encoding="utf-8")
    entries = re.findall(
        r'\bj\("([A-Z]{2}:\d+)", "([^"]*)",\s*"([^"]*)",\s*\[([^\]]*)\]\)', source
    )
    general = re.findall(r'\bg\("([^"]*)",\s*"([^"]*)"\)', source)
    codes = [code for code, *_ in entries]
    for code, count in collections.Counter(codes).items():
        if count > 1:
            problems.append(f"judge questions: {code} appears {count} times")
    for code in sorted(set(codes) - known_pis):
        problems.append(f"judge questions: unknown indicator {code}")

    used = {code for item in generated_roleplays for code in item.get("performanceIndicators", [])}
    for path in ROOT.glob("SeedRoleplays+*.swift"):
        used |= set(re.findall(r'"([A-Z]{2}:\d+)"', path.read_text(encoding="utf-8")))
    for code in sorted(used - set(codes)):
        problems.append(f"judge questions: none for {code}, which a roleplay uses")

    seen = {}
    for label, text, tip in [(c, q, t) for c, q, t, _ in entries] + [("general", q, t) for q, t in general]:
        if fingerprint(text) in seen:
            problems.append(f"judge question {label}: duplicate of {seen[fingerprint(text)]}")
        seen[fingerprint(text)] = label
        if not text.endswith("?"):
            problems.append(f"judge question {label}: does not end as a question")
        if not tip.endswith("."):
            problems.append(f"judge question {label}: tip has no full stop")
        if len(text) > 95 or len(tip) > 125:
            problems.append(f"judge question {label}: too long ({len(text)}/{len(tip)})")
        check_prose(f"judge question {label}", f"{text} {tip}", problems)
    for code, _, _, raw in entries:
        cues = re.findall(r'"([^"]+)"', raw)
        if not cues:
            problems.append(f"judge questions: {code} has no cues")
        for cue in cues:
            # Speech arrives as lowercase words with no punctuation.
            if not re.fullmatch(r"[a-z0-9]+( [a-z0-9]+)*", cue):
                problems.append(f"judge questions: {code} cue {cue!r} cannot match speech")
    print(f"\njudge questions: {len(entries)} by indicator, {len(general)} for any scenario")


def main():
    problems = []
    known_pis = known_indicator_codes()
    app_events = app_event_clusters()
    for cluster, codes in EVENTS.items():
        for code in codes:
            if app_events.get(code) != cluster:
                problems.append(
                    f"event catalogue mismatch: {code} is {app_events.get(code)!r}, expected {cluster}"
                )

    roleplay_keys = {}
    roleplays_by_cluster = collections.defaultdict(list)
    roleplay_difficulty = collections.defaultdict(collections.Counter)
    pattern = re.compile(
        r'rp\("([a-z0-9-]+)",\s*"([^"]+)",\s*\.(\w+),\s*\.(\w+),\s*\.(\w+),'
    )
    for path in sorted(ROOT.glob("SeedRoleplays+*.swift")):
        source = path.read_text(encoding="utf-8")
        for key, title, cluster, event_format, difficulty in pattern.findall(source):
            if key in roleplay_keys:
                problems.append(f"duplicate roleplay key {key} ({path.name} and {roleplay_keys[key]})")
            roleplay_keys[key] = path.name
            roleplays_by_cluster[cluster].append((key, event_format, difficulty, None))
            roleplay_difficulty[cluster][difficulty] += 1

    generated_roleplays = read_json(GENERATED / "ExpandedRoleplays.json", problems)
    generated_situations = {}
    generated_titles = {}
    roleplay_events = collections.defaultdict(collections.Counter)
    for item in generated_roleplays:
        key = item.get("key", "<missing key>")
        cluster = item.get("cluster")
        code = item.get("eventCode")
        difficulty = item.get("difficulty")
        if key in roleplay_keys:
            problems.append(f"duplicate roleplay key {key} (generated and {roleplay_keys[key]})")
        roleplay_keys[key] = "ExpandedRoleplays.json"
        if cluster not in EXPECTED_CLUSTERS:
            problems.append(f"{key}: invalid cluster {cluster!r}")
            continue
        roleplays_by_cluster[cluster].append((key, item.get("format"), difficulty, code))
        roleplay_difficulty[cluster][difficulty] += 1
        if code not in EVENTS[cluster]:
            problems.append(f"{key}: event {code!r} does not belong to {cluster}")
        else:
            roleplay_events[cluster][code] += 1
        actual = (item.get("format"), item.get("prepMinutes"), item.get("presentMinutes"))
        if code and actual != expected_format(code):
            problems.append(f"{key}: format or timing {actual} does not match {code}")
        unknown = set(item.get("performanceIndicators", [])) - known_pis
        if unknown:
            problems.append(f"{key}: unknown performance indicators {sorted(unknown)}")
        for field in ("title", "situation", "userRole", "judgeRole"):
            text = item.get(field, "")
            if not text:
                problems.append(f"{key}: empty {field}")
            check_prose(key, text, problems)
        situation_fp = fingerprint(item.get("situation", ""))
        if situation_fp in generated_situations:
            problems.append(f"{key}: duplicate situation (also {generated_situations[situation_fp]})")
        generated_situations[situation_fp] = key
        title_fp = fingerprint(item.get("title", ""))
        if title_fp in generated_titles:
            problems.append(f"{key}: duplicate title (also {generated_titles[title_fp]})")
        generated_titles[title_fp] = key

    print("roleplays per cluster:")
    for cluster in sorted(EXPECTED_CLUSTERS):
        items = roleplays_by_cluster[cluster]
        formats = collections.Counter(event_format for _, event_format, _, _ in items)
        mix = roleplay_difficulty[cluster]
        print(f"  {len(items):3d}  {cluster:28s} {dict(formats)} {dict(mix)}")
        if len(items) != EXPECTED_ROLEPLAYS_PER_CLUSTER:
            problems.append(
                f"{cluster}: {len(items)} roleplays, expected {EXPECTED_ROLEPLAYS_PER_CLUSTER}"
            )
        if len(formats) < 2 and cluster != "personalFinancialLiteracy":
            problems.append(f"{cluster}: only one roleplay format")
        missing_events = set(EVENTS[cluster]) - set(roleplay_events[cluster])
        if missing_events:
            problems.append(f"{cluster}: no generated roleplay for {sorted(missing_events)}")
        for level in ("easy", "medium", "hard"):
            share = mix[level] / len(items) if items else 0
            if not 0.25 <= share <= 0.45:
                problems.append(f"{cluster}: {level} roleplay share is {share:.1%}")
    print(f"total roleplays: {len(roleplay_keys)}")
    if len(roleplay_keys) != EXPECTED_ROLEPLAYS:
        problems.append(f"whole bank: {len(roleplay_keys)} roleplays, expected {EXPECTED_ROLEPLAYS}")

    quick_ids = {}
    quick_by_cluster = collections.Counter()
    quick_source = (ROOT / "SeedQuickThink.swift").read_text(encoding="utf-8")
    for item_id, cluster in re.findall(
        r'\.init\(id:\s*"([^"]+)",\s*cluster:\s*\.(\w+)', quick_source
    ):
        if item_id in quick_ids:
            problems.append(f"duplicate Quick Think id {item_id}")
        quick_ids[item_id] = "SeedQuickThink.swift"
        quick_by_cluster[cluster] += 1
    for match in re.finditer(r'prompt:\s*"((?:[^"\\]|\\.)*)"', quick_source):
        prompt = match.group(1)
        if not prompt.rstrip().endswith((".", "?", "!")):
            problems.append(f"Quick Think prompt has no final punctuation: {prompt[:50]}")

    generated_quick = read_json(GENERATED / "ExpandedQuickThink.json", problems)
    quick_prompts = {}
    quick_events = collections.defaultdict(collections.Counter)
    for item in generated_quick:
        item_id = item.get("id", "<missing id>")
        cluster = item.get("cluster")
        prompt = item.get("prompt", "")
        if item_id in quick_ids:
            problems.append(f"duplicate Quick Think id {item_id}")
        quick_ids[item_id] = "ExpandedQuickThink.json"
        if cluster not in EXPECTED_CLUSTERS:
            problems.append(f"{item_id}: invalid cluster {cluster!r}")
            continue
        quick_by_cluster[cluster] += 1
        codes = item.get("eventCodes", [])
        if not codes:
            problems.append(f"{item_id}: generated prompt has no event code")
        for code in codes:
            if code not in EVENTS[cluster]:
                problems.append(f"{item_id}: event {code!r} does not belong to {cluster}")
            else:
                quick_events[cluster][code] += 1
        if not prompt.rstrip().endswith((".", "?", "!")):
            problems.append(f"{item_id}: prompt has no final punctuation")
        check_prose(item_id, prompt, problems)
        prompt_fp = fingerprint(prompt)
        if prompt_fp in quick_prompts:
            problems.append(f"{item_id}: duplicate prompt (also {quick_prompts[prompt_fp]})")
        quick_prompts[prompt_fp] = item_id

    print("\nQuick Think prompts per cluster:")
    for cluster in sorted(EXPECTED_CLUSTERS):
        count = quick_by_cluster[cluster]
        print(f"  {count:3d}  {cluster:28s} events={dict(quick_events[cluster])}")
        if count != EXPECTED_QUICK_THINK_PER_CLUSTER:
            problems.append(
                f"{cluster}: {count} Quick Think prompts, expected {EXPECTED_QUICK_THINK_PER_CLUSTER}"
            )
        missing_events = set(EVENTS[cluster]) - set(quick_events[cluster])
        if missing_events:
            problems.append(f"{cluster}: no generated Quick Think prompt for {sorted(missing_events)}")
    print(f"total Quick Think prompts: {len(quick_ids)}")
    if len(quick_ids) != EXPECTED_QUICK_THINK:
        problems.append(
            f"whole bank: {len(quick_ids)} Quick Think prompts, expected {EXPECTED_QUICK_THINK}"
        )

    check_judge_questions(known_pis, generated_roleplays, problems)

    if problems:
        print(f"\nPROBLEMS ({len(problems)}):")
        for problem in problems[:100]:
            print("  " + problem)
        if len(problems) > 100:
            print(f"  ... and {len(problems) - 100} more")
        sys.exit(1)
    print("\nall structural checks passed")


if __name__ == "__main__":
    main()
