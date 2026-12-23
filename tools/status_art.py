"""Draw the PT2 status plate at build time. No input assets or font dependencies."""
import struct
from pathlib import Path

# Seven-row condensed lettering. Only the six approved invariant labels are used.
LETTERS = {
     " ": (0,0,0,0,0,0,0), ".": (0,0,0,0,0,12,12),
    "H": (17,17,17,31,17,17,17), "R": (30,17,17,30,20,18,17),
    "T": (31,4,4,4,4,4,4), "L": (16,16,16,16,16,16,31),
    "a": (0,0,14,1,15,17,15), "d": (1,1,15,17,17,17,15),
    "e": (0,0,14,17,31,16,15), "g": (0,0,15,17,17,15,1,14),
    "n": (0,0,30,17,17,17,17), "o": (0,0,14,17,17,17,14),
    "r": (0,0,23,24,16,16,16), "s": (0,0,15,16,14,1,30),
}
BRAIN = (
    "...............",
    ".....###.##....",
    "...#####.####..",
    "..##.###.#####.",
    ".#####.##..###.",
    ".#..##.####.###",
    "####...####..##",
    "###.###..######",
    "###.#####...###",
    ".##.####..####.",
    "....###.##.....",
    ".......##.####.",
    "........##.##..",
    ".........#.....",
    "...............",
)
RAD = (
    "...............",
    "....#.....#....",
    "..###.....###..",
    "..####...####..",
    ".#####...#####.",
    ".####.....####.",
    ".####..#..####.",
    "......###......",
    ".......#.......",
    "...............",
    "......###......",
    ".....#####.....",
    ".....#####.....",
    "....#######....",
    "...............",
)
POWER = (
    ".......######..",
    "......######...",
    "......#####....",
    ".....#####.....",
    ".....####......",
    "....####.......",
    "...##########..",
    "...#########...",
    "..#########....",
    "......####.....",
    ".....####......",
    ".....###.......",
    "....###........",
    "....##.........",
    "...#...........",
)
IVORY = (206,223,226,255)
DARK = (7,9,8,230)


class Plate:
    """Twice the reference resolution, uncompressed BGRA8 for X-Ray."""
    def __init__(self, width, height):
        self.w, self.h = width*2, height*2
        self.pixels = bytearray(self.w*self.h*4)

    def fill(self, x, y, w, h, color):
        x, y, w, h = (round(n*2) for n in (x,y,w,h))
        assert 0 <= x <= x+w <= self.w and 0 <= y <= y+h <= self.h
        row = bytes(color)*w
        for j in range(y,y+h):
            i = (j*self.w+x)*4
            self.pixels[i:i+len(row)] = row

    def track(self, x, y, width, height, color):
        self.fill(x-1,y-1,width+2,height+2,DARK)
        self.fill(x,y,width,height,color)

    def icon(self, x, y, mask, color):
        for j, row in enumerate(mask):
            for i, pixel in enumerate(row):
                if pixel == "#":
                    self.fill(x+i,y+j,1,1,color)

    def label(self, x, y, text):
        left = x-(len(text)*6-1)/2
        for shadow in (True, False):
            for i, char in enumerate(text):
                for j, bits in enumerate(LETTERS[char]):
                    for k in range(5):
                        if bits & (16 >> k):
                            xx, yy = left+6*i+k, y+1.25*j
                            if shadow:
                                self.fill(xx-.5,yy-.5,2.5,2.5,DARK)
                            else:
                                self.fill(xx,yy,1.5,1.5,IVORY)

    def dds(self):
        header = (124,0x100f,self.h,self.w,self.w*4,0,0) + (0,)*11
        fmt = (32,0x41,0,32,0xff0000,0xff00,0xff,0xff000000)
        return b"DDS " + struct.pack("<31I", *header, *fmt, 0x1000,0,0,0,0) + self.pixels


def textures():
    panel = Plate(206,179)
    for y in range(179):
        x = max(0,y-172)
        w = 206-x-max(0,7-y)
        panel.fill(x,y,w,1,(98,114,122,95))
        if 0 < y < 178:
            panel.fill(x+1,y,w-2,1,(21,24,23,128))
    for y, labels in ((8,("Head","Torso")), (46,("R. Hand","L. Hand")), (84,("R. Leg","L. Leg"))):
        for x, text in zip((44,162),labels):
            panel.label(x,y+6,text)
            panel.track(x-33,y+22,66,5,(39,52,108,255))
    brain = Plate(15,15)
    brain.icon(0,0,BRAIN,(255,255,255,255))
    panel.icon(10,158,POWER,IVORY)
    panel.track(34,129.5,162,4,(48,53,51,108))
    panel.track(34,163.5,162,4,(52,58,57,255))
    # The SidHUD radiation toggle owns this entire row, including the icon.
    rad = Plate(188,15)
    rad.icon(0,0,RAD,(255,255,255,255))
    rad.track(24,5.5,162,4,(52,58,57,255))
    weapon = Plate(103,30)
    weapon.fill(0,0,103,30,(98,114,122,95))
    weapon.fill(1,1,101,28,(21,24,23,128))
    return {"gamedata/textures/ui/trio_status_weapon.dds": weapon.dds(),
            "gamedata/textures/ui/trio_status_brain.dds": brain.dds(),
            "gamedata/textures/ui/trio_status_panel.dds": panel.dds(),
            "gamedata/textures/ui/trio_status_rad.dds": rad.dds()}


if __name__ == "__main__":
    for name, data in textures().items():
        path = Path(name)
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_bytes(data)
