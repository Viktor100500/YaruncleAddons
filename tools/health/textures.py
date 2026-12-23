#!/usr/bin/env python3
"""Builds gamedata/textures/ui/trio_health/*.dds, textures_descr XML and trio_health_atlas.script
from research/healing-menu/prototype/as. All sizes below are in prototype CSS px; textures are drawn at S times that."""
import base64, io, json, re
from pathlib import Path
from PIL import Image, ImageChops, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parents[2]
AS = ROOT / "research/healing-menu/prototype/as"
OUT = ROOT / "gamedata/textures/ui/trio_health"
S = 1.5
RS = Image.LANCZOS


def px(v):
    return int(round(v * S))


def new(w, h, fill=(0, 0, 0, 0)):
    return Image.new("RGBA", (px(w), px(h)), fill)


def load(name, alpha=1.0):
    im = Image.open(AS / name).convert("RGBA")
    if alpha != 1.0:
        im.putalpha(im.getchannel("A").point(lambda v: int(v * alpha)))
    return im


def put(dst, src, x, y):
    dst.alpha_composite(src, (px(x), px(y)))


def stretched(name, w, h, alpha=1.0):
    return load(name, alpha).resize((px(w), px(h)), RS)


def rect(dst, x, y, w, h, col):
    layer = Image.new("RGBA", dst.size)
    ImageDraw.Draw(layer).rectangle([px(x), px(y), px(x + w) - 1, px(y + h) - 1], fill=col)
    dst.alpha_composite(layer)


def outline(dst, x, y, w, h, col, t=1):
    for r in ((x, y, w, t), (x, y + h - t, w, t), (x, y, t, h), (x + w - t, y, t, h)):
        rect(dst, *r, col)


def icon(name, size, col=(255, 255, 255)):
    a = load(f"i_{name}.png").getchannel("A")
    k = px(size) / max(a.size)
    a = a.resize((max(1, round(a.width * k)), max(1, round(a.height * k))), RS)
    o = new(size, size)
    solid = Image.new("RGBA", a.size, col + (255,))
    solid.putalpha(a)
    o.alpha_composite(solid, ((o.width - a.width) // 2, (o.height - a.height) // 2))
    return o


def nine(name, w, h, slice_px, border, alpha):
    src = load(name, alpha)
    b = px(border)
    out = new(w, h)
    sx = [0, slice_px, src.width - slice_px, src.width]
    sy = [0, slice_px, src.height - slice_px, src.height]
    dx = [0, b, out.width - b, out.width]
    dy = [0, b, out.height - b, out.height]
    for i in range(3):
        for j in range(3):
            part = src.crop((sx[i], sy[j], sx[i + 1], sy[j + 1]))
            out.alpha_composite(part.resize((dx[i + 1] - dx[i], dy[j + 1] - dy[j]), RS), (dx[i], dy[j]))
    return out


def bag(w, h):
    """inventory bag panel: hatch tile, dark inner line and soft darkening to the edges"""
    tile = Image.open(AS / "bag.png").convert("RGBA").resize((px(45), px(43)), RS)
    out = new(w, h)
    for x in range(0, out.width, tile.width):
        for y in range(0, out.height, tile.height):
            out.paste(tile, (x, y))
    shade = Image.new("L", out.size, 208)
    ImageDraw.Draw(shade).rectangle([px(9), px(9), out.width - px(9), out.height - px(9)], fill=0)
    dark = Image.new("RGBA", out.size, (10, 11, 11, 0))
    dark.putalpha(shade.filter(ImageFilter.GaussianBlur(px(4))))
    out.alpha_composite(dark)
    outline(out, 0, 0, w, h, (5, 7, 5, 255))
    return out


sprites = {}  # name -> image


def window():
    w = new(600, 505, (0, 0, 0, 0))
    rect(w, 0, 0, 600, 505, (10, 11, 10, 92))
    put(w, stretched("plate.png", 394, 46, .86), 6, 4)
    put(w, stretched("plate.png", 190, 46, .86), 404, 4)
    put(w, icon("heart", 26, (224, 220, 208)), 15, 13)
    put(w, icon("bolt", 18, (224, 220, 208)), 412, 17)
    put(w, nine("frame.png", 588, 376, 60, 30, .76), 6, 85)
    rect(w, 6, 463, 440, 37, (13, 15, 14, 184))
    outline(w, 6, 463, 440, 37, (0, 0, 0, 255))
    outline(w, 7, 464, 438, 35, (37, 39, 37, 255))
    for i, k in enumerate(("food", "water", "psy", "bed")):
        x = 6 + 110 * i + 12
        put(w, icon(k, 20, (201, 197, 185)), x, 471.5)
        rect(w, x + 28, 477, 59, 8, (63, 61, 55, 255))
        rect(w, x + 29, 478, 57, 6, (5, 6, 5, 255))
    return w


def glow():
    g = stretched("glow.png", 450, 375)
    big = new(300, 360)
    big.alpha_composite(g.crop((px(75), px(7.5), px(375), px(367.5))))
    m = Image.radial_gradient("L").resize(big.size)  # 0 centre .. 255 at the closest side
    lo, hi = .15 * 181, .96 * 181
    m = m.point(lambda v: int(max(0, min(1, (hi - v * 181 / 180) / (hi - lo))) * 127))
    big.putalpha(ImageChops.multiply(big.getchannel("A"), m))
    return big


def arrow(left):
    o = stretched("boff.png", 22, 78, .84)
    d = ImageDraw.Draw(o)
    cx, cy, r = px(11), px(39), px(5.5)
    s = -1 if left else 1
    d.line([(cx - s * r / 2, cy - r), (cx + s * r / 2, cy), (cx - s * r / 2, cy + r)], fill=(207, 200, 138, 255), width=3, joint="curve")
    return o


def brackets(w, h):
    o = new(w, h, (143, 140, 128, 31))
    c = (207, 208, 58, 255)
    for x, y in ((0, 0), (w - 8, 0), (0, h - 1.5), (w - 8, h - 1.5)):
        rect(o, x, y, 8, 1.5, c)
    for x, y in ((0, 0), (w - 1.5, 0), (0, h - 8), (w - 1.5, h - 8)):
        rect(o, x, y, 1.5, 8, c)
    return o


def cross(col):
    o = new(16, 16, (11, 12, 11, 208))
    d = ImageDraw.Draw(o)
    d.line([px(4), px(4), px(12), px(12)], fill=col, width=2)
    d.line([px(12), px(4), px(4), px(12)], fill=col, width=2)
    return o


def ui_sprites():
    sprites["glow"] = glow()
    for name, al in (("off", .84), ("on", .92)):
        src = "boff.png" if name == "off" else "bon.png"
        sprites["tab_" + name] = stretched(src, 145.5, 32, al)
        sprites["go_" + name] = stretched(src, 146, 37, al)
    sprites["group"] = bag(190, 150)
    row = new(489, 89)
    put(row, bag(294, 78), 169, 5)
    sprites["row"] = row
    sprites["rowline"] = new(489, 2, (0, 0, 0, 255))
    rect(sprites["rowline"], 0, 1, 489, 1, (43, 45, 42, 255))
    sprites["slot"] = stretched("slot.png", 57, 58, .86)
    sprites["arrow_l"], sprites["arrow_r"] = arrow(True), arrow(False)
    sprites["hover_big"], sprites["hover_small"] = brackets(61, 50), brackets(42, 39)
    sprites["x"] = cross((165, 161, 149, 255))
    sprites["x_on"] = cross((226, 86, 74, 255))
    sprites["white"] = Image.new("RGBA", (8, 8), (255, 255, 255, 255))
    ruler = load("ruler.png").getchannel("A")
    k = px(17) / ruler.height
    tile = ruler.resize((round(ruler.width * k), px(17)), RS)
    a = Image.new("L", (px(334), px(17)))
    for x in range(0, a.width, tile.width):
        a.paste(tile, (x, 0))
    r = Image.new("RGBA", a.size, (255, 255, 255, 255))
    r.putalpha(a)
    sprites["ruler"] = r
    for k in ("heart", "rad", "food", "pill", "bolt", "water", "psy", "bed", "dizz", "kg", "drop", "bio", "vest", "time"):
        sprites["i_" + k] = icon(k, 26)


# ---------------------------------------------------------------- figures
def subpaths(d):
    for sub in d.split("M"):
        pts = [tuple(map(float, p.split())) for p in re.findall(r"-?[\d.]+ -?[\d.]+", sub)]
        if len(pts) > 2:
            yield pts


def datauri(s):
    return Image.open(io.BytesIO(base64.b64decode(s.split(",", 1)[1])))


figs = []


def figures():
    for v, V in enumerate(json.load(open(AS / "body3.json"))):
        sc, top = V["fit"]
        W, H = V["w"], V["h"]
        fw, fh = px(W * sc), px(H * sc)
        mask = datauri(V["mask"])
        mask = (mask.getchannel("A") if "A" in mask.getbands() else mask.convert("L")).resize((fw, fh), RS)
        sh = datauri(V["shade"]).convert("RGBA").resize((fw, fh), RS)
        base = Image.new("RGBA", (fw, fh), (228, 228, 228, 255))
        base.alpha_composite(sh)
        ox = 150 - W * sc / 2
        zones = []
        ss = 4
        for z, d in enumerate(V["p"]):
            clip = Image.new("1", (fw * ss, fh * ss))
            edge = Image.new("L", (fw * ss, fh * ss))
            ed = ImageDraw.Draw(edge)
            for pts in subpaths(d):
                q = [(x * sc * S * ss, y * sc * S * ss) for x, y in pts]
                one = Image.new("1", clip.size)
                ImageDraw.Draw(one).polygon(q, fill=1)
                clip = ImageChops.logical_xor(clip, one)
                ed.line(q + [q[0]], fill=255, width=int(1.5 * S * ss), joint="curve")
            clip = clip.convert("L").resize((fw, fh), RS)
            alpha = ImageChops.multiply(clip, mask)
            box = alpha.getbbox()
            x0, y0, x1, y1 = max(0, box[0] - 2), max(0, box[1] - 2), min(fw, box[2] + 2), min(fh, box[3] + 2)
            body = base.copy()
            body.putalpha(alpha)
            sprites[f"f{v}_{z}"] = body.crop((x0, y0, x1, y1))
            e = Image.new("RGBA", (fw, fh), (255, 255, 255, 255))
            e.putalpha(edge.resize((fw, fh), RS))
            sprites[f"e{v}_{z}"] = e.crop((x0, y0, x1, y1))
            # click zones: horizontal bands of the silhouette, design px relative to the figure box
            hits, band = [], px(6)
            for by in range(y0, y1, band):
                strip = alpha.crop((0, by, fw, min(by + band, y1))).point(lambda a: 255 if a > 60 else 0)
                cols = strip.resize((fw, 1), Image.BOX).load()
                start = None
                for x in range(fw + 1):
                    on = x < fw and cols[x, 0] > 0
                    if on and start is None:
                        start = x
                    elif not on and start is not None:
                        hits.append((ox + start / S - 2, top + by / S, (x - start) / S + 4, band / S))
                        start = None
            zones.append({"x": ox + x0 / S, "y": top + y0 / S, "w": (x1 - x0) / S, "h": (y1 - y0) / S, "hit": hits})
        figs.append(zones)


# ---------------------------------------------------------------- sheets
def pack(names, W, H):
    pos, x, y, row = {}, 1, 1, 0
    for n in sorted(names, key=lambda n: (-sprites[n].height, n)):
        w, h = sprites[n].size
        if x + w + 1 > W:
            x, y, row = 1, y + row + 2, 0
        assert y + h + 1 <= H and w + 2 <= W, f"sheet {W}x{H} too small at {n} {w}x{h}"
        pos[n] = (x, y)
        x += w + 2
        row = max(row, h)
    return pos


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    sprites["window"] = window()
    ui_sprites()
    figures()
    sheets = {"trio_health_win": (["window"], 1024, 1024),
              "trio_health_fig": ([n for n in sprites if re.match(r"[fe]\d", n)], 1024, 1024)}
    used = {n for s in sheets.values() for n in s[0]}
    sheets["trio_health_ui"] = ([n for n in sprites if n not in used], 1024, 1024)
    xml = ['<?xml version="1.0" encoding="windows-1251"?>', "<w>"]
    lua = ["-- GENERATED by tools/textures.py, do not edit", "sprites={"]
    for sheet, (names, W, H) in sheets.items():
        im = Image.new("RGBA", (W, H))
        pos = pack(names, W, H)
        xml.append(f' <file name="ui\\trio_health\\{sheet}">')
        for n, (x, y) in pos.items():
            w, h = sprites[n].size
            im.paste(sprites[n], (x, y))
            if n == "white":  # sample inside the block so filtering never fades the edge
                x, y, w, h = x + 2, y + 2, 4, 4
            xml.append(f'  <texture id="ui_trio_health_{n}" x="{x}" y="{y}" width="{w}" height="{h}"/>')
            lua.append(f' {n}={{{x},{y},{w},{h}}},')
        xml.append(" </file>")
        im.save(OUT / f"{sheet}.dds")
    lua.append("}")
    lua.append("figs={")
    for zones in figs:
        lua.append(" {")
        for z in zones:
            hits = ",".join("{%.1f,%.1f,%.1f,%.1f}" % h for h in z["hit"])
            lua.append("  {x=%.2f,y=%.2f,w=%.2f,h=%.2f,hit={%s}}," % (z["x"], z["y"], z["w"], z["h"], hits))
        lua.append(" },")
    lua.append("}")
    xml.append("</w>")
    d = ROOT / "gamedata/configs/ui/textures_descr"
    d.mkdir(parents=True, exist_ok=True)
    (d / "ui_trio_health.xml").write_bytes("\r\n".join(xml).encode("cp1251"))
    (ROOT / "gamedata/scripts/trio_health_atlas.script").write_text("\n".join(lua) + "\n", encoding="ascii")
    print(len(sprites), "sprites")


if __name__ == "__main__":
    main()
