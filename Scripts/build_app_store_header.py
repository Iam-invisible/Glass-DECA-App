#!/usr/bin/env python3
"""Build the Glass wordmark and optical-lens App Store header."""

from pathlib import Path

import numpy as np
from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageFont


ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "AppStoreHeader"
W, H = 3840, 1646


def glow_ellipse(canvas, box, color, blur, opacity):
    layer = Image.new("RGBA", (W, H))
    draw = ImageDraw.Draw(layer)
    draw.ellipse(box, fill=(*color, opacity))
    canvas.alpha_composite(layer.filter(ImageFilter.GaussianBlur(blur)))


def glow_line(canvas, points, color, width, blur, opacity):
    layer = Image.new("RGBA", (W, H))
    ImageDraw.Draw(layer).line(points, fill=(*color, opacity), width=width, joint="curve")
    canvas.alpha_composite(layer.filter(ImageFilter.GaussianBlur(blur)))


def high_resolution_wordmark():
    """Render the Instrument Serif letters at full banner resolution."""
    font_path = ROOT / "LCVI DECA Study App/Fonts/InstrumentSerif-Regular.ttf"
    font = ImageFont.truetype(str(font_path), 1800)
    bbox = font.getbbox("Glass")
    mask = Image.new("L", (bbox[2] - bbox[0] + 100, bbox[3] - bbox[1] + 100))
    ImageDraw.Draw(mask).text((50 - bbox[0], 50 - bbox[1]), "Glass", font=font, fill=255)
    mask = mask.crop(mask.getbbox())
    mask = mask.resize((2090, 947), Image.Resampling.LANCZOS)
    # Leave room for the glass bevel around the extreme top and bottom curves.
    padded = Image.new("L", (2190, 1047))
    padded.paste(mask, (50, 50))
    mask = padded
    mw, mh = mask.size

    outer = ImageChops.subtract(mask.filter(ImageFilter.MaxFilter(11)), mask)
    rim = ImageChops.subtract(mask, mask.filter(ImageFilter.MinFilter(13)))
    upper = ImageChops.subtract(mask, ImageChops.offset(mask, 7, 9))
    lower = ImageChops.subtract(mask, ImageChops.offset(mask, -6, -9))

    y, x = np.mgrid[0:mh, 0:mw].astype(np.float32)
    t = y / max(mh - 1, 1)
    shimmer = 12 * np.exp(-((t - .20) / .16) ** 2)
    shine = 8 * np.exp(-(((x - mw * .28) / (mw * .36)) ** 2 +
                        ((y - mh * .25) / (mh * .55)) ** 2))
    base = np.stack([
        210 + 33 * (1 - t) + shimmer + shine,
        225 + 28 * (1 - t) + shimmer + shine,
        239 + 15 * (1 - t) + shimmer + shine,
        np.asarray(mask, dtype=np.float32) * .99,
    ], axis=-1)
    # Keep the original icon's pearly reflections while drawing its edges afresh.
    source = Image.open(ROOT / "Glass-Colorways/Instrument-Rainbow.icon/Assets/GlassWordmark.png").convert("RGBA")
    source = source.crop(source.getchannel("A").getbbox()).resize((2090, 947), Image.Resampling.LANCZOS)
    source_padded = Image.new("RGBA", (mw, mh))
    source_padded.paste(source, (50, 50))
    source = source_padded
    source_pixels = np.asarray(source, dtype=np.float32)
    reflection = np.clip((source_pixels[..., 3:4] - 30) / 180, 0, 1) * .75
    base[..., :3] = base[..., :3] * (1 - reflection) + source_pixels[..., :3] * reflection
    base = base.clip(0, 255).astype(np.uint8)
    letters = Image.fromarray(base, "RGBA")

    def tint(alpha, rgb, opacity):
        layer = Image.new("RGBA", (mw, mh), (*rgb, 0))
        layer.putalpha(alpha.point(lambda a: round(a * opacity / 255)))
        return layer

    result = Image.new("RGBA", (mw, mh))
    result.alpha_composite(tint(outer, (62, 154, 239), 155))
    result.alpha_composite(letters)
    result.alpha_composite(tint(rim, (109, 165, 210), 65))
    result.alpha_composite(tint(lower, (68, 126, 186), 70))
    result.alpha_composite(tint(upper, (252, 255, 255), 226))
    return result


def main():
    OUT.mkdir(exist_ok=True)
    yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)
    # A quiet blue-black stage, illuminated where the glass catches light.
    core = np.exp(-(((xx - 1910) / 1410) ** 2 + ((yy - 770) / 820) ** 2) * 1.35)
    cobalt = np.exp(-(((xx - 2440) / 1020) ** 2 + ((yy - 300) / 710) ** 2) * 1.6)
    teal = np.exp(-(((xx - 920) / 850) ** 2 + ((yy - 1230) / 540) ** 2) * 1.8)
    floor = np.exp(-((yy - 1530) / 310) ** 2) * np.exp(-((xx - 1900) / 1700) ** 2)
    grain = np.random.default_rng(27).normal(0, .75, (H, W)).astype(np.float32)
    bg = np.stack([
        5 + 10 * core + 2 * cobalt + 2 * teal + 4 * floor + grain,
        9 + 19 * core + 15 * cobalt + 15 * teal + 11 * floor + grain,
        17 + 35 * core + 33 * cobalt + 29 * teal + 25 * floor + grain,
    ], axis=-1).clip(0, 255).astype(np.uint8)
    canvas = Image.fromarray(bg, "RGB").convert("RGBA")

    # One optical lens sits behind the mark, with white light splitting gently
    # into ice blue and periwinkle at its rim.
    glow_ellipse(canvas, (760, 150, 3100, 1510), (35, 100, 222), 220, 74)
    glow_ellipse(canvas, (1350, 390, 2510, 1250), (77, 159, 246), 220, 39)
    glow_ellipse(canvas, (650, 280, 1190, 760), (103, 119, 229), 150, 48)
    glow_ellipse(canvas, (2660, 900, 3240, 1450), (42, 181, 229), 165, 40)
    glow_line(canvas, [(710, 1260), (1330, 1070), (2620, 590), (3180, 350)],
              (88, 164, 255), 30, 105, 75)
    glow_line(canvas, [(800, 1280), (1480, 1060), (2550, 640), (3070, 420)],
              (181, 225, 255), 4, 38, 64)

    lens_glow = Image.new("RGBA", (W, H))
    lg = ImageDraw.Draw(lens_glow)
    lens_box = (655, 115, 3185, 1530)
    lg.ellipse(lens_box, outline=(69, 145, 240, 57), width=20)
    lg.arc(lens_box, 187, 333, fill=(91, 166, 255, 105), width=26)
    lg.arc(lens_box, 5, 173, fill=(49, 121, 214, 86), width=23)
    canvas.alpha_composite(lens_glow.filter(ImageFilter.GaussianBlur(60)))

    lens = Image.new("RGBA", (W, H))
    ld = ImageDraw.Draw(lens)
    ld.ellipse(lens_box, outline=(93, 162, 247, 28), width=3)
    ld.arc(lens_box, 195, 333, fill=(134, 193, 255, 43), width=4)
    ld.arc(lens_box, 15, 154, fill=(76, 152, 235, 31), width=4)
    ld.ellipse((687, 142, 3153, 1503), outline=(145, 201, 255, 14), width=2)
    ld.arc((687, 142, 3153, 1503), 215, 315, fill=(229, 248, 255, 48), width=2)
    ld.arc((687, 142, 3153, 1503), 24, 126, fill=(117, 190, 254, 33), width=2)
    canvas.alpha_composite(lens)

    # Two restrained glints make the lens feel refractive without adding UI.
    glints = Image.new("RGBA", (W, H))
    gd = ImageDraw.Draw(glints)
    gd.line((884, 390, 1144, 390), fill=(203, 236, 255, 72), width=4)
    gd.line((1014, 314, 1014, 466), fill=(203, 236, 255, 55), width=3)
    gd.line((2840, 1284, 3040, 1284), fill=(135, 190, 255, 56), width=3)
    canvas.alpha_composite(glints.filter(ImageFilter.GaussianBlur(5)))

    wordmark = high_resolution_wordmark()
    wordmark.save(OUT / "Glass-Wordmark-HiRes.png", optimize=True)
    x, y = (W - wordmark.width) // 2, (H - wordmark.height) // 2 - 8
    alpha = wordmark.getchannel("A")

    # The outer bloom is wide and soft; the original glass artwork remains sharp.
    for radius, strength, color in [(108, 35, (35, 109, 249)),
                                    (45, 45, (83, 165, 255)),
                                    (13, 38, (185, 223, 255))]:
        bloom = Image.new("RGBA", (W, H))
        tinted = Image.new("RGBA", wordmark.size, (*color, 0))
        tinted.putalpha(alpha.point(lambda a: round(a * strength / 255)))
        bloom.alpha_composite(tinted, (x, y))
        canvas.alpha_composite(bloom.filter(ImageFilter.GaussianBlur(radius)))
    canvas.alpha_composite(wordmark, (x, y))

    output = OUT / "Glass-App-Store-Header-Prism-3840x1646.png"
    canvas.convert("RGB").save(output, optimize=True)
    preview = canvas.convert("RGB")
    preview.thumbnail((1600, 686), Image.Resampling.LANCZOS)
    preview.save(OUT / "Glass-App-Store-Header-Prism-Preview.png", optimize=True)
    print(output)


if __name__ == "__main__":
    main()
