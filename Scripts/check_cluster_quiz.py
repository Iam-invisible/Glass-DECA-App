#!/usr/bin/env python3
"""Checks that the cluster quiz cannot favour a cluster by its wording.

Reads `ClusterQuiz.questions` straight out of the Swift, ranks it the same way
`ClusterQuiz.rank` does, and walks every possible set of answers (4^8 of them)
rather than sampling. Fails if:

- a question does not have exactly four options, or an option has no weight;
- a cluster is the main pull (a 2) of fewer than five answers;
- the clusters do not all share the same maximum score. The ranking divides by
  it, so an uneven ceiling hands the lowest one extra wins: the first draft
  had ceilings from 10 to 13 and Business Management won 25.4%;
- a cluster wins more than 22% or less than 12% of all answer sets, against a
  fair 16.7%;
- a student who always picks the answer closest to one cluster does not get
  that cluster first.

Run from the repo root: python3 Scripts/check_cluster_quiz.py
"""

import itertools
import re
import sys
from pathlib import Path

SOURCE = Path(__file__).resolve().parent.parent / "LCVI DECA Study App" / "Data" / "ClusterQuiz.swift"
CLUSTERS = ["marketing", "finance", "hospitality", "businessManagement",
            "entrepreneurship", "personalFinancialLiteracy"]


def parse():
    text = SOURCE.read_text()
    start = text.index("static let questions: [Question] = [")
    end = text.index("static var count", start)
    block = text[start:end]
    questions = []
    for chunk in re.split(r"Question\(prompt:", block)[1:]:
        prompt = re.match(r'\s*"([^"]+)"', chunk).group(1)
        options = []
        for opt in re.finditer(r'Option\(text:\s*"([^"]+)",\s*weights:\s*\[([^\]]*)\]\)', chunk):
            weights = {k: int(v) for k, v in re.findall(r"\.(\w+):\s*(\d+)", opt.group(2))}
            options.append((opt.group(1), weights))
        questions.append((prompt, options))
    return questions


def maximum(questions, cluster):
    return sum(max(w.get(cluster, 0) for _, w in opts) for _, opts in questions)


def rank(questions, picks, maxima):
    rows = []
    for c in CLUSTERS:
        strong = [i for i, p in enumerate(picks) if questions[i][1][p][1].get(c) == 2]
        weak = [i for i, p in enumerate(picks) if questions[i][1][p][1].get(c) == 1]
        score = 2 * len(strong) + len(weak)
        rows.append((c, score, maxima[c], len(strong), strong[0] if strong else 10**9))

    import functools

    def cmp(a, b):
        left, right = a[1] * b[2], b[1] * a[2]
        if left != right:
            return -1 if left > right else 1
        if a[3] != b[3]:
            return -1 if a[3] > b[3] else 1
        if a[4] != b[4]:
            return -1 if a[4] < b[4] else 1
        return -1 if CLUSTERS.index(a[0]) < CLUSTERS.index(b[0]) else 1

    return [r[0] for r in sorted(rows, key=functools.cmp_to_key(cmp))]


def main():
    questions = parse()
    failures = []

    if len(questions) != 8:
        failures.append(f"expected 8 questions, found {len(questions)}")
    for prompt, opts in questions:
        if len(opts) != 4:
            failures.append(f"'{prompt}' has {len(opts)} options, expected 4")
        for text, weights in opts:
            if not weights:
                failures.append(f"'{text}' carries no weight")
            for c in weights:
                if c not in CLUSTERS:
                    failures.append(f"'{text}' names unknown cluster {c}")

    maxima = {c: maximum(questions, c) for c in CLUSTERS}
    primaries = {c: sum(1 for _, opts in questions for _, w in opts if w.get(c) == 2) for c in CLUSTERS}

    if len(set(maxima.values())) != 1:
        failures.append(f"maximum scores differ: {maxima}")

    total = 0
    first = {c: 0 for c in CLUSTERS}
    top3 = {c: 0 for c in CLUSTERS}
    for picks in itertools.product(*[range(len(opts)) for _, opts in questions]):
        order = rank(questions, picks, maxima)
        total += 1
        first[order[0]] += 1
        for c in order[:3]:
            top3[c] += 1

    print(f"{'cluster':28} {'main pulls':>10} {'max':>5} {'wins':>7} {'top 3':>7}")
    for c in CLUSTERS:
        win = first[c] / total
        in3 = top3[c] / total
        print(f"{c:28} {primaries[c]:>10} {maxima[c]:>5} {win:>6.1%} {in3:>6.1%}")
        if primaries[c] < 5:
            failures.append(f"{c} is the main pull of only {primaries[c]} answers")
        if not 0.12 <= win <= 0.22:
            failures.append(f"{c} wins {win:.1%} of random answer sets (fair is 16.7%)")

    # A student who leans all one way must get that cluster first.
    for c in CLUSTERS:
        picks = []
        for _, opts in questions:
            weights = [w.get(c, 0) for _, w in opts]
            picks.append(weights.index(max(weights)))
        winner = rank(questions, picks, maxima)[0]
        if winner != c:
            failures.append(f"always leaning {c} ranks {winner} first")

    print(f"\nanswer sets checked: {total}")
    if failures:
        print("\nFAILED")
        for f in failures:
            print(f"  - {f}")
        sys.exit(1)
    print("all cluster quiz checks passed")


if __name__ == "__main__":
    main()
