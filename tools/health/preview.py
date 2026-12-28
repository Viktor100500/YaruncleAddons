#!/usr/bin/env python3
"""Runs the real UI script under the engine stubs and draws the resulting control tree to PNG.
Item icons are stand-ins (the game's icon sheet is not here) and fonts are not the game's."""
import re
import sys
from pathlib import Path
from PIL import Image, ImageChops, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tests" / "health"))
import fixture  # noqa: E402

SHEETS = {p.stem: Image.open(p).convert("RGBA") for p in (ROOT / "gamedata/textures/ui/trio_health").glob("*.dds")}
IDS = {}
for f, body in re.findall(r'<file name="ui\\trio_health\\(\w+)">(.*?)</file>', (ROOT / "gamedata/configs/ui/textures_descr/ui_trio_health.xml").read_text("cp1251"), re.S):
    for i, x, y, w, h in re.findall(r'id="(\w+)" x="(\d+)" y="(\d+)" width="(\d+)" height="(\d+)"', body):
        IDS[i] = (f, int(x), int(y), int(x) + int(w), int(y) + int(h))
FONT = "/usr/share/fonts/truetype/liberation/LiberationSans-Bold.ttf"
BG = ROOT / "research/healing-menu/prototype/as/bg.jpg"


def render(T, out, size=(1728, 1117)):
    W, H = size
    sx, sy = W / 1024, H / 768
    canvas = Image.open(BG).convert("RGBA").resize(size)

    def blit(img, x, y, clip):
        layer = Image.new("RGBA", size)
        layer.paste(img, (x, y))
        if clip:
            mask = Image.new("L", size)
            ImageDraw.Draw(mask).rectangle(clip, fill=255)
            layer.putalpha(ImageChops.multiply(layer.getchannel("A"), mask))
        canvas.alpha_composite(layer)

    def tinted(img, c):
        if c is None:
            return img
        a, r, g, b = [c[i] for i in range(1, 5)]
        solid = Image.new("RGBA", img.size, (int(r), int(g), int(b), int(a)))
        return ImageChops.multiply(img, solid)

    def walk(w, ox, oy, clip):
        if not w.shown:
            return
        x, y = ox + w.x, oy + w.y
        px, py = round(x * sx), round(y * sy)
        pw, ph = max(1, round((x + w.w) * sx) - px), max(1, round((y + w.h) * sy) - py)
        if w.tex and w.tex.startswith("ui_icon_equipment:"):
            sec = w.tex.split(":")[1]
            img = Image.new("RGBA", (pw, ph))
            d = ImageDraw.Draw(img)
            hue = sum(map(ord, sec)) * 37 % 200
            d.rounded_rectangle([3, 3, pw - 4, ph - 4], 5, fill=(70 + hue // 3, 120 - hue // 4, 60 + hue // 2, 255), outline=(200, 195, 180, 255))
            d.text((pw / 2, ph / 2), sec.replace("drug_", "")[:6], font=ImageFont.truetype(FONT, 10), fill=(240, 240, 230, 255), anchor="mm")
            blit(tinted(img, w.color), px, py, clip)
        elif w.tex:
            f, x1, y1, x2, y2 = IDS[w.tex]
            if w.rect is not None:
                x1, y1, x2, y2 = [w.rect[i] for i in range(1, 5)]
            img = SHEETS[f].resize((pw, ph), Image.BILINEAR, box=(x1, y1, x2, y2))
            blit(tinted(img, w.color), px, py, clip)
        if w.kind == "text" and w.text:
            font = ImageFont.truetype(FONT, round((14.5 if w.font == "letterica18" else 13) * sy))
            txt = str(w.text)
            if w.wrap:
                lines = [""]
                for word in txt.split():
                    t = (lines[-1] + " " + word).strip()
                    if font.getlength(t) <= pw or not lines[-1]:
                        lines[-1] = t
                    else:
                        lines.append(word)
                txt = "\n".join(lines)
            c = w.textcolor
            fill = tuple(int(c[i]) for i in (2, 3, 4)) + (int(c[1]),) if c else (228, 223, 209, 255)
            img = Image.new("RGBA", size)
            align = w.align or "l"
            ax = px + (pw / 2 if align == "c" else pw if align == "r" else 0)
            ImageDraw.Draw(img).text((ax, py + ph / 2), txt, font=font, fill=fill, anchor={"l": "lm", "c": "mm", "r": "rm"}[align])
            blit(img, 0, 0, clip)
        kids = [w.children[i] for i in range(1, len(w.children) + 1)]
        if w.kind == "scroll":
            clip = (px, py, px + pw, py + ph)
            top = y - w.scroll
            for c in kids:
                walk(c, x, top, clip)
                top += c.h
            content = sum(c.h for c in kids)
            if content > w.h + 0.5:  # stand-in for the native scroll bar
                d = ImageDraw.Draw(canvas)
                bx = px + pw - round(7 * sy)
                d.rectangle([bx, py, px + pw, py + ph], fill=(10, 11, 10, 255))
                d.rectangle([bx + 1, py + ph * w.scroll / content, px + pw - 1, py + ph * (w.scroll + w.h) / content], fill=(108, 105, 95, 255))
        else:
            for c in kids:
                walk(c, x, y, clip)

    if T.hud:
        for hud in T.hud.keys():
            walk(hud, 0, 0, None)
    if T.gui():
        walk(T.gui(), 0, 0, None)
    canvas.convert("RGB").save(out)


KIT = [("medkit", 3), ("medkit_army", 2), ("medkit_scientic", 2), ("survival_kit", 1), ("stimpack", 2), ("stimpack_army", 1), ("stimpack_scientic", 1),
       ("morphine", 2), ("salicidic_acid", 1), ("analgetic", 2), ("bandage", 3), ("jgut", 1), ("drug_coagulant", 1), ("rebirth", 1), ("akvatab", 1), ("tetanus", 1),
       ("antirad", 2), ("kal", 1), ("tea", 1), ("mineral", 2), ("water", 3), ("flask", 2), ("energy", 2), ("beer", 1), ("vod1", 1), ("vod3", 1), ("crow", 1), ("cig1", 1),
       ("block", 2), ("eta", 1), ("pills", 1), ("joint", 1), ("cyst", 2), ("prot", 1), ("clean", 2), ("antibio_chlor", 3), ("drug_antidot", 2),
       ("bread", 2), ("sausage", 1), ("tush", 2), ("can", 1), ("meat", 1), ("chim", 1), ("herc", 1), ("adrenalin", 1), ("caff", 3), ("gluc", 1), ("bar", 1)]


def main():
    lua, T = fixture.runtime()
    T.gui = lua.eval("function() return trio_health.GUI end")
    for s, n in KIT:
        if s in fixture_secs:
            T.give(s, n)
    out = ROOT / "dist" / "preview.png"
    lua.execute("assert(trio_health.open());T.run(400)")
    out.parent.mkdir(parents=True, exist_ok=True)
    render(T, out)
    extra = ROOT / "dist" / "preview"
    extra.mkdir(exist_ok=True)
    # a zone picked, one item queued, another hovered
    lua.execute("local x,y=14+78+4+30,330+14+130;T.click(x,y);T.run(100);T.click(14+384+30,330+31+25);T.run(100);T.move(14+384+91,330+31+25);T.run(600)")
    render(T, extra / "zone_tip.png")
    for tab, name in ((2, "effects"), (3, "food"), (4, "buffs")):
        lua.execute(f"T.click(8+6+({tab}-1)*147.5+60,245+68);T.move(900,100);T.run(500)")
        render(T, extra / f"{name}.png")
    lua.execute("local d=trio_health.GUI.draft;for _,s in ipairs({'bandage','medkit','bread','tea'}) do d[#d+1]=s end;T.cursor={x=900,y=50};trio_health.close(nil,true);T.run(300)")
    render(T, extra / "hud.png")
    lua.execute("trio_health.clear_queue();T.now=T.now+1000;assert(trio_health.open());T.tick(16);T.tick(70)")
    render(T, extra / "open_mid.png")


fixture_secs = {fixture.sec(k) for k in fixture.ITEMS}
if __name__ == "__main__":
    main()
