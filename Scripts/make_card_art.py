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

# Blue — a dark form with DECA's royal blue rising behind it. The blue is
# pushed well past the UI accent because these are additive blooms seen through
# a dark ground; at the accent's own value they came out near-black.
make("art-warm.png", (11, 13, 22),
     dark_forms=[(0.34, 0.74, 0.44, (6, 7, 12), 0.055, 0.34, 7),
                 (0.30, 0.46, 0.20, (18, 26, 52), 0.05, 0.42, 19)],
     lights=[(0.66, 0.30, 0.34, (40, 86, 178), 0.085, 0.30, 3),
             (0.76, 0.20, 0.17, (120, 160, 230), 0.06, 0.34, 11),
             (0.52, 0.52, 0.12, (28, 58, 128), 0.05, 0.4, 31)])

# Gold — the second card's temper, carrying the other half of the pair.
make("art-cool.png", (20, 16, 8), 
     dark_forms=[(0.70, 0.78, 0.42, (12, 9, 4), 0.055, 0.36, 23)],
     lights=[(0.36, 0.30, 0.32, (150, 108, 20), 0.085, 0.32, 5),
             (0.28, 0.22, 0.16, (224, 180, 70), 0.055, 0.36, 13),
             (0.62, 0.44, 0.13, (110, 78, 14), 0.05, 0.42, 29)])
