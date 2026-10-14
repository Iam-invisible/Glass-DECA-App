#!/usr/bin/env python3
"""Render the layered Glass app icon and its iOS appearance variants."""

from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter


ROOT = Path(__file__).resolve().parents[1]
COMPOSER = ROOT / "Glass.icon" / "Assets"
APP_ICONS = ROOT / "LCVI DECA Study App" / "Assets.xcassets" / "AppIcon.appiconset"
SIZE = 1024
SCALE = 3


def mask(draw_shape):
    image = Image.new("L", (SIZE * SCALE, SIZE * SCALE))
    draw_shape(ImageDraw.Draw(image))
    return image.resize((SIZE, SIZE), Image.Resampling.LANCZOS)


def points(values):
    return [(round(x * SCALE), round(y * SCALE)) for x, y in values]


def background(dark=False):
    y, x = np.mgrid[0:SIZE, 0:SIZE].astype(np.float32)
    radial = np.exp(-(((x - 517) / 440) ** 2 + ((y - 473) / 450) ** 2) * 1.65)
    upper = np.exp(-(((x - 262) / 470) ** 2 + ((y - 187) / 300) ** 2) * 2.5)
    lower = np.exp(-(((x - 805) / 330) ** 2 + ((y - 819) / 340) ** 2) * 2.2)
    base = np.array((3, 9, 22) if dark else (5, 13, 29), dtype=np.float32)
    rgb = (
        base
        + radial[..., None] * np.array((16, 39, 67), dtype=np.float32)
        + upper[..., None] * np.array((4, 20, 39), dtype=np.float32)
        + lower[..., None] * np.array((6, 11, 26), dtype=np.float32)
    )
    return Image.fromarray(np.uint8(np.clip(rgb, 0, 255)), "RGB").convert("RGBA")


def glyph_mask():
    def draw(d):
        outer = [(355, 190), (637, 190), (804, 357), (804, 667),
                 (637, 834), (355, 834), (188, 667), (188, 357)]
        inner = [(398, 303), (594, 303), (691, 400), (691, 624),
                 (594, 721), (398, 721), (301, 624), (301, 400)]
        d.polygon(points(outer), fill=255)
        d.polygon(points(inner), fill=0)
        # Opening on the right makes the octagonal pane read as a G.
        d.polygon(points([(684, 391), (835, 391), (835, 504), (684, 504)]), fill=0)
        # A broad, single crossbar remains legible at notification size.
        d.rounded_rectangle((495 * SCALE, 508 * SCALE, 804 * SCALE, 618 * SCALE),
                            radius=18 * SCALE, fill=255)
        d.rectangle((760 * SCALE, 508 * SCALE, 804 * SCALE, 618 * SCALE), fill=255)

    return mask(draw)


def mark(dark=False):
    shape = glyph_mask()
    y, x = np.mgrid[0:SIZE, 0:SIZE].astype(np.float32)
    top = np.clip((820 - y) / 670, 0, 1)
    left = np.clip((820 - x) / 700, 0, 1)
    shine = np.exp(-(((x - 358) / 305) ** 2 + ((y - 272) / 290) ** 2) * 1.5)
    color = (
        np.array((73, 151, 202), dtype=np.float32)
        + top[..., None] * np.array((90, 87, 55), dtype=np.float32)
        + left[..., None] * np.array((10, 14, 23), dtype=np.float32)
        + shine[..., None] * np.array((51, 27, 18), dtype=np.float32)
    )
    if dark:
        color += np.array((9, 10, 10), dtype=np.float32)
    rgba = np.dstack((np.uint8(np.clip(color, 0, 255)), np.asarray(shape)))
    layer = Image.fromarray(rgba, "RGBA")

    # Bright bevels are intentionally broad enough to survive reduction.
    bevel = Image.new("RGBA", (SIZE * SCALE, SIZE * SCALE))
    d = ImageDraw.Draw(bevel)
    d.line(points([(358, 208), (626, 208), (776, 359)]),
           fill=(228, 251, 255, 175), width=11 * SCALE, joint="curve")
    d.line(points([(206, 371), (206, 654), (364, 812)]),
           fill=(181, 233, 255, 150), width=10 * SCALE, joint="curve")
    d.line(points([(367, 818), (629, 818), (780, 664)]),
           fill=(37, 138, 206, 145), width=12 * SCALE, joint="curve")
    d.line(points([(510, 526), (781, 526)]),
           fill=(230, 253, 255, 155), width=8 * SCALE, joint="curve")
    bevel = bevel.resize((SIZE, SIZE), Image.Resampling.LANCZOS)
    clipped = Image.new("RGBA", (SIZE, SIZE))
    clipped.paste(bevel, mask=Image.fromarray(
        np.uint8(np.asarray(shape, dtype=np.float32) * np.asarray(bevel.getchannel("A")) / 255)
    ))
    layer = Image.alpha_composite(layer, clipped)

    # A tiny electric facet gives the mark a distinct focal point.
    facet = mask(lambda d: d.polygon(points([
        (684, 539), (783, 539), (783, 588), (733, 588)
    ]), fill=255))
    accent = Image.new("RGBA", (SIZE, SIZE), (53, 231, 240, 0))
    accent.putalpha(facet.point(lambda p: int(p * 0.54)))
    return Image.alpha_composite(layer, accent)


def render(dark=False):
    bg = background(dark)
    glyph = mark(dark)
    halo = glyph.getchannel("A").filter(ImageFilter.GaussianBlur(50))
    glow = Image.new("RGBA", (SIZE, SIZE), (42, 174, 241, 0))
    glow.putalpha(halo.point(lambda p: int(p * (0.36 if dark else 0.27))))
    composed = Image.alpha_composite(bg, glow)
    composed = Image.alpha_composite(composed, glyph)
    return bg, Image.alpha_composite(glow, glyph), composed.convert("RGB")


def tinted():
    y, x = np.mgrid[0:SIZE, 0:SIZE].astype(np.float32)
    light = np.exp(-(((x - 512) / 410) ** 2 + ((y - 512) / 410) ** 2) * 2.0)
    base = np.uint8(np.clip(7 + 28 * light, 0, 255))
    rgb = np.repeat(base[..., None], 3, axis=2)
    image = Image.fromarray(rgb, "RGB")
    white = Image.new("RGB", (SIZE, SIZE), (245, 245, 245))
    image.paste(white, mask=glyph_mask())
    return image


def contact_sheet(light, dark, mono):
    canvas = Image.new("RGB", (900, 420), (241, 243, 247))
    d = ImageDraw.Draw(canvas)
    for index, (title, icon) in enumerate((
        ("Default", light), ("Dark", dark), ("Tinted", mono)
    )):
        x = 30 + index * 290
        canvas.paste(icon.resize((238, 238), Image.Resampling.LANCZOS), (x, 36))
        d.text((x, 292), title, fill=(27, 39, 55))
        tiny = icon.resize((64, 64), Image.Resampling.LANCZOS)
        canvas.paste(tiny, (x + 87, 310))
    preview = ROOT / "GeneratedAssets" / "GlassIconPreview.png"
    preview.parent.mkdir(parents=True, exist_ok=True)
    canvas.save(preview)


def main():
    COMPOSER.mkdir(parents=True, exist_ok=True)
    APP_ICONS.mkdir(parents=True, exist_ok=True)
    bg, front, light_icon = render()
    _, _, dark_icon = render(True)
    mono_icon = tinted()
    bg.save(COMPOSER / "Background.png")
    front.save(COMPOSER / "GlassMark.png")
    light_icon.save(APP_ICONS / "AppIcon.png")
    dark_icon.save(APP_ICONS / "AppIconDark.png")
    mono_icon.save(APP_ICONS / "AppIconTinted.png")
    contact_sheet(light_icon, dark_icon, mono_icon)


if __name__ == "__main__":
    main()
