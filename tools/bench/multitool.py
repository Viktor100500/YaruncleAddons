"""Cut the multitool of the «Разборка» tab out of the game's own item icons.

Run from the repository root:
    python3 tools/bench/multitool.py <ui_icon_equipment.dds of GAMMA> [out.dds]
The result is game art, so it is made from the player's copy and not stored here.
"""
import sys

from PIL import Image, ImageDraw

from tabs import dds

SHEET = (128, 64)
GLYPH = (72, 58)         # the same frame as the sorter glyph on the other tab
TALL = 40                # picture height inside it
# inv_grid of leatherman_tool, 50 px a cell
ICON = (200, 2600, 250, 2700)
BADGE = (33, 85, 50, 100)    # GAMMA's "tool" mark in the corner
OUT = "gamedata/textures/ui/trio_bench/trio_bench_multitool.dds"


def glyph(atlas):
    icon = atlas.crop(ICON)
    alpha = icon.getchannel("A")
    ImageDraw.Draw(alpha).rectangle(BADGE, fill=0)
    icon.putalpha(alpha)
    icon = icon.rotate(-40, expand=True, resample=Image.BICUBIC)
    icon = icon.crop(icon.getchannel("A").point(lambda v: 255 if v > 40 else 0).getbbox())
    icon = icon.resize((round(icon.width * TALL / icon.height), TALL), Image.LANCZOS)
    # Light grey, as white as the tint of the tabs expects; the item itself is dark.
    grey = icon.convert("L").point(lambda v: min(255, (95 + v * 9 // 10) * 3 // 2))
    alpha = icon.getchannel("A").point(lambda v: min(255, v * 13 // 10))
    icon = Image.merge("RGBA", (grey, grey, grey, alpha))
    sheet = Image.new("RGBA", SHEET, (255, 255, 255, 0))
    sheet.paste(icon, ((GLYPH[0] - icon.width) // 2, (GLYPH[1] - icon.height) // 2))
    return sheet


if __name__ == "__main__":
    Image.MAX_IMAGE_PIXELS = None
    dds(glyph(Image.open(sys.argv[1]).convert("RGBA")), sys.argv[2] if len(sys.argv) > 2 else OUT)
