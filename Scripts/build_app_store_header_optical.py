#!/usr/bin/env python3
"""Composite the precise Glass wordmark over the optical glass hero art."""

from PIL import Image, ImageChops, ImageDraw, ImageFilter

from build_app_store_header import OUT, W, H, high_resolution_wordmark


def main():
    background_path = OUT / "Assets" / "OpticalGlassBackground.png"
    background = Image.open(background_path).convert("RGB")
    background = background.resize((W, H), Image.Resampling.LANCZOS).convert("RGBA")

    # Push the photographic ribbon a step back only behind the lettering.
    focus = Image.new("L", (W, H))
    ImageDraw.Draw(focus).ellipse((725, 190, 3115, 1320), fill=208)
    focus = focus.filter(ImageFilter.GaussianBlur(125))
    background = Image.composite(background.filter(ImageFilter.GaussianBlur(40)),
                                 background, focus)

    shadow = Image.new("RGBA", (W, H))
    ImageDraw.Draw(shadow).ellipse((790, 235, 3050, 1280), fill=(1, 7, 21, 224))
    background.alpha_composite(shadow.filter(ImageFilter.GaussianBlur(120)))

    wordmark = high_resolution_wordmark()
    wordmark = wordmark.resize((2120, round(wordmark.height * 2120 / wordmark.width)),
                               Image.Resampling.LANCZOS)
    x = (W - wordmark.width) // 2
    y = 220
    mask = wordmark.getchannel("A")

    # A narrow shadow at the outer glass edge keeps it distinct from caustics.
    edge = ImageChops.subtract(mask.filter(ImageFilter.MaxFilter(21)), mask)
    edge_layer = Image.new("RGBA", (W, H))
    edge_tint = Image.new("RGBA", wordmark.size, (0, 3, 14, 0))
    edge_tint.putalpha(edge.point(lambda value: round(value * .58)))
    edge_layer.alpha_composite(edge_tint, (x, y))
    background.alpha_composite(edge_layer.filter(ImageFilter.GaussianBlur(7)))

    silhouette = Image.new("RGBA", (W, H))
    shaded = Image.new("RGBA", wordmark.size, (0, 2, 11, 0))
    shaded.putalpha(mask.point(lambda value: round(value * .79)))
    silhouette.alpha_composite(shaded, (x + 10, y + 19))
    background.alpha_composite(silhouette.filter(ImageFilter.GaussianBlur(31)))

    for radius, opacity, rgb in [(106, 62, (48, 126, 253)),
                                 (27, 71, (171, 219, 255)),
                                 (8, 51, (245, 251, 255))]:
        glow = Image.new("RGBA", (W, H))
        tinted = Image.new("RGBA", wordmark.size, (*rgb, 0))
        tinted.putalpha(mask.point(lambda value: round(value * opacity / 255)))
        glow.alpha_composite(tinted, (x, y))
        background.alpha_composite(glow.filter(ImageFilter.GaussianBlur(radius)))

    background.alpha_composite(wordmark, (x, y))

    finished = background.convert("RGB")
    main_output = OUT / "Glass-App-Store-Header-3840x1646.png"
    optical_output = OUT / "Glass-App-Store-Header-Optical-3840x1646.png"
    no_deca_output = OUT / "Glass-App-Store-Header-No-DECA-3840x1646.png"
    finished.save(main_output, optimize=True)
    finished.save(optical_output, optimize=True)
    finished.save(no_deca_output, optimize=True)
    preview = finished.copy()
    preview.thumbnail((1600, 686), Image.Resampling.LANCZOS)
    preview.save(OUT / "Glass-App-Store-Header-Optical-Preview.png", optimize=True)
    preview.save(OUT / "Glass-App-Store-Header-Preview.png", optimize=True)
    preview.save(OUT / "Glass-App-Store-Header-No-DECA-Preview.png", optimize=True)
    print(no_deca_output)


if __name__ == "__main__":
    main()
