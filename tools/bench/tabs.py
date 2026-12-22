"""Draw the body of the extra workshop tabs as one DDS; icons are the game's own.

Run from the repository root: python3 tools/bench/tabs.py [preview.png]
Rows: normal, current page.
"""
import struct
import sys
from PIL import Image, ImageDraw

W, H = 200, 49           # one tab in pixels of a 1728x1117 screen
SLANT = 42
CELL = (256, 64)
S = 8                    # supersampling
OUT = "gamedata/textures/ui/trio_bench/trio_bench_tabs.dds"


def tab(current):
    shape = Image.new("L", (W * S, H * S), 0)
    ImageDraw.Draw(shape).polygon(
        [(0, 0), ((W - SLANT) * S, 0), (W * S - 1, H * S), (SLANT * S, H * S)], fill=255)
    dark, light = (56, 66) if current else (34, 70)
    hatch = Image.new("L", (W * S, H * S), dark)
    d = ImageDraw.Draw(hatch)
    step = 5.35 * S
    for i in range(-int(H / 5) - 4, int(W / 5) + 14):
        x = i * step
        d.polygon([(x, H * S), (x + step * .5, H * S), (x + step * .5 + H * S * .95, 0), (x + H * S * .95, 0)], fill=light)
    face = Image.merge("RGB", [hatch] * 3)
    face.putalpha(shape)
    return face.resize(CELL, Image.LANCZOS)


def dds(image, path):
    w, h = image.size
    head = struct.pack("<4s7I44x", b"DDS ", 124, 0x100F, h, w, w * 4, 0, 0)
    head += struct.pack("<2I4s5I", 32, 0x41, b"\0" * 4, 32, 0xFF0000, 0xFF00, 0xFF, 0xFF000000)
    head += struct.pack("<5I", 0x1000, 0, 0, 0, 0)
    r, g, b, a = image.split()
    with open(path, "wb") as f:
        f.write(head + Image.merge("RGBA", (b, g, r, a)).tobytes())


if __name__ == "__main__":
    sheet = Image.new("RGBA", (CELL[0], CELL[1] * 2))
    for row, current in enumerate((False, True)):
        sheet.paste(tab(current), (0, row * CELL[1]))
    dds(sheet, OUT)
    if len(sys.argv) > 1:
        sheet.save(sys.argv[1])
