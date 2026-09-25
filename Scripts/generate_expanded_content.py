#!/usr/bin/env python3
"""Build the large practice banks from the reviewed source catalogues.

The output is deterministic. Run this script after editing content_catalog.py,
then run check_questions.py and check_roleplays.py before building the app.
"""

from __future__ import annotations

import collections
import json
import pathlib
import re

from content_catalog import CLUSTER_CONTEXTS, EVENTS, QUESTION_FAMILIES, ROLEPLAY_CHALLENGES


ROOT = pathlib.Path(__file__).resolve().parents[1]
DATA = ROOT / "LCVI DECA Study App" / "Data"
ROLEPLAY_DIR = DATA / "Roleplays"
OUTPUT = DATA / "Generated"

CLUSTERS = tuple(QUESTION_FAMILIES)
SLUGS = {
    "marketing": "mkt",
    "finance": "fin",
    "hospitality": "ht",
    "businessManagement": "bm",
    "entrepreneurship": "ent",
    "personalFinancialLiteracy": "pf",
}

LABEL_FRAMES = [
    ("easy", "Which term means {cue}?"),
    ("easy", "Which {topic} term matches this description: {cue}?"),
    ("easy", "A class note defines one concept as {cue}. Which concept is it?"),
    ("easy", "Which concept should be written beside the phrase '{cue}'?"),
    ("medium", "A report for {context} describes {cue}. Which concept applies?"),
    ("medium", "A manager advising {context} needs to classify a case involving {cue}. Which label fits?"),
    ("medium", "The main fact in a decision for {context} is {cue}. Which term is most accurate?"),
    ("medium", "A briefing for {context} refers to {cue}. What concept is being used?"),
    ("medium", "An analyst reviewing {context} records {cue}. Which {topic} concept does this show?"),
    ("hard", "A report for {context} includes several details. The deciding fact is {cue}. Which label is most precise?"),
    ("hard", "The budget and deadline for {context} are fixed. The issue to classify is {cue}. Which concept applies most directly?"),
    ("hard", "A manager advising {context} must separate related ideas. The facts show {cue}. Which term distinguishes this case?"),
    ("hard", "A review for {context} rules out the broader labels and keeps the fact that matters: {cue}. Which concept remains?"),
]

EXAMPLE_FRAMES = [
    ("easy", "Which example best shows {label} in a question about {topic}?"),
    ("easy", "Which {topic} description is an example of {label}?"),
    ("easy", "A student needs one accurate example of {label} for a question about {topic}. Which should be used?"),
    ("easy", "For {topic}, which situation should be filed under {label}?"),
    ("medium", "A manager advising {context} wants to recognize {label}. Which description should the manager look for?"),
    ("medium", "Which note about {context} gives the clearest evidence of {label}?"),
    ("medium", "The team advising {context} is sorting cases by {topic}. Which case belongs under {label}?"),
    ("medium", "Which observation about {context} would correctly be labelled {label}?"),
    ("hard", "The advisers for {context} have four closely related observations. Which one meets the exact meaning of {label}?"),
    ("hard", "A report for {context} must support the label {label}. Which fact provides the strongest support?"),
    ("hard", "Which case involving {context} fits {label} without relying on an unstated assumption?"),
    ("hard", "An analyst reviewing {context} must distinguish {label} from nearby concepts. Which description passes that test?"),
]

EVENT_FORMATS = {
    "PMK": ("Principles", 10, 10), "PBM": ("Principles", 10, 10),
    "PEN": ("Principles", 10, 10), "PFN": ("Principles", 10, 10),
    "PHT": ("Principles", 10, 10),
    "ACT": ("Individual Series", 10, 10), "AAM": ("Individual Series", 10, 10),
    "ASM": ("Individual Series", 10, 10), "BFS": ("Individual Series", 10, 10),
    "BSM": ("Individual Series", 10, 10), "ENT": ("Individual Series", 10, 10),
    "FMS": ("Individual Series", 10, 10), "HLM": ("Individual Series", 10, 10),
    "HRM": ("Individual Series", 10, 10), "MCS": ("Individual Series", 10, 10),
    "RFSM": ("Individual Series", 10, 10), "RMS": ("Individual Series", 10, 10),
    "SEM": ("Individual Series", 10, 10),
    "BLTDM": ("Team Decision Making", 30, 15),
    "BTDM": ("Team Decision Making", 30, 15),
    "ETDM": ("Team Decision Making", 30, 15),
    "FTDM": ("Team Decision Making", 30, 15),
    "HTDM": ("Team Decision Making", 30, 15),
    "MTDM": ("Team Decision Making", 30, 15),
    "STDM": ("Team Decision Making", 30, 15),
    "TTDM": ("Team Decision Making", 30, 15),
    "PFL": ("Personal Financial Literacy", 10, 10),
    "PSE": ("Professional Selling", 10, 15),
    "FCE": ("Professional Selling", 10, 15),
    "HTPS": ("Professional Selling", 10, 15),
}

ROLE_NAMES = {
    "marketing": "marketing specialist",
    "finance": "financial analyst",
    "hospitality": "guest-experience manager",
    "businessManagement": "operations adviser",
    "entrepreneurship": "small-business adviser",
    "personalFinancialLiteracy": "financial coach",
}

TEAM_ROLE_NAMES = {
    "marketing": "two-person marketing team",
    "finance": "two-person finance team",
    "hospitality": "two-person hospitality team",
    "businessManagement": "two-person management team",
    "entrepreneurship": "two-person venture team",
    "personalFinancialLiteracy": "financial coach",
}

PRINCIPLES_ROLE_NAMES = {
    "marketing": "junior marketing associate",
    "finance": "junior finance associate",
    "hospitality": "junior hospitality associate",
    "businessManagement": "junior management associate",
    "entrepreneurship": "junior business associate",
    "personalFinancialLiteracy": "financial coach",
}

SELLING_ROLE_NAMES = {
    "marketing": "sales representative",
    "finance": "financial consultant",
    "hospitality": "hospitality sales representative",
}

# Topic-to-event routing keeps each prompt inside the work its event practises.
# A topic may serve several events, so later variants rotate through that list.
CHALLENGE_EVENT_CODES = {
    "marketing": [
        ["RMS", "FMS", "AAM", "ASM", "BSM"],
        ["RMS", "FMS", "AAM", "ASM", "BTDM"],
        ["MCS", "SEM", "PSE", "STDM"],
        ["PMK", "MCS", "MTDM"],
        ["BTDM", "MTDM", "RMS"],
        ["MCS", "BSM", "MTDM"],
        ["MCS", "MTDM", "PMK"],
        ["RMS", "FMS", "AAM", "ASM", "BSM", "SEM"],
        ["PMK", "MCS", "PSE"],
        ["MCS", "PSE", "PMK"],
        ["RMS", "BTDM", "FMS", "AAM"],
        ["PSE", "BSM", "ASM", "FMS"],
        ["MTDM", "PMK", "BSM"],
        ["FMS", "RMS", "AAM", "BTDM"],
        ["SEM", "STDM", "MCS"],
        ["SEM", "MCS", "STDM"],
        ["MTDM", "MCS", "BSM"],
        ["RMS", "BTDM", "FMS", "AAM"],
        ["MCS", "BSM", "PSE"],
        ["RMS", "FMS", "AAM", "ASM", "BSM"],
    ],
    "finance": [
        ["BFS", "FTDM", "PFN"], ["ACT", "BFS", "FTDM"],
        ["BFS", "FCE", "PFN"], ["ACT", "FTDM"],
        ["ACT", "BFS", "FTDM"], ["BFS", "FCE", "FTDM"],
        ["BFS", "ACT", "FTDM"], ["BFS", "PFN", "FCE"],
        ["BFS", "FTDM", "FCE"], ["ACT", "BFS", "FTDM"],
        ["ACT"], ["BFS", "FCE", "FTDM"],
        ["BFS", "PFN", "FTDM"], ["ACT"],
        ["ACT", "BFS"], ["BFS", "FCE", "PFN"],
        ["BFS", "FCE", "FTDM"], ["BFS", "FCE", "FTDM"],
        ["FCE", "BFS", "PFN"], ["ACT", "BFS", "FTDM"],
    ],
    "hospitality": [
        ["HLM", "HTDM", "PHT"], ["HLM", "HTPS", "HTDM"],
        ["HLM", "HTDM"], ["RFSM", "HTDM", "PHT"],
        ["RFSM", "PHT"], ["TTDM", "HTPS", "HTDM"],
        ["HTDM", "HTPS"], ["HLM", "HTDM"],
        ["RFSM", "HTDM"], ["PHT", "HLM", "HTDM"],
        ["HLM", "HTDM"], ["RFSM", "HTDM"],
        ["TTDM", "PHT"], ["HLM", "HTPS"],
        ["HLM", "HTPS", "PHT"], ["HLM", "HTDM"],
        ["HLM", "HTDM"], ["TTDM", "HTPS", "PHT"],
        ["HLM", "HTDM"], ["HLM", "RFSM", "HTDM"],
    ],
    "businessManagement": [
        ["PBM", "HRM"], ["HRM"], ["HRM", "PBM"], ["BLTDM", "PBM"],
        ["BLTDM", "PBM"], ["PBM", "HRM"], ["BLTDM"], ["HRM", "PBM"],
        ["PBM", "HRM"], ["HRM"], ["HRM"], ["BLTDM", "HRM"],
        ["BLTDM", "HRM"], ["PBM", "HRM"], ["PBM", "HRM"],
        ["PBM", "BLTDM"], ["BLTDM", "PBM"], ["HRM", "PBM"],
        ["BLTDM", "PBM"], ["PBM", "HRM"],
    ],
    "entrepreneurship": [
        ["PEN", "ENT", "ETDM"], ["PEN", "ENT", "ETDM"],
        ["ENT", "ETDM", "PEN"], ["ENT", "ETDM"], ["PEN", "ENT", "ETDM"],
        ["PEN", "ENT", "ETDM"], ["ENT", "ETDM"], ["ENT", "PEN"],
        ["ENT", "ETDM"], ["ENT", "ETDM"], ["ENT", "ETDM"],
        ["ENT", "ETDM", "PEN"], ["ENT", "ETDM"], ["ENT", "ETDM"],
        ["ENT", "ETDM"], ["ENT", "ETDM"], ["ENT", "ETDM"],
        ["PEN", "ENT", "ETDM"], ["ENT", "ETDM"], ["ENT", "ETDM"],
    ],
    "personalFinancialLiteracy": [["PFL"] for _ in range(20)],
}

HOSPITALITY_CONTEXT_GROUPS = {
    "lodging": [
        "a downtown hotel", "a lakeside resort", "an airport hotel", "a ski lodge",
        "a conference hotel", "a bed-and-breakfast", "a wellness retreat",
        "a university residence", "a coastal inn", "a city hostel",
    ],
    "food": [
        "a quick-service restaurant", "a full-service restaurant", "a catering company",
        "a museum cafe", "a food truck group", "a banquet hall", "a resort restaurant",
        "a hotel kitchen", "a campus dining hall", "a neighbourhood bakery",
    ],
    "event": [
        "a convention centre", "a music festival", "a catering company",
        "a conference hotel", "a banquet hall", "a sports venue", "a theme park",
        "a trade-show producer", "a community arts centre", "a wedding venue",
    ],
    "tourism": [
        "a travel agency", "a tour operator", "a city tourism office",
        "a heritage attraction", "a cruise excursion", "a theme park", "a campground",
        "a rail-tour company", "a regional tourism board", "an adventure tour company",
    ],
    "broad": [
        "a downtown hotel", "a lakeside resort", "a convention centre",
        "a full-service restaurant", "a travel agency", "a tour operator",
        "a theme park", "a banquet hall", "a conference hotel", "a wellness retreat",
    ],
}

HOSPITALITY_TOPIC_GROUPS = [
    "lodging", "lodging", "lodging", "food", "broad", "lodging", "event", "broad",
    "food", "broad", "lodging", "food", "tourism", "lodging", "lodging", "event",
    "lodging", "tourism", "lodging", "broad",
]

# The same idea for the question families, one per QUESTION_FAMILIES["hospitality"]
# entry in order, so a room metric is never set at a food truck or a menu at a
# travel agency.
HOSPITALITY_QUESTION_GROUPS = [
    "tourism", "lodging", "lodging", "broad", "food", "tourism", "event", "broad",
    "lodging", "food", "food", "broad", "lodging", "broad", "food", "broad",
    "lodging", "broad", "lodging", "tourism",
]

# Settings a family's concepts cannot apply to: a non-profit or public body has
# no shareholders, and a credit union report about what a credit union is reads
# as a riddle.
QUESTION_CONTEXT_EXCLUSIONS = {
    "corporate governance": {
        "a non-profit agency", "a school board office", "a municipal department",
        "a public accounting office", "a sports organization",
    },
    "financial institution service": {"a credit union"},
}

# Generated topics become tags. Where the hand-written bank already has a tag
# for the same idea, use its spelling so the topic list does not split in two.
TAG_SPELLING = {
    "market segmentation": "segmentation",
    "packaging function": "packaging",
    "financial ratios": "ratios",
    "financial institution service": "financial institutions",
    "break-even analysis": "break-even",
    "internal control": "internal controls",
    "food safety hazard": "food safety",
    "lodging metric": "lodging metrics",
    "emergency procedure": "emergency procedures",
    "management function": "management functions",
    "performance measure": "KPIs",
    "revenue model": "revenue models",
    "registered account": "registered accounts",
    "payroll deduction": "payroll deductions",
    "payment method": "payment methods",
}

PERSONAL_CONTEXT_GROUPS = {
    "budget": [
        "a first-year college student", "a new full-time employee", "a part-time retail worker",
        "a recent graduate", "a freelance designer", "a co-op student",
        "a worker with irregular shifts", "a young couple", "a recent immigrant",
        "a worker starting a side business",
    ],
    "credit": [
        "a new credit-card holder", "a recent graduate", "a young renter",
        "a new full-time employee", "a part-time retail worker", "a co-op student",
        "a worker changing jobs", "a recent immigrant", "a freelance designer",
        "a person rebuilding their credit",
    ],
    "investing": [
        "a first-time investor", "a recent graduate", "a new full-time employee",
        "a self-employed tutor", "a young couple", "a person rebuilding savings",
        "a worker changing jobs", "a recent immigrant", "a freelance designer",
        "a person saving for a long-term goal",
    ],
    "education": [
        "a first-year college student", "a co-op student", "a student living away from home",
        "a student athlete", "a student planning a gap year", "a recent high-school graduate",
        "a part-time student", "an apprentice", "a mature student", "a graduate student",
    ],
    "employment": [
        "a new full-time employee", "a part-time retail worker", "a recent graduate",
        "a freelance designer", "a co-op student", "a worker with irregular shifts",
        "a summer employee", "a self-employed tutor", "a worker changing jobs",
        "a worker starting a side business",
    ],
    "housing": [
        "a young renter", "a first-time home buyer", "a young couple",
        "a renter moving cities", "a new parent", "a recent graduate planning a move",
        "a worker relocating for a job", "a family comparing homes", "a condo buyer",
        "a renter building a down payment",
    ],
    "insurance": [
        "a young renter", "a freelance designer", "a new parent", "a young couple",
        "a self-employed tutor", "a worker supporting a family member",
        "a renter with expensive equipment", "a new full-time employee",
        "a person reviewing workplace benefits", "a household reviewing its coverage",
    ],
    "estate": [
        "a new parent", "a young couple with dependants", "a self-employed parent",
        "a person supporting a family member", "a homeowner with dependants",
        "a business owner with a family", "a person after a major life change",
        "a household reviewing beneficiaries", "a newly married client",
        "a separated client updating documents",
    ],
    "vehicle": [
        "a first-time car buyer", "a student buying a used car", "a worker with a long commute",
        "a young renter who needs a vehicle", "a recent graduate comparing cars",
        "a family adding a second vehicle", "a buyer comparing a lease with a loan",
        "a driver replacing an older car", "a worker moving outside transit service",
        "a buyer setting a vehicle budget",
    ],
    "consumer": [
        "a new credit-card holder", "a first-time online shopper", "a recent graduate",
        "a young renter", "a part-time retail worker", "a co-op student",
        "a freelance designer", "a person making a large purchase", "a young couple",
        "a consumer disputing a charge",
    ],
}

PERSONAL_TOPIC_GROUPS = [
    "budget", "credit", "investing", "budget", "employment", "insurance", "credit",
    "education", "investing", "employment", "housing", "housing", "credit", "consumer",
    "estate", "vehicle", "consumer", "investing", "consumer", "budget",
]

JUDGE_ROLES = {
    "marketing": "business owner",
    "finance": "finance director",
    "hospitality": "general manager",
    "businessManagement": "senior manager",
    "entrepreneurship": "founder",
    "personalFinancialLiteracy": "client",
}

BANNED = (
    "not just", "additionally", "crucial", "delve", "fostering", "intricate",
    "pivotal", "showcase", "tapestry", "testament", "underscore", "vibrant",
    "serves as", "stands as", "boasts", "in order to", "it is important to note",
    "—", "“", "”",
)


def upper_first(text: str) -> str:
    return text[:1].upper() + text[1:]


def challenge_context(cluster: str,
                      topic_index: int,
                      occurrence: int,
                      fallback_contexts: list[str],
                      fallback_index: int) -> str:
    if cluster == "hospitality":
        group = HOSPITALITY_TOPIC_GROUPS[topic_index]
        choices = HOSPITALITY_CONTEXT_GROUPS[group]
        return choices[occurrence % len(choices)]
    if cluster == "personalFinancialLiteracy":
        group = PERSONAL_TOPIC_GROUPS[topic_index]
        choices = PERSONAL_CONTEXT_GROUPS[group]
        return choices[occurrence % len(choices)]
    return fallback_contexts[fallback_index]


def rotate_indices(shift: int) -> list[int]:
    return [(i + shift) % 4 for i in range(4)]


def make_questions() -> list[dict]:
    records = []
    frames = [("label", *item) for item in LABEL_FRAMES]
    frames += [("example", *item) for item in EXAMPLE_FRAMES]
    assert len(frames) == 25

    for cluster in CLUSTERS:
        families = QUESTION_FAMILIES[cluster]
        contexts = CLUSTER_CONTEXTS[cluster]
        assert len(families) == 20, (cluster, len(families))
        assert len(contexts) == 25, (cluster, len(contexts))
        assert len(HOSPITALITY_QUESTION_GROUPS) == len(QUESTION_FAMILIES["hospitality"])
        for family_index, item in enumerate(families):
            concepts = item["concepts"]
            if cluster == "hospitality":
                pool = HOSPITALITY_CONTEXT_GROUPS[HOSPITALITY_QUESTION_GROUPS[family_index]]
            else:
                excluded = QUESTION_CONTEXT_EXCLUSIONS.get(item["topic"], set())
                pool = [c for c in contexts if c not in excluded]
            for concept_index, (label, cue) in enumerate(concepts):
                for frame_index, (mode, difficulty, template) in enumerate(frames):
                    slot = family_index * 7 + concept_index * 5 + frame_index
                    context = pool[slot % len(pool)]
                    order = rotate_indices((family_index + frame_index) % 4)
                    correct_index = order.index(concept_index)
                    if mode == "label":
                        choices = [concepts[i][0] for i in order]
                        text = template.format(cue=cue, topic=item["topic"], context=context,
                                               label=label)
                        rationales = []
                        for original_index in order:
                            other_label, other_cue = concepts[original_index]
                            if original_index == concept_index:
                                rationales.append(f"Correct. {other_label} means {other_cue}.")
                            else:
                                rationales.append(
                                    f"{other_label} means {other_cue}. The stem describes {label}."
                                )
                    else:
                        choices = [upper_first(concepts[i][1]) for i in order]
                        text = template.format(cue=cue, topic=item["topic"], context=context,
                                               label=label)
                        rationales = []
                        for original_index in order:
                            other_label, _ = concepts[original_index]
                            if original_index == concept_index:
                                rationales.append(f"Correct. This is {label}.")
                            else:
                                rationales.append(f"This describes {other_label}, not {label}.")

                    key = (f"expanded-{SLUGS[cluster]}-{family_index + 1:02d}-"
                           f"{concept_index + 1}-{frame_index + 1:02d}")
                    records.append({
                        "key": key,
                        "cluster": cluster,
                        "difficulty": difficulty,
                        "text": text,
                        "choices": choices,
                        "correctIndex": correct_index,
                        "explanation": f"{label} means {cue}.",
                        "choiceRationales": rationales,
                        "tags": [TAG_SPELLING.get(item["topic"], item["topic"])],
                        "performanceIndicators": [item["pi"]],
                    })
    return records


def parse_existing_roleplays():
    counts = collections.Counter()
    difficulties = collections.defaultdict(collections.Counter)
    keys = set()
    pattern = re.compile(
        r'rp\("([a-z0-9-]+)",\s*"[^"]+",\s*\.(\w+),\s*\.(\w+),\s*\.(\w+),'
    )
    for path in ROLEPLAY_DIR.glob("SeedRoleplays+*.swift"):
        source = path.read_text(encoding="utf-8")
        for key, cluster, _format, difficulty in pattern.findall(source):
            keys.add(key)
            counts[cluster] += 1
            difficulties[cluster][difficulty] += 1
    return keys, counts, difficulties


def difficulty_slots(existing: collections.Counter, total: int = 100) -> list[str]:
    targets = {"easy": 33, "medium": 34, "hard": 33}
    slots = []
    for difficulty in ("easy", "medium", "hard"):
        slots.extend([difficulty] * max(0, targets[difficulty] - existing[difficulty]))
    expected = total - sum(existing.values())
    if len(slots) < expected:
        slots.extend(["medium"] * (expected - len(slots)))
    assert len(slots) == expected, (existing, len(slots), expected)
    # Spread the levels through the bank rather than placing them in blocks.
    spread = []
    queues = {name: slots.count(name) for name in ("easy", "medium", "hard")}
    while len(spread) < expected:
        for name in ("medium", "easy", "hard"):
            if queues[name]:
                spread.append(name)
                queues[name] -= 1
    return spread


def make_roleplays() -> list[dict]:
    _keys, existing_counts, existing_difficulties = parse_existing_roleplays()
    records = []
    for cluster in CLUSTERS:
        needed = 100 - existing_counts[cluster]
        difficulties = difficulty_slots(existing_difficulties[cluster])
        contexts = CLUSTER_CONTEXTS[cluster]
        challenges = ROLEPLAY_CHALLENGES[cluster]
        assert len(challenges) == 20
        for index in range(needed):
            topic_index = index % len(challenges)
            occurrence = index // len(challenges)
            context_index = (index * 7 + occurrence) % len(contexts)
            title, issue, task, pis = challenges[topic_index]
            context = challenge_context(cluster, topic_index, occurrence,
                                        contexts, context_index)
            event_codes = CHALLENGE_EVENT_CODES[cluster][topic_index]
            event_code = event_codes[occurrence % len(event_codes)]
            event_format, prep, present = EVENT_FORMATS[event_code]
            if event_format == "Team Decision Making":
                user_role = TEAM_ROLE_NAMES[cluster]
            elif event_format == "Principles":
                user_role = PRINCIPLES_ROLE_NAMES[cluster]
            elif event_format == "Professional Selling":
                user_role = SELLING_ROLE_NAMES[cluster]
            else:
                user_role = ROLE_NAMES[cluster]
            judge_role = JUDGE_ROLES[cluster]
            if cluster == "personalFinancialLiteracy":
                situation = (
                    f"You are a {user_role} meeting with {context}. {upper_first(issue)}. "
                    f"The {judge_role} wants a clear plan. {upper_first(task)}."
                )
            else:
                situation = (
                    f"You are the {user_role} working with {context}. {upper_first(issue)}. "
                    f"The {judge_role} wants a recommendation before the next planning meeting. "
                    f"{upper_first(task)}."
                )
            title_connector = "for" if cluster == "personalFinancialLiteracy" else "at"
            records.append({
                "key": f"expanded-rp-{SLUGS[cluster]}-{index + 1:03d}",
                "title": f"{title} {title_connector} {context}",
                "cluster": cluster,
                "eventCode": event_code,
                "format": event_format,
                "difficulty": difficulties[index],
                "situation": situation,
                "userRole": user_role,
                "judgeRole": judge_role,
                "performanceIndicators": pis,
                "prepMinutes": prep,
                "presentMinutes": present,
            })
    return records


def parse_existing_quick_think():
    source = (ROLEPLAY_DIR / "SeedQuickThink.swift").read_text(encoding="utf-8")
    pattern = re.compile(r'\.init\(id:\s*"([^"]+)",\s*cluster:\s*\.(\w+)')
    ids = set()
    counts = collections.Counter()
    for item_id, cluster in pattern.findall(source):
        ids.add(item_id)
        counts[cluster] += 1
    return ids, counts


def make_quick_think() -> list[dict]:
    _ids, existing_counts = parse_existing_quick_think()
    records = []
    for cluster in CLUSTERS:
        needed = 200 - existing_counts[cluster]
        contexts = CLUSTER_CONTEXTS[cluster]
        challenges = ROLEPLAY_CHALLENGES[cluster]
        for index in range(needed):
            topic_index = index % len(challenges)
            occurrence = index // len(challenges)
            context_index = (index * 11 + occurrence) % len(contexts)
            title, issue, task, _pis = challenges[topic_index]
            context = challenge_context(cluster, topic_index, occurrence,
                                        contexts, context_index)
            event_codes = CHALLENGE_EVENT_CODES[cluster][topic_index]
            event_code = event_codes[occurrence % len(event_codes)]
            if cluster == "personalFinancialLiteracy":
                prompt = f"{upper_first(context)} needs advice because {issue}. {upper_first(task)}."
            else:
                prompt = f"At {context}, {issue}. {upper_first(task)}."
            records.append({
                "id": f"qt-expanded-{SLUGS[cluster]}-{index + 1:03d}",
                "cluster": cluster,
                "prompt": prompt,
                "focus": title,
                "eventCodes": [event_code],
            })
    return records


def known_pi_codes() -> set[str]:
    source = (DATA / "SeedIndicators.swift").read_text(encoding="utf-8")
    return set(re.findall(r'code: "([A-Z]{2}:\d+)"', source))


def validate_text(label: str, text: str, problems: list[str]):
    lowered = text.lower()
    for phrase in BANNED:
        if phrase.lower() in lowered:
            problems.append(f"{label}: banned prose pattern {phrase!r}")
    if "  " in text:
        problems.append(f"{label}: repeated space")


def validate(questions, roleplays, quick_think):
    problems = []
    pis = known_pi_codes()

    if len(questions) != 12_000:
        problems.append(f"expanded questions: {len(questions)}, expected 12000")
    question_keys = [item["key"] for item in questions]
    if len(set(question_keys)) != len(question_keys):
        problems.append("expanded questions contain duplicate keys")
    question_texts = [item["text"].casefold() for item in questions]
    if len(set(question_texts)) != len(question_texts):
        problems.append("expanded questions contain duplicate stems")
    for cluster in CLUSTERS:
        rows = [item for item in questions if item["cluster"] == cluster]
        if len(rows) != 2_000:
            problems.append(f"{cluster}: {len(rows)} expanded questions, expected 2000")
        mix = collections.Counter(item["difficulty"] for item in rows)
        if mix != {"easy": 640, "medium": 720, "hard": 640}:
            problems.append(f"{cluster}: unexpected question difficulty mix {dict(mix)}")
    for item in questions:
        label = item["key"]
        if len(item["choices"]) != 4 or len(set(item["choices"])) != 4:
            problems.append(f"{label}: choices are not four unique entries")
        if len(item["choiceRationales"]) != 4:
            problems.append(f"{label}: rationale count is not four")
        marked = [i for i, text in enumerate(item["choiceRationales"])
                  if text.startswith("Correct.")]
        if marked != [item["correctIndex"]]:
            problems.append(f"{label}: correct rationale marker is at {marked}")
        unknown = set(item["performanceIndicators"]) - pis
        if unknown:
            problems.append(f"{label}: unknown performance indicators {sorted(unknown)}")
        lengths = [len(choice) for choice in item["choices"]]
        wrong_max = max(length for i, length in enumerate(lengths)
                        if i != item["correctIndex"])
        if lengths[item["correctIndex"]] - wrong_max > 25:
            problems.append(f"{label}: correct choice is more than 25 characters longer")
        for field in (item["text"], item["explanation"], *item["choiceRationales"]):
            validate_text(label, field, problems)

    existing_roleplay_keys, existing_roleplay_counts, _ = parse_existing_roleplays()
    roleplay_keys = [item["key"] for item in roleplays]
    if existing_roleplay_keys.intersection(roleplay_keys):
        problems.append("expanded roleplay keys collide with existing roleplays")
    if len(set(roleplay_keys)) != len(roleplay_keys):
        problems.append("expanded roleplays contain duplicate keys")
    if len({item["situation"].casefold() for item in roleplays}) != len(roleplays):
        problems.append("expanded roleplays contain duplicate situations")
    for cluster in CLUSTERS:
        expanded = sum(item["cluster"] == cluster for item in roleplays)
        if expanded + existing_roleplay_counts[cluster] != 100:
            problems.append(f"{cluster}: roleplay total is {expanded + existing_roleplay_counts[cluster]}")
    for item in roleplays:
        label = item["key"]
        if item["eventCode"] not in EVENTS[item["cluster"]]:
            problems.append(f"{label}: event does not match cluster")
        if EVENT_FORMATS.get(item["eventCode"]) != (
            item["format"], item["prepMinutes"], item["presentMinutes"]
        ):
            problems.append(f"{label}: format or timing does not match event")
        unknown = set(item["performanceIndicators"]) - pis
        if unknown:
            problems.append(f"{label}: unknown performance indicators {sorted(unknown)}")
        for field in (item["title"], item["situation"], item["userRole"], item["judgeRole"]):
            validate_text(label, field, problems)

    existing_qt_ids, existing_qt_counts = parse_existing_quick_think()
    qt_ids = [item["id"] for item in quick_think]
    if existing_qt_ids.intersection(qt_ids):
        problems.append("expanded Quick Think ids collide with existing prompts")
    if len(set(qt_ids)) != len(qt_ids):
        problems.append("expanded Quick Think prompts contain duplicate ids")
    if len({item["prompt"].casefold() for item in quick_think}) != len(quick_think):
        problems.append("expanded Quick Think prompts contain duplicate text")
    for cluster in CLUSTERS:
        expanded = sum(item["cluster"] == cluster for item in quick_think)
        if expanded + existing_qt_counts[cluster] != 200:
            problems.append(f"{cluster}: Quick Think total is {expanded + existing_qt_counts[cluster]}")
    for item in quick_think:
        label = item["id"]
        if set(item["eventCodes"]) - set(EVENTS[item["cluster"]]):
            problems.append(f"{label}: event does not match cluster")
        if not item["prompt"].endswith((".", "?", "!")):
            problems.append(f"{label}: prompt has no final punctuation")
        validate_text(label, item["prompt"], problems)

    if problems:
        preview = "\n".join(f"  {problem}" for problem in problems[:80])
        extra = "" if len(problems) <= 80 else f"\n  ... and {len(problems) - 80} more"
        raise SystemExit(f"Content generation failed ({len(problems)} problems):\n{preview}{extra}")


def write_json(name: str, value):
    OUTPUT.mkdir(parents=True, exist_ok=True)
    path = OUTPUT / name
    path.write_text(json.dumps(value, ensure_ascii=False, separators=(",", ":")) + "\n",
                    encoding="utf-8")
    return path


def main():
    questions = make_questions()
    roleplays = make_roleplays()
    quick_think = make_quick_think()
    validate(questions, roleplays, quick_think)

    paths = [
        write_json("ExpandedQuestions.json", questions),
        write_json("ExpandedRoleplays.json", roleplays),
        write_json("ExpandedQuickThink.json", quick_think),
    ]
    print(f"wrote {len(questions):,} expanded questions")
    print(f"wrote {len(roleplays):,} expanded roleplays")
    print(f"wrote {len(quick_think):,} expanded Quick Think prompts")
    for path in paths:
        print(f"  {path.relative_to(ROOT)} ({path.stat().st_size / 1_000_000:.1f} MB)")


if __name__ == "__main__":
    main()
