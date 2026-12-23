"""Cut the pictures of the two added tabs out of the game's own item icons.

Run from the repository root:
    python3 tools/bench/glyphs.py <ui_icon_equipment.dds of GAMMA> [out.dds]
The result is stored in the repository; run this again only to change the pictures.
"""
import sys

from PIL import Image, ImageDraw

from tabs import dds

SHEET = (256, 64)
GLYPH = (72, 58)         # the same frame as the sorter glyphs
TALL = 40                # picture height inside it
# Places in the sheet, in the order of the tabs: inv_grid box of the item (50 px a
# cell), the outline around GAMMA's corner mark to cut off (inside the box) and the turn.
ICONS = (
    (0, (150, 2750, 200, 2800),                                          # gun_oil_ru
     ((39, 24), (29, 36), (29, 43), (25, 49), (49, 49), (49, 24)), 0),
    (128, (200, 2600, 250, 2700),                                        # leatherman_tool
     ((33, 85), (49, 85), (49, 99), (33, 99)), -40),
)
OUT = "gamedata/textures/ui/trio_bench/trio_bench_glyphs.dds"


def glyph(atlas, box, mark, turn):
    icon = atlas.crop(box)
    alpha = icon.getchannel("A")
    ImageDraw.Draw(alpha).polygon(mark, fill=0)
    icon.putalpha(alpha)
    if turn:
        icon = icon.rotate(turn, expand=True, resample=Image.BICUBIC)
    icon = icon.crop(icon.getchannel("A").point(lambda v: 255 if v > 40 else 0).getbbox())
    icon = icon.resize((round(icon.width * TALL / icon.height), TALL), Image.LANCZOS)
    # Light grey, as white as the tint of the tabs expects; the items are dark.
    grey = icon.convert("L").point(lambda v: min(255, (95 + v * 9 // 10) * 3 // 2))
    alpha = icon.getchannel("A").point(lambda v: min(255, v * 13 // 10))
    return Image.merge("RGBA", (grey, grey, grey, alpha))


def sheet(atlas):
    out = Image.new("RGBA", SHEET, (255, 255, 255, 0))
    for x, box, mark, turn in ICONS:
        icon = glyph(atlas, box, mark, turn)
        out.paste(icon, (x + (GLYPH[0] - icon.width) // 2, (GLYPH[1] - icon.height) // 2))
    return out


if __name__ == "__main__":
    Image.MAX_IMAGE_PIXELS = None
    dds(sheet(Image.open(sys.argv[1]).convert("RGBA")), sys.argv[2] if len(sys.argv) > 2 else OUT)
