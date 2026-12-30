#!/usr/bin/env python3
"""Checks every Shop theme against the rules that once removed them.

Reads `AccentTheme.accent` / `accentSoft` from Cosmetics.swift, the palette
roles from DesignSystem.swift, and each theme's turned palette from the table
`make_theme_table.py` generates, so every theme is measured on its own
surfaces, text and `emphasis` rather than on Classic's. Fails first if that
table is out of date.
The default theme (`deca`) sets the bar wherever the app already ships below a
fixed floor, so no theme may be worse than the default on any check. Fails if,
in either scheme, a theme's accent:

- reads under 4.5:1 on a card, on the page, or on its own soft fill, or
  page-coloured ink reads under 4.5:1 on a filled accent;
- reads under 4.5:1 on a chip, or under the default's own figure where the
  default ships below that (4.33 on a dark chip);
- sits under 1.6:1 from `emphasis` in luminance **and** under CIEDE2000 20
  from it in the worst of protan, deutan and tritan simulation. Accent and
  emphasis mark different states (answered vs flagged, goal met vs in
  progress), and either channel keeps them apart for every kind of vision;
- sits under CIEDE2000 20 from the correct, wrong or streak colour, or, under
  colour-blind simulation, closer to one of them than the default's own worst
  case, **without declaring it** in `AccentTheme.mutesMarks`. A declared theme
  marks work in a muted version of its hue, so it may sit there; an undeclared
  one would put a score or a chosen answer in the colour of a different state;
- has an `emphasis`, or (declared themes) a mark colour, that sits under
  CIEDE2000 20 from a state colour and, under colour-blind simulation, closer
  to it than Classic's own `emphasis` does. Both follow the theme now, so a
  flag must never land on wrong-answer red;
- has a soft fill that does not step off the card (1.08 light, 1.2 dark), which
  is what makes a selected row visible.

It also fails if a place that marks work reads `Palette.accent` rather than
`Palette.markAccent`, since that is what the declaration relies on, and if a
theme's surfaces or text drift in luminance from Classic's by more than a
rounding step, since that is what lets Classic's measurements stand for all.

Run from the repo root: python3 Scripts/check_themes.py
"""

import math
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent / "LCVI DECA Study App"


def hexrgb(h):
    h = int(h, 16)
    return [((h >> 16) & 255) / 255, ((h >> 8) & 255) / 255, (h & 255) / 255]


def lin(c):
    return [x / 12.92 if x <= 0.04045 else ((x + 0.055) / 1.055) ** 2.4 for x in c]


def gam(l):
    l = [min(1, max(0, x)) for x in l]
    return [12.92 * x if x <= 0.0031308 else 1.055 * x ** (1 / 2.4) - 0.055 for x in l]


def lum(c):
    r, g, b = lin(c)
    return 0.2126 * r + 0.7152 * g + 0.0722 * b


def ratio(a, b):
    la, lb = lum(a), lum(b)
    return (max(la, lb) + 0.05) / (min(la, lb) + 0.05)


def lab(c):
    r, g, b = lin(c)
    x = (0.4124 * r + 0.3576 * g + 0.1805 * b) / 0.95047
    y = 0.2126 * r + 0.7152 * g + 0.0722 * b
    z = (0.0193 * r + 0.1192 * g + 0.9505 * b) / 1.08883
    f = lambda t: t ** (1 / 3) if t > 0.008856 else 7.787 * t + 16 / 116
    return 116 * f(y) - 16, 500 * (f(x) - f(y)), 200 * (f(y) - f(z))


def de2000(c1, c2):
    L1, a1, b1 = lab(c1)
    L2, a2, b2 = lab(c2)
    C1, C2 = math.hypot(a1, b1), math.hypot(a2, b2)
    Cb = (C1 + C2) / 2
    G = 0.5 * (1 - math.sqrt(Cb ** 7 / (Cb ** 7 + 25 ** 7)))
    a1p, a2p = (1 + G) * a1, (1 + G) * a2
    C1p, C2p = math.hypot(a1p, b1), math.hypot(a2p, b2)
    h1p = math.degrees(math.atan2(b1, a1p)) % 360
    h2p = math.degrees(math.atan2(b2, a2p)) % 360
    dLp, dCp = L2 - L1, C2p - C1p
    dh = h2p - h1p
    if C1p * C2p == 0:
        dh = 0
    elif dh > 180:
        dh -= 360
    elif dh < -180:
        dh += 360
    dHp = 2 * math.sqrt(C1p * C2p) * math.sin(math.radians(dh / 2))
    Lbp, Cbp = (L1 + L2) / 2, (C1p + C2p) / 2
    if C1p * C2p == 0:
        hbp = h1p + h2p
    elif abs(h1p - h2p) <= 180:
        hbp = (h1p + h2p) / 2
    elif h1p + h2p < 360:
        hbp = (h1p + h2p + 360) / 2
    else:
        hbp = (h1p + h2p - 360) / 2
    T = (1 - 0.17 * math.cos(math.radians(hbp - 30)) + 0.24 * math.cos(math.radians(2 * hbp))
         + 0.32 * math.cos(math.radians(3 * hbp + 6)) - 0.20 * math.cos(math.radians(4 * hbp - 63)))
    dth = 30 * math.exp(-((hbp - 275) / 25) ** 2)
    RC = 2 * math.sqrt(Cbp ** 7 / (Cbp ** 7 + 25 ** 7))
    SL = 1 + 0.015 * (Lbp - 50) ** 2 / math.sqrt(20 + (Lbp - 50) ** 2)
    SC, SH = 1 + 0.045 * Cbp, 1 + 0.015 * Cbp * T
    RT = -math.sin(math.radians(2 * dth)) * RC
    return math.sqrt((dLp / SL) ** 2 + (dCp / SC) ** 2 + (dHp / SH) ** 2 + RT * (dCp / SC) * (dHp / SH))


# Machado, Oliveira and Fernandes (2009), severity 1.0, applied in linear RGB.
CVD = {
    "protan": [[0.152286, 1.052583, -0.204868], [0.114503, 0.786281, 0.099216], [-0.003882, -0.048116, 1.051998]],
    "deutan": [[0.367322, 0.860646, -0.227968], [0.280085, 0.672501, 0.047413], [-0.011820, 0.042940, 0.968881]],
    "tritan": [[1.255528, -0.076749, -0.178779], [-0.078411, 0.930809, 0.147602], [0.004733, 0.691367, 0.303900]],
}


def simulate(c, m):
    l = lin(c)
    return gam([sum(m[i][j] * l[j] for j in range(3)) for i in range(3)])


def worst_cvd(a, b):
    return min(de2000(simulate(a, m), simulate(b, m)) for m in CVD.values())


sys.path.insert(0, str(Path(__file__).resolve().parent))
import make_theme_table as table_gen  # noqa: E402


def palette():
    """Classic's roles: the themed ones on `AccentTheme` and the fixed state
    colours on `Palette`, each with a flag saying whether it is quiet."""
    text = (ROOT / "Core" / "DesignSystem.swift").read_text()
    roles = {}
    for name, ql, light, qd, dark in re.findall(
            r"var (\w+): Color\s*\{\s*Color\(lightHex: themed(Quiet)?\((0x\w+), in: self\), "
            r"darkHex: themed(Quiet)?\((0x\w+), in: self\)", text):
        roles[name] = {"light": int(light, 16), "dark": int(dark, 16), "quiet": bool(ql)}
    for name, light, dark in re.findall(r"static let (\w+)\s*=\s*Color\(lightHex: (0x\w+),\s*darkHex: (0x\w+)", text):
        roles[name] = {"light": int(light, 16), "dark": int(dark, 16), "fixed": True}
    # The muted mark colours: Classic's accent and soft, taken quietly.
    roles["mutedMark"] = {"light": 0x1B57E6, "dark": 0x7CA3FB, "quiet": True}
    roles["mutedMarkSoft"] = {"light": 0xDCE7FF, "dark": 0x1A2C5E, "quiet": True}
    return roles


def themed_palette(base, name, tables):
    """`base` as it renders in theme `name`, as RGB triples per scheme."""
    full, quiet = tables.get(name, ({}, {}))
    out = {}
    for role, v in base.items():
        out[role] = {}
        for sc in ("light", "dark"):
            h = v[sc]
            if not v.get("fixed"):
                h = (quiet if v.get("quiet") else full).get(h, h)
            out[role][sc] = hexrgb(f"{h:06X}")
    return out


def themes():
    text = (ROOT / "Models" / "Cosmetics.swift").read_text()
    body = text[text.index("enum AccentTheme"):]
    def block(prop):
        part = body[body.index(f"var {prop}: Color"):]
        part = part[:part.index("\n    }\n")]
        return {n: {"light": hexrgb(l), "dark": hexrgb(d)}
                for n, l, d in re.findall(r"case \.(\w+):\s+return Color\(lightHex: (0x\w+), darkHex: (0x\w+)\)", part)}
    return block("accent"), block("accentSoft")


def declared_near_states():
    text = (ROOT / "Models" / "Cosmetics.swift").read_text()
    body = text[text.index("var mutesMarks: Bool"):]
    body = body[:body.index("\n    }\n")]
    line = re.search(r"case ([^:]+): return true", body)
    return set(re.findall(r"\.(\w+)", line.group(1))) if line else set()


# Places that mark work. Each must use `markAccent`, which is what lets a theme
# near a state colour keep marking in the default blue.
MARKING = [
    ("Components/AnswerChoiceButton.swift", r"Palette\.accent\b"),
    ("Components/DeepBlueKit.swift", r"(isScore \? Palette\.(accent|meterLit)|0\.55\.\.<0\.8: .*Palette\.accentSoft)"),
    ("Views/Study/StudyView.swift", r"Meter\(value: next\.value\)"),
    ("Models/Domain.swift", r"case \.(medium|proficient): return Palette\.accent\b"),
    ("Views/MockExam/MockExamReviewView.swift", r"(65\.\.<85|0\.6\.\.<0\.85): return Palette\.accent\b"),
    ("Views/MockExam/MockExamsView.swift", r"(Palette\.accent\b|isLatest \? Palette\.meterLit)"),
    ("Views/MockExam/MockExamRunView.swift", r"(selections\[question\.id\] != nil \{ return Palette\.accent|glyph: \"checkmark\", label: \"Answered\")"),
    ("Views/Progress/ProgressDashboardView.swift", r"0\.6\.\.<0\.85: return Palette\.accent\b"),
    ("Views/Practice/PracticeSessionView.swift", r"0\.6\.\.<0\.85: return Palette\.accent\b"),
    ("Views/Roleplay/RoleplayDetailView.swift", r"case 4: return Palette\.accent\b"),
]


def marking_leaks():
    leaks = []
    for rel, pattern in MARKING:
        for line in (ROOT / rel).read_text().splitlines():
            # Both mute in the warm themes: `markFill` is `markAccent` there.
            if re.search(pattern, line) and not re.search(r"markAccent|markFill", line):
                leaks.append(f"{rel}: {line.strip()}")
    return leaks


def measure(p, sc, acc, soft):
    return {
        "on card": ratio(acc, p["card"][sc]),
        "on page": ratio(acc, p["canvas"][sc]),
        "on soft": ratio(acc, soft),
        "page ink on it": ratio(p["canvas"][sc], acc),
        "on chip": ratio(acc, p["cardSunken"][sc]),
        "vs emphasis": ratio(acc, p["emphasis"][sc]),
        "cvd emphasis": worst_cvd(acc, p["emphasis"][sc]),
        "soft step": ratio(soft, p["card"][sc]),
        **{f"dE {k}": de2000(acc, p[k][sc]) for k in ("success", "danger", "flame")},
        **{f"cvd {k}": worst_cvd(acc, p[k][sc]) for k in ("success", "danger", "flame")},
    }


def state_distance(c, p, sc):
    """Worst CIEDE2000 to a state colour, normal and colour-blind."""
    states = ("success", "danger", "flame")
    return (min(de2000(c, p[k][sc]) for k in states),
            min(worst_cvd(c, p[k][sc]) for k in states))


def main():
    if table_gen.render() != (ROOT / "Core" / "ThemeTable.swift").read_text():
        sys.exit("Core/ThemeTable.swift is out of date: run python3 Scripts/make_theme_table.py")
    base = palette()
    _, tables = table_gen.table()
    accents, softs = themes()
    if "deca" not in accents:
        sys.exit("no default (deca) theme found in AccentTheme")
    classic = themed_palette(base, "deca", tables)
    ref = {sc: measure(classic, sc, accents["deca"][sc], softs["deca"][sc]) for sc in ("light", "dark")}
    ref_emph = {sc: state_distance(classic["emphasis"][sc], classic, sc) for sc in ("light", "dark")}
    declared = declared_near_states()
    failures = [f"marks work with the theme accent: {leak}" for leak in marking_leaks()]
    for name in accents:
        p = themed_palette(base, name, tables)
        for sc in ("light", "dark"):
            m = measure(p, sc, accents[name][sc], softs[name][sc])
            floors = {"on card": 4.5, "on page": 4.5, "on soft": 4.5, "page ink on it": 4.5,
                      # 4.5, or the default's own figure where it ships below
                      # that (4.33 on a dark chip).
                      "on chip": min(4.5, ref[sc]["on chip"] - 0.05),
                      "soft step": 1.2 if sc == "dark" else 1.08}
            near = {"dE success": 20, "dE danger": 20, "dE flame": 20}
            worst_default = min(ref[sc][f"cvd {k}"] for k in ("success", "danger", "flame"))
            for k in ("success", "danger", "flame"):
                near[f"cvd {k}"] = worst_default - 0.5
            bad = [f"{k} {m[k]:.2f} < {v:.2f}" for k, v in floors.items() if m[k] < v]
            if m["vs emphasis"] < 1.6 and m["cvd emphasis"] < 20:
                bad.append(f"vs emphasis {m['vs emphasis']:.2f} and colour-blind {m['cvd emphasis']:.1f}")
            close = [f"{k} {m[k]:.2f} < {v:.2f}" for k, v in near.items() if m[k] < v]
            if close and name not in declared:
                bad += [c + " (undeclared)" for c in close]

            # Surfaces and text keep Classic's luminance, so its measurements stand.
            for role in ("canvas", "card", "cardRaised", "cardSunken", "stroke", "strokeStrong",
                         "textPrimary", "textSecondary", "textTertiary", "emphasis", "inactive", "dialTrack"):
                drift = ratio(p[role][sc], classic[role][sc])
                if drift > 1.02:
                    bad.append(f"{role} luminance drifts {drift:.3f} from Classic")

            # Emphasis follows the theme; it must not land on a state colour.
            e_de, e_cvd = state_distance(p["emphasis"][sc], p, sc)
            if e_de < 20 and e_cvd < ref_emph[sc][1] - 0.5:
                bad.append(f"emphasis near a state colour: dE {e_de:.1f}, colour-blind {e_cvd:.1f}")

            # A muted theme's marks: readable, apart from emphasis and the states.
            if name in declared:
                mk, mks = p["mutedMark"][sc], p["mutedMarkSoft"][sc]
                for label, value, floor in (("mark on card", ratio(mk, p["card"][sc]), 4.5),
                                            ("mark on its soft", ratio(mk, mks), 4.5),
                                            ("mark soft step", ratio(mks, p["card"][sc]), floors["soft step"])):
                    if value < floor:
                        bad.append(f"{label} {value:.2f} < {floor:.2f}")
                if ratio(mk, p["emphasis"][sc]) < 1.6 and worst_cvd(mk, p["emphasis"][sc]) < 20:
                    bad.append("mark too close to emphasis")
                k_de, k_cvd = state_distance(mk, p, sc)
                if k_de < 20 and k_cvd < worst_default - 0.5:
                    bad.append(f"mark near a state colour: dE {k_de:.1f}, colour-blind {k_cvd:.1f}")

            print(f"{name:7} {sc:5} card {m['on card']:.2f}  soft {m['on soft']:.2f}  vs emphasis {m['vs emphasis']:.2f}  "
                  f"dE s/d/f {m['dE success']:.0f}/{m['dE danger']:.0f}/{m['dE flame']:.0f}  "
                  f"colour-blind s/d/f {m['cvd success']:.0f}/{m['cvd danger']:.0f}/{m['cvd flame']:.0f}  "
                  f"emphasis to states {e_de:.0f}/{e_cvd:.0f}"
                  + ("  [muted marks]" if name in declared else "")
                  + ("" if not bad else "   FAIL: " + "; ".join(bad)))
            failures += [f"{name} ({sc}): {b}" for b in bad]
    if failures:
        print("\nFAILED")
        for f in failures:
            print(f"  - {f}")
        sys.exit(1)
    print(f"\nall {len(accents)} themes pass")


if __name__ == "__main__":
    main()
