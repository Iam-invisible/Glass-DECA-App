#!/usr/bin/env python3
"""Checks every Shop theme against the rules that once removed them.

Reads `AccentTheme.accent` / `accentSoft` from Cosmetics.swift and the palette
roles from DesignSystem.swift, so a change to either is measured, not assumed.
The default theme (`deca`) sets the bar wherever the app already ships below a
fixed floor, so no theme may be worse than the default on any check. Fails if,
in either scheme, a theme's accent:

- reads under 4.5:1 on a card, on the page, or on its own soft fill, or
  page-coloured ink reads under 4.5:1 on a filled accent;
- reads worse on a chip than the default does;
- sits under 1.6:1 from `emphasis` in luminance. Accent and emphasis mark
  different states (answered vs flagged, goal met vs in progress), and
  luminance is the one channel every kind of colour vision keeps;
- sits under CIEDE2000 20 from the correct, wrong or streak colour, or, under
  protan, deutan or tritan simulation, closer to one of them than the default's
  own worst case;
- has a soft fill that does not step off the card (1.08 light, 1.2 dark), which
  is what makes a selected row visible.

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


def palette():
    text = (ROOT / "Core" / "DesignSystem.swift").read_text()
    roles = {}
    for name, light, dark in re.findall(r"static let (\w+)\s*=\s*Color\(lightHex: (0x\w+),\s*darkHex: (0x\w+)", text):
        roles[name] = {"light": hexrgb(light), "dark": hexrgb(dark)}
    return roles


def themes():
    text = (ROOT / "Models" / "Cosmetics.swift").read_text()
    body = text[text.index("enum AccentTheme"):]
    def block(prop):
        part = body[body.index(f"var {prop}: Color"):]
        part = part[:part.index("\n    }\n")]
        return {n: {"light": hexrgb(l), "dark": hexrgb(d)}
                for n, l, d in re.findall(r"case \.(\w+):\s+return Color\(lightHex: (0x\w+), darkHex: (0x\w+)\)", part)}
    return block("accent"), block("accentSoft")


def measure(p, sc, acc, soft):
    return {
        "on card": ratio(acc, p["card"][sc]),
        "on page": ratio(acc, p["canvas"][sc]),
        "on soft": ratio(acc, soft),
        "page ink on it": ratio(p["canvas"][sc], acc),
        "on chip": ratio(acc, p["cardSunken"][sc]),
        "vs emphasis": ratio(acc, p["emphasis"][sc]),
        "soft step": ratio(soft, p["card"][sc]),
        **{f"dE {k}": de2000(acc, p[k][sc]) for k in ("success", "danger", "flame")},
        **{f"cvd {k}": worst_cvd(acc, p[k][sc]) for k in ("success", "danger", "flame")},
    }


def main():
    p = palette()
    accents, softs = themes()
    if "deca" not in accents:
        sys.exit("no default (deca) theme found in AccentTheme")
    base = {sc: measure(p, sc, accents["deca"][sc], softs["deca"][sc]) for sc in ("light", "dark")}
    failures = []
    for name in accents:
        for sc in ("light", "dark"):
            m = measure(p, sc, accents[name][sc], softs[name][sc])
            floors = {"on card": 4.5, "on page": 4.5, "on soft": 4.5, "page ink on it": 4.5,
                      "on chip": base[sc]["on chip"] - 0.05, "vs emphasis": 1.6,
                      "soft step": 1.2 if sc == "dark" else 1.08,
                      "dE success": 20, "dE danger": 20, "dE flame": 20}
            worst_default = min(base[sc][f"cvd {k}"] for k in ("success", "danger", "flame"))
            for k in ("success", "danger", "flame"):
                floors[f"cvd {k}"] = worst_default - 0.5
            bad = [f"{k} {m[k]:.2f} < {v:.2f}" for k, v in floors.items() if m[k] < v]
            print(f"{name:7} {sc:5} card {m['on card']:.2f}  soft {m['on soft']:.2f}  vs emphasis {m['vs emphasis']:.2f}  "
                  f"dE s/d/f {m['dE success']:.0f}/{m['dE danger']:.0f}/{m['dE flame']:.0f}  "
                  f"colour-blind s/d/f {m['cvd success']:.0f}/{m['cvd danger']:.0f}/{m['cvd flame']:.0f}"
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
