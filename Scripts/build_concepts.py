#!/usr/bin/env python3
"""Concept pages: check them, link them into question stems, and build the JSON.

A concept page is a short, plain explanation of one idea ("Break-even point").
Students reach it by tapping a word in a question stem, or from the Library.
The pages are written in batches under Scripts/concepts/batch_*.py, each a
list `CONCEPTS` of dicts; Scripts/concepts/plan.py says which concepts exist and
which words in a stem link to each.

    python3 Scripts/build_concepts.py --check Scripts/concepts/batch_finance.py
    python3 Scripts/build_concepts.py --build      # writes both JSON files
    python3 Scripts/build_concepts.py --coverage   # how many stems carry a link
    python3 Scripts/build_concepts.py --verify     # fails if the JSON is stale

Links are worked out here rather than on the phone, so a person can review
them, and so a word used in another sense can be kept out of the alias list.
The phone only finds the stored surface text in the stem.

**The answer-leak rule.** A link that explains the very thing a question asks
gives the answer away ("What is a cash cow?" linked to a page defining it).
Such a link is marked `tested` and the app shows it only after the student
answers. A concept counts as tested when one of its word forms appears in any
answer choice, when the stem asks for its definition, or when its definition
shares enough content words with the correct choice. It also counts when the correct
choice's content words mostly appear anywhere on the page, which is what catches
"which formula gives break-even units?" against a page that shows the formula.
The test is deliberately broad: a link held back costs a convenience, a link
that leaks costs the question.

Each concept also has a one-line gist (Scripts/concepts/gists.py), which only
the swipe-through feed shows. The page a stem opens never carries it, so it
plays no part in the leak rule.
"""
import argparse
import importlib.util
import json
import math
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parents[1]
APP = ROOT / "LCVI DECA Study App"
SCRIPTS = ROOT / "Scripts"
CONCEPT_DIR = SCRIPTS / "concepts"
QUESTIONS_DIR = APP / "Data" / "Questions"
SCENARIO = APP / "Data" / "Generated" / "ScenarioQuestions.json"
OUT_CONCEPTS = APP / "Data" / "Generated" / "Concepts.json"
OUT_LINKS = APP / "Data" / "Generated" / "ConceptLinks.json"

sys.path.insert(0, str(SCRIPTS))
sys.path.insert(0, str(CONCEPT_DIR))
import figures  # noqa: E402
from plan import PLAN  # noqa: E402
from overrides import ALWAYS_HOLD, AREA_ONLY, DROP, HOLD  # noqa: E402
from gists import GISTS  # noqa: E402

AREAS = {"marketing", "finance", "hospitality", "businessManagement",
         "entrepreneurship", "personalFinancialLiteracy", "shared"}

# Same list check_questions.py holds the bank to, plus two this content invites.
BANNED = (
    "not just", "additionally", "crucial", "delve", "fostering", "intricate",
    "pivotal", "showcase", "tapestry", "testament", "underscore", "vibrant",
    "serves as", "stands as", "boasts", "in order to", "it is important to note",
    "—", "“", "”", "‘", "’", "ontario", "simply put", "in essence",
)

# The feed card's one line (Scripts/concepts/gists.py). Short enough to take in
# at a glance beside the picture, two lines at most on an iPhone 8.
GIST_LIMITS = (20, 75)

LIMITS = {
    "definition": (30, 170),
    "explanation": (140, 520),
    "example": (50, 330),
}
MAX_LINKS_PER_QUESTION = 3
STRING = re.compile(r'"(?:[^"\\]|\\.)*"')
STOP = set("""a an the of to and or in on for with by is are be as at from that this it its
their them they than then which who what when how into over under per each any all can
may will would should could not no more most less least such other there these those
your you our we he she his her has have had was were been being do does did so if
about between within without one two""".split())

DIAGRAM_KINDS = {"chart", "matrix", "stages", "pyramid", "split", "equation", "timeline"}


# --- loading -----------------------------------------------------------------

def load_batch(path):
    spec = importlib.util.spec_from_file_location(path.stem, path)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return list(getattr(module, "CONCEPTS"))


def all_batches():
    return sorted(CONCEPT_DIR.glob("batch_*.py"))


def plan_by_id():
    return {cid: {"area": area, "term": term, "aliases": aliases}
            for area, cid, term, aliases in PLAN}


def unquote(s):
    return s[1:-1].replace('\\"', '"').replace("\\\\", "\\")


def load_questions():
    """Every bundled question as (key, stem, choices, correct index, cluster)."""
    out = []
    for q in json.loads(SCENARIO.read_text(encoding="utf-8")):
        out.append((q["key"], q["text"], q["choices"], q["correctIndex"], q["cluster"]))
    for path in sorted(QUESTIONS_DIR.glob("*.swift")):
        for block in re.split(r'\n        q\("', path.read_text(encoding="utf-8"))[1:]:
            strings = [unquote(s) for s in STRING.findall('"' + block)]
            m = re.search(r"correct:\s*(\d+)", block)
            cm = re.match(r'[^"]+",\s*\.(\w+),', block)
            if len(strings) < 6 or not m or not cm:
                continue
            out.append((strings[0], strings[1], strings[2:6], int(m.group(1)), cm.group(1)))
    return out


# --- checks ------------------------------------------------------------------

def sentences(text):
    return [s for s in re.split(r"(?<=[.!?])\s+", text.strip()) if s]


def prose_problems(label, text):
    problems = []
    lowered = text.casefold()
    for phrase in BANNED:
        if phrase in lowered:
            problems.append(f"{label}: banned pattern {phrase!r}")
    if "  " in text:
        problems.append(f"{label}: repeated space")
    # The three-item list is banned outright (brief §3). Two commas before an
    # "and"/"or" inside one clause is the reliable shape of one.
    if re.search(r",[^,.;:!?]{1,40},\s*(?:and|or)\s", text):
        problems.append(f"{label}: reads as a three-item list; cut it to two or split it")
    if text != text.strip():
        problems.append(f"{label}: leading or trailing space")
    return problems


def diagram_problems(cid, d):
    p = []
    kind = d.get("kind")
    if kind not in DIAGRAM_KINDS:
        return [f"{cid}: diagram kind {kind!r} is not one of {sorted(DIAGRAM_KINDS)}"]
    for field in ("title", "summary"):
        if not isinstance(d.get(field), str) or not d[field].strip():
            p.append(f"{cid}: diagram needs a {field}")
    if len(d.get("title", "")) > 60:
        p.append(f"{cid}: diagram title over 60 characters")
    if len(d.get("summary", "")) < 30:
        p.append(f"{cid}: diagram summary too short for VoiceOver")

    def items(field, lo, hi, note_max=60):
        rows = d.get(field)
        if not isinstance(rows, list) or not lo <= len(rows) <= hi:
            p.append(f"{cid}: diagram {field} needs {lo}–{hi} entries")
            return
        for i, row in enumerate(rows):
            if not isinstance(row, dict) or not row.get("title"):
                p.append(f"{cid}: diagram {field}[{i}] needs a title")
                continue
            if len(row["title"]) > 24:
                p.append(f"{cid}: diagram {field}[{i}] title over 24 characters")
            if len(row.get("note", "")) > note_max:
                p.append(f"{cid}: diagram {field}[{i}] note over {note_max} characters")

    if kind == "chart":
        fig = d.get("figure")
        if not isinstance(fig, dict):
            p.append(f"{cid}: chart diagram needs a figure")
        else:
            p += figures.figure_problems(cid, fig)
            if d.get("check"):
                p += figures.run_figure_check(cid, fig, d["check"])
        if d.get("caption") and len(d["caption"]) > 160:
            p.append(f"{cid}: chart caption over 160 characters")
    elif kind == "matrix":
        items("cells", 4, 4, note_max=48)
        for axis in ("xLabel", "yLabel"):
            if not d.get(axis) or len(d[axis]) > 28:
                p.append(f"{cid}: matrix needs a {axis} of at most 28 characters")
    elif kind == "stages":
        items("stages", 3, 6, note_max=44)
        if d.get("shape") not in ("curve", "flow", "cycle"):
            p.append(f"{cid}: stages shape must be curve, flow or cycle")
    elif kind == "pyramid":
        items("levels", 3, 5, note_max=40)
    elif kind == "equation":
        parts, ops = d.get("parts"), d.get("ops")
        if not isinstance(parts, list) or not 2 <= len(parts) <= 4:
            p.append(f"{cid}: equation needs 2–4 parts")
        elif not isinstance(ops, list) or len(ops) != len(parts) - 1:
            p.append(f"{cid}: equation needs one operator between each pair of parts")
        else:
            for i, part in enumerate(parts):
                if not isinstance(part, dict) or not part.get("label"):
                    p.append(f"{cid}: equation part {i} needs a label")
                    continue
                if len(part["label"]) > 20:
                    p.append(f"{cid}: equation part {i} label over 20 characters")
                if len(part.get("value", "")) > 12:
                    p.append(f"{cid}: equation part {i} value over 12 characters")
            if any(o not in ("+", "−", "×", "÷", "=") for o in ops):
                p.append(f"{cid}: equation operators must be + − × ÷ or =")
            if ops.count("=") != 1 or ops[-1] != "=":
                p.append(f"{cid}: equation needs exactly one =, before the last part")
        if not d.get("check") and any(isinstance(x, dict) and x.get("value") for x in (parts or [])):
            p.append(f"{cid}: an equation with values needs a check proving them")
        if d.get("check"):
            ok = run_check(d["check"])
            if ok is not True:
                p.append(f"{cid}: equation check is not True: {ok!r}")
    elif kind == "timeline":
        rows = d.get("points")
        if not isinstance(rows, list) or not 3 <= len(rows) <= 5:
            p.append(f"{cid}: timeline needs 3–5 points")
        else:
            for i, row in enumerate(rows):
                if not isinstance(row, dict) or not row.get("at") or not row.get("title"):
                    p.append(f"{cid}: timeline point {i} needs at and title")
                    continue
                if len(row["at"]) > 12:
                    p.append(f"{cid}: timeline point {i} 'at' over 12 characters")
                if len(row["title"]) > 28:
                    p.append(f"{cid}: timeline point {i} title over 28 characters")
                if len(row.get("note", "")) > 60:
                    p.append(f"{cid}: timeline point {i} note over 60 characters")
    elif kind == "split":
        for side in ("left", "right"):
            s = d.get(side)
            if not isinstance(s, dict) or not s.get("title") or not isinstance(s.get("items"), list):
                p.append(f"{cid}: split needs {side} with a title and items")
            elif not 2 <= len(s["items"]) <= 4 or any(len(x) > 34 for x in s["items"]):
                p.append(f"{cid}: split {side} needs 2–4 items of at most 34 characters")
    return p


def run_check(expr):
    try:
        return eval(expr, {"__builtins__": {}}, {"abs": abs, "round": round, "math": math,
                                                  "min": min, "max": max})
    except Exception as e:  # noqa: BLE001
        return f"{type(e).__name__}: {e}"


def concept_problems(c, plan, stems_fp):
    p = []
    cid = c.get("id")
    if cid not in plan:
        return [f"{cid}: not in plan.py"]
    planned = plan[cid]
    for field in ("term", "area", "definition", "explanation", "example", "related"):
        if field not in c:
            p.append(f"{cid}: missing {field}")
    if p:
        return p
    if c["term"] != planned["term"]:
        p.append(f"{cid}: term {c['term']!r} differs from plan {planned['term']!r}")
    if c["area"] != planned["area"]:
        p.append(f"{cid}: area {c['area']!r} differs from plan {planned['area']!r}")
    if "aliases" in c:
        p.append(f"{cid}: aliases live in plan.py, not in the batch")
    for field, (lo, hi) in LIMITS.items():
        n = len(c[field])
        if not lo <= n <= hi:
            p.append(f"{cid}: {field} is {n} characters, needs {lo}–{hi}")
        p += prose_problems(f"{cid}.{field}", c[field])
        if not c[field].rstrip().endswith((".", "?")):
            p.append(f"{cid}: {field} should end with a full stop")
    if len(sentences(c["definition"])) != 1:
        p.append(f"{cid}: definition should be one sentence")
    if not 2 <= len(sentences(c["explanation"])) <= 4:
        p.append(f"{cid}: explanation should be 2–4 sentences")
    if c["definition"].casefold().startswith(c["term"].casefold()):
        p.append(f"{cid}: definition repeats the term; start with what it is")
    # The example is written for the page. One lifted from the bank would give
    # away a question the student has not reached yet.
    efp = " ".join(re.findall(r"[a-z0-9]+", c["example"].casefold()))
    if any(len(efp) > 40 and efp[:60] in s for s in stems_fp):
        p.append(f"{cid}: example matches a question stem")
    rel = c["related"]
    if not isinstance(rel, list) or not 1 <= len(rel) <= 4:
        p.append(f"{cid}: related needs 1–4 ids")
    else:
        for r in rel:
            if r not in plan:
                p.append(f"{cid}: related id {r!r} is not in plan.py")
            if r == cid:
                p.append(f"{cid}: related to itself")
    f = c.get("formula")
    if f is not None:
        if not isinstance(f, dict) or not f.get("text") or not f.get("check"):
            p.append(f"{cid}: formula needs text and check")
        else:
            if len(f["text"]) > 110:
                p.append(f"{cid}: formula text over 110 characters")
            ok = run_check(f["check"])
            if ok is not True:
                p.append(f"{cid}: formula check is not True: {ok!r}")
    d = c.get("diagram")
    if d is not None:
        p += diagram_problems(cid, d)
        # The same prose rules as the page: the summary is read aloud and the
        # caption and notes are on screen.
        for field in ("summary", "caption"):
            if d.get(field):
                p += prose_problems(f"{cid}.diagram.{field}", d[field])
    extra = set(c) - {"id", "term", "area", "definition", "explanation", "example",
                      "formula", "diagram", "related", "pis"}
    if extra:
        p.append(f"{cid}: unknown fields {sorted(extra)}")
    return p


def gist_problems(cid, term):
    gist = GISTS.get(cid)
    if gist is None:
        return [f"{cid}: no gist in gists.py"]
    p = prose_problems(f"{cid}.gist", gist)
    lo, hi = GIST_LIMITS
    if not lo <= len(gist) <= hi:
        p.append(f"{cid}: gist is {len(gist)} characters, needs {lo}–{hi}")
    if len(sentences(gist)) != 1 or not gist.endswith("."):
        p.append(f"{cid}: gist should be one sentence ending in a full stop")
    if gist.casefold().startswith(term.casefold()):
        p.append(f"{cid}: gist repeats the term")
    return p


# --- linking -----------------------------------------------------------------

def alias_pattern(alias):
    case_sensitive = alias.upper() == alias and any(ch.isalpha() for ch in alias)
    return re.compile(r"(?<![\w-])" + re.escape(alias) + r"(?![\w-])",
                      0 if case_sensitive else re.I)


def content_words(text):
    words = re.findall(r"[a-z][a-z'-]+", text.casefold())
    return {w.rstrip("s") for w in words if w not in STOP and len(w) > 2}


DEFINITION_ASKS = (
    # "What is a cash cow?" asks for a definition; "What is the break-even
    # volume?" asks for a calculation, so the concept has to end the question.
    r"what (?:is|are) (?:a |an |the )?{a}\s*\?",
    r"what does (?:a |an |the )?{a} (?:mean|measure|show|tell|describe)",
    r"what is meant by (?:a |an |the )?{a}\b",
    r"\b{a}\b (?:is|are) (?:best )?(?:defined|described)",
    r"\b(?:define|definition of|meaning of|term)\b[^.?]*\b{a}\b",
    r"\b{a}\b[^.?]*\b(?:refers? to|means|describes?)\b",
    r"which (?:statement|description|option|choice) best (?:describes|explains|defines)[^.?]*\b{a}\b",
    r"\bpurpose of (?:a |an |the )?{a}\b",
)


# The question's own sentence asks about an idea rather than putting one to
# work. Reviewed on a sample, these stems leaked through half their links
# (52%, against 19% elsewhere), because a question about an idea is answered by
# the page that explains it. Every link in such a stem waits for the answer.
CONCEPT_QUESTION = re.compile(
    r"\bwhat (?:is|are|does|do|would be) (?:a |an |the )?(?:main |primary |key |best |most )?"
    r"(?:purpose|role|goal|function|meaning|definition|difference|advantage|disadvantage|"
    r"benefit|risk|limitation|feature|reason|effect|result)\b"
    r"|^\s*(?:what (?:is|are) (?:a|an) |what does |why |how does |how do )"
    r"|\bwhich (?:statement|description|of the following|option|choice)\b[^?]*\b(?:describes?|explains?|defines?|true)\b"
    r"|\bwhich (?:is|would be) (?:an |the best |the |a )?example\b|\bis an example of\b|\bbest example\b"
    r"|\bwhich (?:type|kind|category|part|element|stage|quadrant|step|function|level|form|method|"
    r"strategy|cell|component|section)\b"
    r"|\bwhat happens to\b|\b(?:best )?described as\b|\brefers to\b|\bis true of\b"
    r"|\bwhat does [^?]* (?:represent|measure|show|indicate|mean|tell)\b",
    re.I)


def question_sentence(stem):
    parts = sentences(stem)
    return parts[-1] if parts else stem


def asks_about_concept(stem):
    """True when the stem's question asks what an idea is, why it works or which
    kind something is. Checks the question sentence, and the whole stem when
    it is a single sentence."""
    return bool(CONCEPT_QUESTION.search(question_sentence(stem)))


def inside_proper_noun(stem, span):
    """"Pembrook Packaging" and "Pinecrest Mortgage" are company names, not
    concepts: a capitalised match straight after another capitalised word."""
    start, _ = span
    if not stem[start:start + 1].isupper():
        return False
    before = stem[:start].rstrip()
    prev = re.search(r"([A-Za-z'’]+)$", before)
    if not prev or not prev.group(1)[0].isupper():
        return False
    # A capitalised word that opens the sentence is not a name.
    head = before[: prev.start()].rstrip()
    return not (head == "" or head.endswith((".", "?", "!", ":")))


def diagram_text(d):
    """Every word and figure a diagram puts on screen. A labelled grid or an
    equation's values can answer a question as surely as a sentence can, so
    they count as page text for the leak rule."""
    if not d:
        return ""
    bits = [d.get("title", ""), d.get("summary", ""), d.get("caption", "")]
    for field in ("cells", "stages", "levels"):
        for row in d.get(field) or []:
            bits += [row.get("title", ""), row.get("note", "")]
    for side in ("left", "right"):
        if d.get(side):
            bits += [d[side].get("title", "")] + list(d[side].get("items", []))
    for part in d.get("parts") or []:
        bits += [part.get("label", ""), part.get("value", "")]
    for point in d.get("points") or []:
        bits += [point.get("at", ""), point.get("title", ""), point.get("note", "")]
    if d.get("figure"):
        bits += [d["figure"].get("title", ""), d["figure"].get("summary", "")]
    return " ".join(b for b in bits if b)


def is_tested(concept, aliases, stem, choices, correct):
    if concept and concept["id"] in ALWAYS_HOLD:
        return True
    if asks_about_concept(stem):
        return True
    pats = [alias_pattern(a) for a in aliases]
    if any(p.search(ch) for ch in choices for p in pats):
        return True
    for a in aliases:
        esc = re.escape(a)
        if any(re.search(t.format(a=esc), stem, re.I) for t in DEFINITION_ASKS):
            return True
    if concept:
        answer = content_words(choices[correct])
        if len(content_words(concept["definition"]) & answer) >= 3:
            return True
        # The page states the answer anywhere: its explanation, example or
        # formula. "Which formula gives break-even units?" is answered by the
        # break-even page's formula without sharing a word with its definition.
        page = content_words(" ".join([concept["definition"], concept["explanation"],
                                       concept["example"],
                                       (concept.get("formula") or {}).get("text", ""),
                                       diagram_text(concept.get("diagram"))]))
        shared = page & answer
        numbers = re.findall(r"\d[\d,.]*\d|\d", choices[correct])
        if numbers:
            # A calculated answer. The page teaches the method with numbers of
            # its own, so it gives the answer away only if it has the number.
            text = " ".join([concept["explanation"], concept["example"],
                             diagram_text(concept.get("diagram"))])
            # A number ends where the digits do: the "2" of "$2,700" is not
            # the number 2, so a comma or point followed by a digit continues it.
            return any(re.search(r"(?<![\d.,])" + re.escape(n) + r"(?!\d|[.,]\d)", text)
                       for n in numbers)
        if answer and len(shared) >= 3 and len(shared) >= 0.5 * len(answer):
            return True
        if answer and len(answer) <= 2 and answer <= page:
            return True
    return False


def build_links(plan, concepts, questions):
    """key -> [[concept id, surface, tested]] for each bundled question."""
    by_id = {c["id"]: c for c in concepts}
    compiled = []
    for cid, info in plan.items():
        for a in info["aliases"]:
            compiled.append((len(a), cid, a, alias_pattern(a)))
    # Longest word forms first, so "break-even point" wins over "break-even".
    compiled.sort(key=lambda t: -t[0])
    links = {}
    for key, stem, choices, correct, cluster in questions:
        taken, found, seen = [], [], set()
        for _, cid, alias, pat in compiled:
            if cid in seen or cid not in by_id:
                continue
            if cid in AREA_ONLY and cluster not in AREA_ONLY[cid]:
                continue
            m = pat.search(stem)
            if not m or inside_proper_noun(stem, m.span()):
                continue
            span = m.span()
            if any(span[0] < e and s < span[1] for s, e in taken):
                continue
            taken.append(span)
            seen.add(cid)
            if f"{key}:{cid}" in DROP:
                continue
            tested = (f"{key}:{cid}" in HOLD
                      or is_tested(by_id[cid], plan[cid]["aliases"], stem, choices, correct))
            found.append((span[0], cid, m.group(0), 1 if tested else 0))
        found.sort()
        # Untested links first, so the cap never spends its slots on links
        # that stay hidden until the answer is in.
        found = sorted(found, key=lambda t: (t[3], t[0]))[:MAX_LINKS_PER_QUESTION]
        found.sort()
        if found:
            links[key] = [[cid, surface, tested] for _, cid, surface, tested in found]
    return links


# --- commands ----------------------------------------------------------------

def check_paths(paths, require_all):
    plan = plan_by_id()
    stems_fp = [" ".join(re.findall(r"[a-z0-9]+", s.casefold())) for _, s, _, _, _ in load_questions()]
    concepts, problems, seen = [], [], {}
    for path in paths:
        for c in load_batch(path):
            cid = c.get("id")
            if cid in seen:
                problems.append(f"{cid}: defined in {seen[cid]} and {path.name}")
            seen[cid] = path.name
            problems += concept_problems(c, plan, stems_fp)
            if cid in plan:
                problems += gist_problems(cid, c.get("term", ""))
            concepts.append(c)
    if require_all:
        # An entry in the wrong set, or naming nothing, would silently do
        # nothing, so the overrides are checked as strictly as the pages.
        keys = {q[0] for q in load_questions()}
        for name, entries in (("HOLD", HOLD), ("DROP", DROP)):
            for entry in entries:
                key, _, cid = entry.rpartition(":")
                if key not in keys or cid not in plan:
                    problems.append(f"overrides.{name}: {entry!r} names no question or concept")
        for cid in list(ALWAYS_HOLD) + list(AREA_ONLY):
            if cid not in plan:
                problems.append(f"overrides: {cid!r} is not a concept id")
        for cid in sorted(set(GISTS) - set(plan)):
            problems.append(f"gists: {cid!r} is not a concept id")
        missing = sorted(set(plan) - set(seen))
        if missing:
            problems.append(f"{len(missing)} planned concepts have no page: {', '.join(missing)}")
    return concepts, problems


def output_concept(c, plan):
    out = {
        "id": c["id"], "term": c["term"], "area": c["area"],
        "definition": c["definition"], "explanation": c["explanation"],
        "example": c["example"], "gist": GISTS[c["id"]], "related": c["related"],
        "aliases": plan[c["id"]]["aliases"],
    }
    if c.get("formula"):
        out["formula"] = c["formula"]["text"]
    if c.get("diagram"):
        d = {k: v for k, v in c["diagram"].items() if k != "check"}
        out["diagram"] = d
    return out


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--check", nargs="+", type=pathlib.Path)
    ap.add_argument("--build", action="store_true")
    ap.add_argument("--coverage", action="store_true")
    ap.add_argument("--verify", action="store_true")
    args = ap.parse_args()

    if args.check:
        concepts, problems = check_paths(args.check, require_all=False)
        for line in problems:
            print("✗", line)
        print(f"{len(concepts)} concepts checked, {len(problems)} problems")
        sys.exit(1 if problems else 0)

    if args.build or args.coverage or args.verify:
        concepts, problems = check_paths(all_batches(), require_all=args.build or args.verify)
        if problems:
            for line in problems:
                print("✗", line)
            sys.exit(1)
        plan = plan_by_id()
        questions = load_questions()
        links = build_links(plan, concepts, questions)
        total = len(questions)
        any_link = len(links)
        visible = sum(1 for v in links.values() if any(t == 0 for _, _, t in v))
        held = sum(t for v in links.values() for _, _, t in v)
        n = sum(len(v) for v in links.values())
        print(f"{len(concepts)} concepts · {any_link} of {total} stems carry a link "
              f"({any_link / total:.1%}) · {visible} show one before answering "
              f"({visible / total:.1%}) · {n} links, {held} held until answered")
        unlinked = sorted(c["id"] for c in concepts
                          if not any(cid == c["id"] for v in links.values() for cid, _, _ in v))
        if unlinked:
            print(f"{len(unlinked)} concepts never linked from a stem (Library only): {', '.join(unlinked)}")
        order = {cid: i for i, (_, cid, _, _) in enumerate(PLAN)}
        data = {"version": 1,
                "concepts": [output_concept(c, plan)
                             for c in sorted(concepts, key=lambda c: order[c["id"]])]}
        concepts_text = json.dumps(data, ensure_ascii=False, indent=1) + "\n"
        links_text = json.dumps(links, ensure_ascii=False, separators=(",", ":"),
                                sort_keys=True) + "\n"
        if args.build:
            OUT_CONCEPTS.write_text(concepts_text, encoding="utf-8")
            OUT_LINKS.write_text(links_text, encoding="utf-8")
            print(f"wrote {OUT_CONCEPTS.name} and {OUT_LINKS.name}")
        if args.verify:
            stale = [p.name for p, text in ((OUT_CONCEPTS, concepts_text), (OUT_LINKS, links_text))
                     if not p.exists() or p.read_text(encoding="utf-8") != text]
            if stale:
                print(f"✗ {', '.join(stale)} out of date: run build_concepts.py --build")
                sys.exit(1)
            print("concept JSON is current")
        return

    ap.print_help()


if __name__ == "__main__":
    main()
