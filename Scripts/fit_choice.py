#!/usr/bin/env python3
"""Check rewritten correct answers against the length window a rank needs.

`emit_questions.py --targets` says what length an answer needs to sit at a
given rank. Hitting it by counting characters in your head does not work — it
took four passes on one batch and converged the moment the window was computed
instead. This applies candidate rewrites and reports, per question, the exact
window and whether the candidate lands in it, so the correction is arithmetic.

    python3 Scripts/fit_choice.py Scripts/batches/business_b7.py \
        bus-281=3rd:"A shorter way of saying it" ...

Nothing is written. Paste the ones that land, then edit the batch.
"""

import importlib.util
import sys

RANKS = ["LONGEST", "2nd", "3rd", "shortest"]


def window(other, rank):
    """Inclusive (low, high) the correct answer must fall in for that rank."""
    hi, mid, lo = other                      # distractors, descending
    return {"LONGEST": (hi + 1, None),
            "2nd": (mid + 1, hi - 1),
            "3rd": (lo + 1, mid - 1),
            "shortest": (None, lo - 1)}[rank]


def main():
    path, *specs = sys.argv[1:]
    spec = importlib.util.spec_from_file_location("batch", path)
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    by_key = {q["key"]: q for q in mod.QUESTIONS}

    for s in specs:
        key, rest = s.split("=", 1)
        rank, candidate = rest.split(":", 1)
        q = by_key[key]
        lens = [len(c) for c in q["choices"]]
        other = sorted((l for i, l in enumerate(lens) if i != q["correct"]),
                       reverse=True)
        lo, hi = window(other, rank)
        n = len(candidate)
        ok = (lo is None or n >= lo) and (hi is None or n <= hi)
        bound = f"{lo or '-'}..{hi or '-'}"
        if ok:
            print(f"OK   {key} -> {rank:<8} {n:>3} in {bound}")
        else:
            need = lo - n if (lo is not None and n < lo) else hi - n
            print(f"MISS {key} -> {rank:<8} {n:>3} need {bound} "
                  f"({need:+d} characters)   {candidate!r}")


if __name__ == "__main__":
    main()
