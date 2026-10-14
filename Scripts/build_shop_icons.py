#!/usr/bin/env python3
"""Render the Icon Composer colorways into iOS app and Shop icon assets."""

from pathlib import Path
import json

import numpy as np
from PIL import Image, ImageDraw, ImageFont, ImageOps


ROOT = Path(__file__).resolve().parents[1]
SOURCE = ROOT / "Glass-Colorways"
APP = ROOT / "LCVI DECA Study App"
PRIMARY = APP / "Assets.xcassets" / "AppIcon.appiconset"
SIZE = 1024
COLORS = ("Ruby", "Amber", "Emerald", "Teal", "Blue", "Violet", "Rainbow")


def rgb_stop(value: str) -> np.ndarray:
    space, channels = value.split(":", 1)
    if space != "display-p3":
        raise ValueError(f"Unexpected Icon Composer colour: {value}")
    rgba = [float(channel) for channel in channels.split(",")]
    if len(rgba) != 4 or rgba[3] != 1:
        raise ValueError(f"Expected an opaque background: {value}")
    # These packages use neutral black and grey, which have the same component
    # values in Display P3 and sRGB.
    if len(set(rgba[:3])) != 1:
        raise ValueError(f"Background conversion needs updating for {value}")
    return np.rint(np.array(rgba[:3]) * 255).astype("uint8")


def render(package_name: str, *, include_glow: bool = True) -> Image.Image:
    package = SOURCE / f"{package_name}.icon"
    data = json.loads((package / "icon.json").read_text())
    stops = data["fill-specializations"][0]["value"]["linear-gradient"]
    if len(stops) != 2:
        raise ValueError(f"Expected two gradient stops in {package_name}")
    top, bottom = (rgb_stop(value).astype("float32") for value in stops)
    progress = np.linspace(0, 1, SIZE, dtype="float32")[:, None, None]
    background = np.rint(top * (1 - progress) + bottom * progress)
    background = np.broadcast_to(background, (SIZE, SIZE, 3)).astype("uint8").copy()
    image = Image.fromarray(background, "RGB").convert("RGBA")

    for group in data["groups"]:
        for layer in group["layers"]:
            if not include_glow and layer["image-name"] == "RainbowGlow.png":
                continue
            position = layer["position"]
            if position["scale"] != 1 or position["translation-in-points"] != [0, 0]:
                raise ValueError(f"Unsupported layer position in {package_name}")
            if layer["blend-mode"] != "normal":
                raise ValueError(f"Unsupported blend mode in {package_name}")
            artwork = Image.open(package / "Assets" / layer["image-name"]).convert("RGBA")
            if artwork.size != (SIZE, SIZE):
                raise ValueError(f"Unexpected artwork size in {package_name}")
            image.alpha_composite(artwork)
    return image.convert("RGB")


def save_alternate(name: str, image: Image.Image) -> None:
    for scale, pixels in ((2, 120), (3, 180)):
        image.resize((pixels, pixels), Image.Resampling.LANCZOS).save(
            APP / f"{name}@{scale}x.png"
        )


def preview(icons: list[tuple[str, int, Image.Image]]) -> None:
    width, height = 880, 1020
    sheet = Image.new("RGB", (width, height), "#eaf1f6")
    draw = ImageDraw.Draw(sheet)
    try:
        title_font = ImageFont.truetype("/System/Library/Fonts/Supplemental/Arial.ttf", 26)
        label_font = ImageFont.truetype("/System/Library/Fonts/Supplemental/Arial.ttf", 16)
    except OSError:
        title_font = label_font = ImageFont.load_default()
    draw.text((24, 15), "Glass app icons / Shop", font=title_font, fill="#17364d")
    for index, (label, price, image) in enumerate(icons):
        col, row = index % 4, index // 4
        x, y = 24 + col * 216, 70 + row * 235
        icon = image.resize((160, 160), Image.Resampling.LANCZOS)
        mask = Image.new("L", (160, 160))
        ImageDraw.Draw(mask).rounded_rectangle((0, 0, 159, 159), radius=36, fill=255)
        sheet.paste(icon, (x, y), mask)
        draw.text((x, y + 169), label, font=label_font, fill="#17364d")
        draw.text((x, y + 188), "Free" if price == 0 else f"{price} coins",
                  font=label_font, fill="#31536a")
    output = ROOT / "GeneratedAssets" / "ShopIconsPreview.png"
    output.parent.mkdir(parents=True, exist_ok=True)
    sheet.save(output)


def main() -> None:
    default = render("Michroma-Rainbow", include_glow=False)
    wordmark = render("Instrument-Rainbow", include_glow=False)
    PRIMARY.mkdir(parents=True, exist_ok=True)
    default.save(PRIMARY / "AppIcon.png")
    default.save(PRIMARY / "AppIconDark.png")
    # Tint mode uses the same G, with neutral glass so iOS can apply its hue.
    ImageOps.grayscale(default).convert("RGB").save(PRIMARY / "AppIconTinted.png")
    save_alternate("AppIconDefaultPreview", default)
    save_alternate("AppIconInstrumentWhite", wordmark)

    icons = [("G / White", 0, default), ("Glass / White", 400, wordmark)]
    for style in ("Michroma", "Instrument"):
        for color in COLORS[:-1]:
            image = render(f"{style}-{color}")
            save_alternate(f"AppIcon{style}{color}", image)
            icons.append((f"{'G' if style == 'Michroma' else 'Glass'} / {color}",
                          600, image))
    for style in ("Michroma", "Instrument"):
        image = render(f"{style}-Rainbow")
        save_alternate(f"AppIcon{style}Rainbow", image)
        icons.append((f"{'G' if style == 'Michroma' else 'Glass'} / Rainbow", 1200, image))
    preview(icons)
    print(f"Rendered {len(icons)} Shop icons from {SOURCE}")


if __name__ == "__main__":
    main()
