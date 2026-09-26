#!/usr/bin/env python3
"""The charts a question can carry, and the checks that keep them honest.

A figure is data, not an image: the app draws it (Components/QuestionFigureView.swift),
so it costs a few hundred bytes and follows the theme and the text size. The
schema here and the decoder in Models/QuestionFigure.swift are one decision;
change both together.

Two kinds of check. `figure_problems` is structural: the right fields for the
type, lists that line up, numbers that are finite, limits in the right order.
`figure_check` in a batch is a Python expression over the figure's own fields
that has to come out True, which is how a question states the fact its answer
rests on ("the eighth point is above the upper limit": `values[7] > ucl`). A
structural validator cannot see a wrong answer (brief, §8.47); this can see a
chart that disagrees with its own answer.
"""
import math

TYPES = {
    # type: (required fields, optional fields)
    "control": ({"labels", "values", "center", "ucl", "lcl"}, {"yLabel"}),
    "pareto": ({"categories", "counts"}, {"yLabel"}),
    "bar": ({"categories", "values"}, {"yLabel"}),
    "histogram": ({"bins", "counts"}, {"xLabel"}),
    "line": ({"labels", "series"}, {"yLabel"}),
    "breakEven": ({"fixedCost", "variableCost", "price", "maxUnits"}, set()),
    "supplyDemand": ({"supply", "demand"}, {"shiftedSupply", "shiftedDemand", "xLabel", "yLabel"}),
    "table": ({"columns", "rows"}, set()),
}
COMMON = {"type", "title", "summary"}

MAX_POINTS = 16
MAX_CATEGORIES = 8
MAX_LABEL = 18


def _num(x):
    return isinstance(x, (int, float)) and not isinstance(x, bool) and math.isfinite(x)


def _line(p):
    return (isinstance(p, list) and len(p) == 2
            and all(isinstance(q, list) and len(q) == 2 and all(_num(v) for v in q) for q in p))


def figure_problems(key, fig):
    """Everything wrong with one figure, as messages naming the question."""
    out = []
    if not isinstance(fig, dict):
        return [f"{key}: figure is not an object"]
    kind = fig.get("type")
    if kind not in TYPES:
        return [f"{key}: figure type {kind!r} is not one of {sorted(TYPES)}"]
    required, optional = TYPES[kind]
    for field in ("title", "summary"):
        if not isinstance(fig.get(field), str) or not fig[field].strip():
            out.append(f"{key}: figure needs a {field}")
    if len(fig.get("summary", "")) < 40:
        out.append(f"{key}: figure summary is VoiceOver's whole reading of the chart; "
                   f"give the values it needs, not a caption")
    missing = required - set(fig)
    if missing:
        out.append(f"{key}: {kind} figure is missing {sorted(missing)}")
        return out
    extra = set(fig) - required - optional - COMMON
    if extra:
        out.append(f"{key}: {kind} figure has fields it does not use: {sorted(extra)}")

    def labels_ok(name, items, limit):
        if not isinstance(items, list) or not 2 <= len(items) <= limit:
            out.append(f"{key}: {name} needs 2 to {limit} entries")
            return False
        for s in items:
            if not isinstance(s, str) or not s or len(s) > MAX_LABEL:
                out.append(f"{key}: {name} entry {s!r} must be 1 to {MAX_LABEL} characters")
        return True

    def numbers_ok(name, items, n, nonnegative=True):
        if not isinstance(items, list) or len(items) != n or not all(_num(v) for v in items):
            out.append(f"{key}: {name} needs {n} numbers")
            return False
        if nonnegative and any(v < 0 for v in items):
            out.append(f"{key}: {name} cannot be negative")
        return True

    if kind == "control":
        if labels_ok("labels", fig["labels"], MAX_POINTS):
            numbers_ok("values", fig["values"], len(fig["labels"]), nonnegative=False)
        if all(_num(fig[f]) for f in ("center", "ucl", "lcl")):
            if not fig["lcl"] < fig["center"] < fig["ucl"]:
                out.append(f"{key}: control limits must run lcl < center < ucl")
        else:
            out.append(f"{key}: center, ucl and lcl must be numbers")
    elif kind == "pareto":
        if labels_ok("categories", fig["categories"], MAX_CATEGORIES):
            if numbers_ok("counts", fig["counts"], len(fig["categories"])):
                if fig["counts"] != sorted(fig["counts"], reverse=True):
                    out.append(f"{key}: a Pareto chart lists causes largest first")
                if sum(fig["counts"]) <= 0:
                    out.append(f"{key}: Pareto counts add up to nothing")
    elif kind == "bar":
        if labels_ok("categories", fig["categories"], MAX_CATEGORIES):
            numbers_ok("values", fig["values"], len(fig["categories"]))
    elif kind == "histogram":
        if labels_ok("bins", fig["bins"], MAX_CATEGORIES + 2):
            numbers_ok("counts", fig["counts"], len(fig["bins"]))
    elif kind == "line":
        if labels_ok("labels", fig["labels"], MAX_POINTS):
            series = fig["series"]
            if not isinstance(series, list) or not 1 <= len(series) <= 2:
                out.append(f"{key}: a line figure has one or two series")
            else:
                for s in series:
                    if not isinstance(s, dict) or not isinstance(s.get("name"), str):
                        out.append(f"{key}: every series needs a name")
                        continue
                    numbers_ok(f"series {s['name']!r}", s.get("values"), len(fig["labels"]),
                               nonnegative=False)
    elif kind == "breakEven":
        if not all(_num(fig[f]) and fig[f] > 0 for f in required):
            out.append(f"{key}: break-even figures must be positive numbers")
        elif fig["price"] <= fig["variableCost"]:
            out.append(f"{key}: price must exceed variable cost or there is no break-even point")
        else:
            be = fig["fixedCost"] / (fig["price"] - fig["variableCost"])
            if be >= fig["maxUnits"]:
                out.append(f"{key}: the break-even point ({be:,.0f}) falls off the chart "
                           f"(maxUnits {fig['maxUnits']:,})")
    elif kind == "supplyDemand":
        for name in ("supply", "demand", "shiftedSupply", "shiftedDemand"):
            if name in fig and not _line(fig[name]):
                out.append(f"{key}: {name} must be two [quantity, price] points")
        if _line(fig["supply"]) and fig["supply"][1][1] <= fig["supply"][0][1]:
            out.append(f"{key}: supply should rise from left to right")
        if _line(fig["demand"]) and fig["demand"][1][1] >= fig["demand"][0][1]:
            out.append(f"{key}: demand should fall from left to right")
    elif kind == "table":
        cols, rows = fig["columns"], fig["rows"]
        if not isinstance(cols, list) or not 2 <= len(cols) <= 4:
            out.append(f"{key}: a table has 2 to 4 columns")
        elif not isinstance(rows, list) or not 1 <= len(rows) <= 8:
            out.append(f"{key}: a table has 1 to 8 rows")
        else:
            for r in rows:
                if not isinstance(r, list) or len(r) != len(cols) or not all(isinstance(c, str) for c in r):
                    out.append(f"{key}: every table row needs {len(cols)} text cells")
    return out


def run_figure_check(key, fig, expr):
    """Evaluate a batch's `figure_check` against the figure's fields."""
    names = {k: v for k, v in fig.items() if k not in COMMON}
    if fig.get("type") == "pareto":
        total = sum(fig["counts"])
        running, cum = 0, []
        for c in fig["counts"]:
            running += c
            cum.append(running / total)
        names["cumulative"] = cum
    if fig.get("type") == "breakEven":
        names["breakEven"] = fig["fixedCost"] / (fig["price"] - fig["variableCost"])
    safe = {"min": min, "max": max, "abs": abs, "round": round, "sum": sum,
            "len": len, "all": all, "any": any, "sorted": sorted, "enumerate": enumerate,
            "range": range}
    try:
        # Names go in as globals: a generator expression inside eval cannot
        # see eval's locals, and "all(... for v in values)" is the usual check.
        result = eval(expr, {"__builtins__": safe, **names})
    except Exception as exc:
        return [f"{key}: figure_check {expr!r} did not evaluate: {exc}"]
    if result is not True:
        return [f"{key}: figure_check {expr!r} is not True, so the chart disagrees with the answer"]
    return []
