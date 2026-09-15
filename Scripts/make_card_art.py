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

# Warm — a dark form with a coral/cream bloom rising behind it.
make("art-warm.png", (22, 15, 13),
     dark_forms=[(0.34, 0.74, 0.44, (10, 7, 6), 0.055, 0.34, 7),
                 (0.30, 0.46, 0.20, (44, 24, 20), 0.05, 0.42, 19)],
     lights=[(0.66, 0.30, 0.34, (150, 74, 52), 0.085, 0.30, 3),
             (0.76, 0.20, 0.17, (176, 122, 96), 0.06, 0.34, 11),
             (0.52, 0.52, 0.12, (96, 44, 32), 0.05, 0.4, 31)])

# Cool — pale light off a violet form.
make("art-cool.png", (15, 15, 21),
     dark_forms=[(0.70, 0.78, 0.42, (8, 8, 13), 0.055, 0.36, 23)],
     lights=[(0.36, 0.30, 0.32, (78, 74, 150), 0.085, 0.32, 5),
             (0.28, 0.22, 0.16, (150, 152, 198), 0.055, 0.36, 13),
             (0.62, 0.44, 0.13, (60, 56, 112), 0.05, 0.42, 29)])
