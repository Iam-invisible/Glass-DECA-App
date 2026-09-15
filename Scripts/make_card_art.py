from PIL import Image, ImageDraw, ImageFilter, ImageChops
import random, math
S = 1000

def blob_mask(cx, cy, r, wobble, seed, blur):
    m = Image.new("L", (S, S), 0)
    d = ImageDraw.Draw(m)
    rnd = random.Random(seed)
    offs = [rnd.uniform(1 - wobble, 1 + wobble) for _ in range(5)]
    pts = []
    for i in range(120):
        a = 2 * math.pi * i / 120
        k = 1.0
        for h, o in enumerate(offs, start=1):
            k += (o - 1) * math.cos(a * h + seed) / h
        pts.append((cx * S + math.cos(a) * r * S * k, cy * S + math.sin(a) * r * S * k))
    d.polygon(pts, fill=255)
    return m.filter(ImageFilter.GaussianBlur(blur * S))

def make(name, ground, dark_forms, lights):
    im = Image.new("RGB", (S, S), ground)
    # dark masses first, composited normally
    for (cx, cy, r, col, blur, wob, seed) in dark_forms:
        layer = Image.new("RGB", (S, S), col)
        im = Image.composite(layer, im, blob_mask(cx, cy, r, wob, seed, blur))
    # light blooms added, so they actually glow instead of averaging out
    for (cx, cy, r, col, blur, wob, seed) in lights:
        layer = Image.new("RGB", (S, S), (0, 0, 0))
        tint = Image.new("RGB", (S, S), col)
        layer = Image.composite(tint, layer, blob_mask(cx, cy, r, wob, seed, blur))
        im = ImageChops.add(im, layer, scale=1.0)
    im = im.filter(ImageFilter.GaussianBlur(0.008 * S))
    n = Image.effect_noise((S, S), 16).convert("RGB")
    im = Image.blend(im, n, 0.045)
    im.resize((600, 600), Image.LANCZOS).save(name, optimize=True)
    print("wrote", name)

# Both cards are now cut from the five supplied colours. There is no warm half
# of the pair any more — gold is not in the palette — so the two are told apart
# by *depth* rather than by hue: one sinks toward `deep`, one rises toward
# `sky`. That is a weaker separation than blue-against-gold and it is the
# honest cost of the constraint.
#
# The bloom values sit well past the UI accent on purpose. These are additive
# blooms seen through a near-black ground; composited at the accent's own value
# they came out near-black (see the additive path in `make`).

SKY   = (97, 161, 215)
ROYAL = (42, 113, 185)
DEEP  = (15, 72, 124)
BLACK = (0, 0, 0)

# First attempt used the same three blooms in both and only moved them about:
# mean RGB came out (31.6, 68.6, 98.3) against (31.0, 68.1, 98.4) and the median
# luminances within 3 levels. That is one image printed twice. The separation
# has to be built in — deep never reaches for `sky`, and sky leads with it.

# Deep — the quieter half. `deep` and `royal` only, small and low.
make("art-deep.png", (3, 8, 14),
     dark_forms=[(0.34, 0.74, 0.46, (1, 4, 8), 0.055, 0.34, 7),
                 (0.30, 0.46, 0.22, (5, 18, 34), 0.05, 0.42, 19)],
     lights=[(0.68, 0.32, 0.24, DEEP, 0.085, 0.30, 3),
             (0.78, 0.22, 0.12, ROYAL, 0.06, 0.34, 11),
             (0.50, 0.54, 0.10, DEEP, 0.05, 0.4, 31)])

# Sky — the brighter half, and the one carrying the streak now that it cannot
# be warm. `royal` leads and `sky` is the hot core, small.
#
# Took three passes. Same blooms moved about: median L 29.8 against deep's 26.9,
# which is one image printed twice. `sky` leading at r=0.24/0.20: median 65.7,
# top decile 225.6 — on device a pale wash with the label floating on it rather
# than a card with light in it. Landed at median 38.0 / top decile 180.5 against
# deep's 15.2 / 72.9, so 2.51x and 2.48x. Roughly 2.5x reads as a pair; 4.3x
# reads as a blown exposure and 1.1x reads as a mistake.
make("art-sky.png", (6, 17, 29),
     dark_forms=[(0.74, 0.80, 0.40, (3, 10, 19), 0.055, 0.36, 23)],
     lights=[(0.34, 0.28, 0.35, ROYAL, 0.085, 0.32, 5),
             (0.27, 0.21, 0.17, SKY, 0.055, 0.36, 13),
             (0.62, 0.44, 0.15, ROYAL, 0.05, 0.42, 29)])
