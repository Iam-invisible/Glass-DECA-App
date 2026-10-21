# Writing concept pages

A concept page is a short, very simple explanation of one idea, for a high-school
student studying for a DECA cluster exam. Students open one by tapping a word in a
practice question, or from the Library. They read it in under a minute and go back
to the question. That is the whole job: explain the idea so a student who did not
know it now does.

`plan.py` lists every concept, its area, its exact `term`, and the words that link
to it. **Do not change `plan.py`.** Write pages in `batch_<area>.py` as a list named
`CONCEPTS`, and check them as you go:

```bash
python3 Scripts/build_concepts.py --check Scripts/concepts/batch_finance.py
```

It must print `0 problems`. `example_break_even.py` is a finished example (break-even). It is not built; the finance batch carries the real break-even page.

## Fields

```python
dict(
    id="break-even",            # exactly as in plan.py
    term="Break-even point",    # exactly as in plan.py
    area="finance",             # exactly as in plan.py
    definition="…",             # ONE sentence, 30–170 characters
    explanation="…",            # 2–4 sentences, 140–520 characters
    example="…",                # one concrete case, 50–330 characters
    formula=dict(text="…", check="…"),   # only if the concept has a formula
    diagram=dict(kind="…", …),           # only if a picture explains it better
    related=["fixed-costs", "contribution-margin"],   # 1–4 ids from plan.py
)
```

- **definition**: what it is, in plain words. Do not start with the term itself
  ("Break-even point is…"); start with what it is ("The sales level where…").
- **explanation**: why it matters or how it works. The thing a student needs to
  understand to answer a question about it. If two ideas are often confused, say
  how this one differs (markup vs margin, fixed vs variable).
- **example**: a short, concrete, original situation with a named person or business
  and real numbers where numbers fit. **Never copy or paraphrase a question from the
  bank** — the example must not give away a question the student has not reached.
- **formula**: `text` is how it reads on screen, using × ÷ − and words
  ("Break-even units = Fixed costs ÷ (Price − Variable cost per unit)"). `check` is a
  Python expression that comes out `True` and proves the arithmetic in *your example*
  ("12000 / (25 - 10) == 800"). Use `round(x, 2) == …` for decimals. The checker runs it.
- **related**: other concepts a student would want next. Ids from `plan.py` only.

## Diagrams — wherever a picture helps a student see the idea

The swipe-through feed is built around the picture, so a page that can be drawn should
be. Draw it when the idea has a **shape** (a cycle, a hierarchy, a grid of four, a rise
and fall), a **formula** (an equation diagram makes the terms concrete), **steps in
order**, **two things to tell apart** (a split), or **change over time** (a timeline or
a line chart). Leave it out when the picture would only repeat the definition in boxes;
a soft skill rarely needs one. No decorative diagrams.

**Keep it compact**, because a feed card cannot scroll: prefer `equation`, `matrix`,
`split` and `chart`; keep `stages` and `timeline` to 3–5 rows with short notes.

**Never put the answer to a likely question in the diagram's labels** when the text does
not already say it. The leak checker reads diagram text as page text. Every diagram has a `title` (≤ 60 characters) and a
`summary`, which is everything VoiceOver reads, so it must describe what the picture
shows in words. Kinds:

```python
# A chart, using the question-chart schema (Scripts/figures.py): breakEven,
# supplyDemand, line, bar, table. "check" is optional and evaluated by figures.py.
diagram=dict(kind="chart", title="…", summary="…", caption="One line under it.",
             figure=dict(type="supplyDemand", title="…", summary="…",
                         supply=[[0, 2], [10, 10]], demand=[[0, 10], [10, 2]],
                         xLabel="Quantity", yLabel="Price"))

# A 2×2 grid (BCG, SWOT, needs vs urgency…). Cells in reading order:
# top-left, top-right, bottom-left, bottom-right. Titles ≤ 24, notes ≤ 48 chars.
diagram=dict(kind="matrix", title="…", summary="…",
             xLabel="Market share →", yLabel="Market growth →",
             cells=[dict(title="Question mark", note="High growth, low share"), …])

# Stages in order. shape: "curve" (rises and falls, like a product life cycle),
# "flow" (steps left to right), "cycle" (steps that repeat). 3–6 stages,
# titles ≤ 24, notes ≤ 44.
diagram=dict(kind="stages", shape="flow", title="…", summary="…",
             stages=[dict(title="Define", note="State the problem"), …])

# Levels from top to bottom, 3–5. Titles ≤ 24, notes ≤ 40.
diagram=dict(kind="pyramid", title="…", summary="…",
             levels=[dict(title="Self-actualization", note="…"), …])

# A formula as blocks. 2–4 parts, one fewer operator (+ − × ÷ =), and "="
# before the last part, which is drawn as the result. Labels ≤ 20, values ≤ 12.
# Values come from the page's own example, and "check" must prove them.
diagram=dict(kind="equation", title="…", summary="…",
             parts=[dict(label="Price", value="$25"), dict(label="Variable cost", value="$10"),
                    dict(label="Contribution", value="$15")],
             ops=["−", "="], check="25 - 10 == 15")

# Marks in time, down the card. 3–5 points; "at" ≤ 12, title ≤ 28, note ≤ 60.
diagram=dict(kind="timeline", title="…", summary="…",
             points=[dict(at="Month 0", title="Shares granted", note="…"), …])

# Two things side by side. 2–4 items a side, each ≤ 34 characters.
diagram=dict(kind="split", title="…", summary="…",
             left=dict(title="Fixed costs", items=["Rent", "Insurance"]),
             right=dict(title="Variable costs", items=["Ingredients", "Packaging"]))
```

## How to write

- **Accurate first.** Every fact must be true and standard. If you are not sure, write
  less, not more. Canadian context is right for personal finance (TFSA, RRSP, RESP,
  GIC, CRA), but nothing specific to one province. Never write "Ontario".
- **Plain.** Short sentences. Everyday words. Explain jargon the moment you use it.
  A grade 9 student should follow it. No poetry, no hype, no "In essence".
- **Banned outright:** "not just X, but Y", and **any three-item list** ("price,
  product and place"). If a sentence wants three, cut it to two or split it into two
  sentences. The checker flags the comma shape of a list.
- No em dashes and no curly quotes. Use plain hyphens and straight quotes.
- Talk to the student only when it helps ("If you see…"). Don't mention DECA, the
  exam, or the app.
- Each page stands alone. Don't say "see above" or refer to other pages in the text;
  that is what `related` is for.
