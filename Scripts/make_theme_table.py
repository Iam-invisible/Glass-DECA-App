#!/usr/bin/env python3
"""Builds `Core/ThemeTable.swift`: every palette blue, turned to each theme.

A theme used to recolour the accent and nothing else, so a red theme was a red
button on blue cards, blue text, blue flags and a blue coin. Now every colour
the app wraps in `themed(0x…)` or `themedQuiet(0x…)` is rotated here to the
theme's hue.

**Luminance is held exactly**, which is what lets one set of measurements
serve ten themes. Each colour is taken to OKLCH, its hue turned by the same
amount the theme's accent is turned from the default's, and its lightness then
solved so its WCAG relative luminance matches the original to within a
rounding step. Every contrast ratio in §5a is a ratio of luminances, so every
figure measured on the default carries over to every theme unchanged. Where a
turned colour falls outside sRGB its chroma is reduced until it fits, never its
lightness.

`themedQuiet` is for the colours that mark a state of their own — `emphasis`
(flags, bookmarks, freezes, the rarer badges), the coin, and the muted marks.
In a theme whose hue sits on correct, wrong or the streak flame
(`AccentTheme.mutesMarks`) those become slate, a cool grey, so a flag in the
red theme is never wrong-answer red and a score is never a grade's colour.
Everywhere else quiet and full are the same.

Monotone takes chroma to zero for everything: the old neutral greys.

Run from the repo root after adding a `themed(…)` colour:

    python3 Scripts/make_theme_table.py          # writes the Swift
    python3 Scripts/make_theme_table.py --check  # fails if it is out of date
"""

import math
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent / "LCVI DECA Study App"
OUT = ROOT / "Core" / "ThemeTable.swift"

# What a quiet colour becomes in a muted theme: slate, which is Classic's own
# hue with nearly all its colour taken out. Scanned rather than picked: in the
# red and yellow themes' light mode no grey and no warm hue at royal's
# luminance keeps `emphasis` 1.6:1 or CIEDE2000 20 (colour-blind) from the
# accent while staying off the state colours, and only cool hues from about
# 210 to 330 do. A cool grey at 0.03 passes in all four themes, both schemes.
QUIET_HUE = 250.0
QUIET_CHROMA = 0.03


# MARK: colour math

def hexrgb(h):
    return [((h >> 16) & 255) / 255, ((h >> 8) & 255) / 255, (h & 255) / 255]


def rgbhex(c):
    r, g, b = (max(0, min(255, round(x * 255))) for x in c)
    return (r << 16) | (g << 8) | b


def lin(c):
    return [x / 12.92 if x <= 0.04045 else ((x + 0.055) / 1.055) ** 2.4 for x in c]


def gam(l):
    return [12.92 * x if x <= 0.0031308 else 1.055 * x ** (1 / 2.4) - 0.055 for x in l]


def lum_lin(l):
    return 0.2126 * l[0] + 0.7152 * l[1] + 0.0722 * l[2]


def lum(c):
    return lum_lin(lin(c))


def to_oklab(c):
    r, g, b = lin(c)
    l = 0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * b
    m = 0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b
    s = 0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b
    l, m, s = (math.copysign(abs(v) ** (1 / 3), v) for v in (l, m, s))
    return (0.2104542553 * l + 0.7936177850 * m - 0.0040720468 * s,
            1.9779984951 * l - 2.4285922050 * m + 0.4505937099 * s,
            0.0259040371 * l + 0.7827717662 * m - 0.8086757660 * s)


def oklab_lin(L, a, b):
    l = (L + 0.3963377774 * a + 0.2158037573 * b) ** 3
    m = (L - 0.1055613458 * a - 0.0638541728 * b) ** 3
    s = (L - 0.0894841775 * a - 1.2914855480 * b) ** 3
    return [4.0767416621 * l - 3.3077115913 * m + 0.2309699292 * s,
            -1.2684380046 * l + 2.6097574011 * m - 0.3413193965 * s,
            -0.0041960863 * l - 0.7034186147 * m + 1.7076146010 * s]


def to_lch(c):
    L, a, b = to_oklab(c)
    return L, math.hypot(a, b), math.degrees(math.atan2(b, a)) % 360


def lch_lin(L, C, h):
    return oklab_lin(L, C * math.cos(math.radians(h)), C * math.sin(math.radians(h)))


def in_gamut(l, eps=1e-6):
    return all(-eps <= x <= 1 + eps for x in l)


def solve(target, C, h):
    """The lightness at which (C, h) has luminance `target`, or None."""
    lo, hi = 0.0, 1.0
    for _ in range(60):
        mid = (lo + hi) / 2
        if lum_lin([max(0, x) for x in lch_lin(mid, C, h)]) < target:
            lo = mid
        else:
            hi = mid
    L = (lo + hi) / 2
    return L if in_gamut(lch_lin(L, C, h)) else None


def turn(hex_value, delta, chroma_cap=None, hue=None):
    """`hex_value` with its hue turned by `delta`, or set to `hue`, at the same
    luminance."""
    src = hexrgb(hex_value)
    target = lum(src)
    L, C, h = to_lch(src)
    if C < 1e-4 and chroma_cap is None:
        return hex_value            # a neutral has no hue to turn
    if chroma_cap is not None:
        C = min(C, chroma_cap)
    h = hue if hue is not None else (h + delta) % 360
    if C < 1e-4:
        L = solve(target, 0, h)
        return rgbhex(gam(lch_lin(L, 0, h)))
    # Largest chroma, up to the source's, that fits sRGB at this luminance.
    if solve(target, C, h) is None:
        lo, hi = 0.0, C
        for _ in range(40):
            mid = (lo + hi) / 2
            if solve(target, mid, h) is None:
                hi = mid
            else:
                lo = mid
        C = lo
    L = solve(target, C, h)
    out = rgbhex(gam([min(1, max(0, x)) for x in lch_lin(L, C, h)]))
    return out


# MARK: themes, read from the Swift

def swift_themes():
    text = (ROOT / "Models" / "Cosmetics.swift").read_text()
    body = text[text.index("enum AccentTheme"):]
    cases = re.search(r"case (deca[^\n]+)", body).group(1)
    names = [n.strip() for n in cases.split(",")]
    part = body[body.index("var accent: Color"):]
    part = part[:part.index("\n    }\n")]
    accents = {n: int(l, 16) for n, l, _ in
               re.findall(r"case \.(\w+):\s+return Color\(lightHex: (0x\w+), darkHex: (0x\w+)\)", part)}
    muted = body[body.index("var mutesMarks: Bool"):]
    muted = muted[:muted.index("\n    }\n")]
    line = re.search(r"case ([^:]+): return true", muted)
    mutes = set(re.findall(r"\.(\w+)", line.group(1))) if line else set()
    return names, accents, mutes


def used_hexes():
    full, quiet = set(), set()
    for path in ROOT.rglob("*.swift"):
        if path == OUT:
            continue
        text = path.read_text()
        for q, h in re.findall(r"\bthemed(Quiet)?\((0x[0-9A-Fa-f]{6})[,)]", text):
            (quiet if q else full).add(int(h, 16))
    return sorted(full), sorted(quiet)


def table():
    names, accents, mutes = swift_themes()
    full, quiet = used_hexes()
    base_h = to_lch(hexrgb(accents["deca"]))[2]
    out = {}
    for name in names:
        if name == "deca":
            continue
        mono = name == "mono"
        delta = 0 if mono else to_lch(hexrgb(accents[name]))[2] - base_h
        cap = 0.0 if mono else None
        f = {h: turn(h, delta, cap) for h in full}
        if mono:
            q = {h: turn(h, 0, 0.0) for h in quiet}
        elif name in mutes:
            q = {h: turn(h, 0, QUIET_CHROMA, QUIET_HUE) for h in quiet}
        else:
            q = {h: turn(h, delta, None) for h in quiet}
        out[name] = (f, q)
    return names, out


def render():
    names, out = table()
    themes = [n for n in names if n != "deca"]
    lines = [
        "//",
        "//  ThemeTable.swift",
        "//  LCVI DECA Study App",
        "//",
        "//  GENERATED by Scripts/make_theme_table.py. Do not edit by hand.",
        "//  Every `themed(0x…)` and `themedQuiet(0x…)` colour in the app, turned",
        "//  to each theme's hue at the same luminance. Classic is the source and",
        "//  has no entries. Each table is a `static let`, built once, because",
        "//  every palette role looks one up on every read.",
        "//",
        "",
        "enum ThemeTable {",
    ]
    for label in ("full", "quiet"):
        lines += [
            f"    static func {label}(_ theme: AccentTheme) -> [UInt32: UInt32] {{",
            "        switch theme {",
            "        case .deca: return [:]",
        ]
        lines += [f"        case .{n}: return {label}{n[0].upper() + n[1:]}" for n in themes]
        lines += ["        }", "    }", ""]
    for which, label in ((0, "full"), (1, "quiet")):
        for n in themes:
            d = out[n][which]
            items = [f"0x{k:06X}: 0x{v:06X}" for k, v in sorted(d.items())]
            lines.append(f"    private static let {label}{n[0].upper() + n[1:]}: [UInt32: UInt32] = [")
            if items:
                for i in range(0, len(items), 4):
                    lines.append("        " + ", ".join(items[i:i + 4]) + ",")
            else:
                lines.append("        :")
            lines.append("    ]")
    lines += ["}", ""]
    return "\n".join(lines)


def main():
    text = render()
    if "--check" in sys.argv:
        if not OUT.exists() or OUT.read_text() != text:
            sys.exit("Core/ThemeTable.swift is out of date: run python3 Scripts/make_theme_table.py")
        print("theme table up to date")
        return
    OUT.write_text(text)
    print(f"wrote {OUT.relative_to(ROOT.parent)}")


if __name__ == "__main__":
    main()
