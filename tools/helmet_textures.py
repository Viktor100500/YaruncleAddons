"""Face textures made from the game's own ones, in textures\\trio.

Several of the game's faces have a neck far redder than the face above it. Between
a helmet and a collar only that neck is left in sight and looks sore. Here it gets
the tint of the cheeks; light and dark, and the face itself, stay as they were.

Most of them also wear a black shirt, painted on the lower end of the neck. An open
collar shows its upper edge as black teeth, so skin goes on down there. One face was
painted for a deep hood and fades to black at the ears and the neck; that part comes
from the other picture of the same man.

One soldier's head is painted with a cloth mask on. Without the mask he gets the
face of a stalker on his own head. The hair of one Sin follower, always under a
hood in the game, is left black at the parting; it is filled from its sides.
"""
import os
import struct

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

RED_NECKS = ('00', '04', '07', 'isg_01', 'max', 'mono_02', 'mono_03', 'rngd_01', 'rngd_02')
# Outline of the painted cloth mask in act_face_mask_02, as shares of its size.
CLOTH = ((.425, .422), (.684, .422), (.697, .781), (.6875, .994), (.648, .975), (.586, .891), (.555, .850),
         (.523, .891), (.461, .975), (.422, .994), (.4125, .781))

# Faces with that shirt, and its outlines there.
SHIRTS = ('00', '03', '04', '07', 'greh_06', 'greh_08', 'isg_01', 'max', 'mono_02', 'mono_03', 'painted_01', 'rngd_01',
          'rngd_02')
SHIRT = (((.10, .845), (.345, 1.), (.345, 1.1), (.10, 1.1)), ((1.01, .845), (.76, 1.), (.76, 1.1), (1.01, 1.1)),
         ((.376, 1.1), (.376, 1.), (.396, .950), (.430, .908), (.459, .935), (.484, .953), (.510, .965), (.553, .970),
          (.597, .965), (.623, .953), (.648, .935), (.677, .908), (.711, .950), (.731, 1.), (.731, 1.1)))
SKIN = 'act\\act_face_01'  # a neck painted down to its end, laid out alike
SHADED, SAME_MAN = '03', '00'

# The game's texture: ours that stands in for it on a head.
STANDS_FOR = {'act\\act_face_' + name: 'trio\\face_' + name for name in sorted({*RED_NECKS, *SHIRTS})}
STANDS_FOR['act\\act_face_mask_02'] = 'trio\\face_02'
STANDS_FOR['act\\act_face_greh_01'] = 'trio\\face_greh_01'


def _smooth(value, low, high):
    share = np.clip((value - low) / (high - low), 0, 1)
    return share * share * (3 - 2 * share)


def pale_neck(image):
    """The same picture with the neck in the tint of the cheeks."""
    pixels = np.asarray(image.convert('RGB'), float)
    height, width = pixels.shape[:2]
    y, x = np.mgrid[0:height, 0:width] / np.array([height, width], float)[:, None, None]
    light = pixels @ np.array([.30, .59, .11])
    tint = pixels / np.maximum(light, 1)[..., None]
    cheek = np.median(tint[(y > .50) & (y < .60) & ((abs(x - .44) < .03) | (abs(x - .66) < .03))], 0)
    # Only what is redder than the cheeks changes, and nothing around the mouth.
    excess = _smooth(tint[..., 0] / np.maximum(tint[..., 2], .05), cheek[0] / cheek[2], cheek[0] / cheek[2] * 1.35)
    place = _smooth(y, .52, .68) * (1 - _smooth(.09 - np.hypot(x - .55, (y - .68) * .8), 0, .03)) * _smooth(x, .10, .12)
    share = (excess * place)[..., None]
    result = pixels * (1 - share) + light[..., None] * cheek * share
    return Image.fromarray(np.clip(result, 0, 255).round().astype(np.uint8))


def _blur(values, radius):
    """Gaussian blur of one channel, with nothing beyond its edges."""
    for _ in (0, 1):
        size = len(values)
        near = np.exp(-(np.arange(size)[:, None] - np.arange(size)) ** 2 / (2 * radius ** 2))
        values = (near / near.sum(1)[:, None] @ values).T
    return values


def lit(image, other):
    """The picture with what fades to black taken from another one of the same man."""
    dark, bright = (np.asarray(i.convert('RGB'), float) for i in (image, other))
    height, width = dark.shape[:2]
    y, x = np.mgrid[0:height, 0:width] / np.array([height, width], float)[:, None, None]
    weights = np.array([.30, .59, .11])
    ratio = _blur(dark @ weights, 3) / np.maximum(_blur(bright @ weights, 3), 1)
    share = (1 - _smooth(ratio, .55, .95)) * _smooth(x, .10, .12)
    # Not the mouth, the chin and the brow, where the two differ on purpose.
    share *= 1 - (1 - _smooth(np.hypot((x - .55) / .16, (y - .52) / .34), .75, 1.)) * (1 - _smooth(y, .84, .88))
    share = np.maximum(share, _smooth(y, .85, .89) * _smooth(x, .10, .12))
    result = dark * (1 - share[..., None]) + bright * share[..., None]
    return Image.fromarray(np.clip(result, 0, 255).round().astype(np.uint8))


def without_shirt(image, skin):
    """The same picture with the skin of the neck going on over the painted shirt."""
    pixels, donor = (np.asarray(i.convert('RGB'), float) for i in (image, skin))
    height, width = pixels.shape[:2]
    shirt = Image.new('L', (width * 4, height * 4), 0)
    for outline in SHIRT:
        ImageDraw.Draw(shirt).polygon([(x * width * 4, y * height * 4) for x, y in outline], fill=255)
    shirt = np.asarray(shirt.filter(ImageFilter.MaxFilter(33)).resize((width, height), Image.BOX), float) / 255
    # How this man's skin differs from the donor's, carried on from the clean part of the neck.
    y, x = np.mgrid[0:height, 0:width] / np.array([height, width], float)[:, None, None]
    clean = (shirt == 0) * _smooth(y, .80, .88) * (x > .11) * (x < .99) + 1e-6
    near = np.maximum(_blur(clean, 14), 1e-9)
    own, other = (np.stack([_blur(p[..., k] * clean, 14) / near for k in range(3)], 2) for p in (pixels, donor))
    skin = donor * own / np.maximum(other, 1)
    share = np.maximum(np.clip(_blur(shirt, 1.5) * 2 - .2, 0, 1), shirt)[..., None] * (x > .104)[..., None]
    return Image.fromarray(np.clip(pixels * (1 - share) + skin * share, 0, 255).round().astype(np.uint8))


def unmasked(head, face):
    width, height = head.size
    mask = Image.new('L', (width * 4, height * 4), 0)
    ImageDraw.Draw(mask).polygon([(x * width * 4, y * height * 4) for x, y in CLOTH], fill=255)
    mask = mask.filter(ImageFilter.GaussianBlur(26)).resize((width, height), Image.LANCZOS)
    return Image.composite(face, head, mask)


def parted(image):
    """The same picture with the hair closed at the top."""
    pixels = np.asarray(image.convert('RGB')).copy()
    height, width = pixels.shape[:2]
    left = round(width * .11)
    for row in pixels[:round(height * .21), left:]:
        painted = np.flatnonzero(row.max(1) > 24)
        painted = painted[(painted > 4) & (painted < len(row) - 5)]
        if len(painted) > 20:
            for start, end in zip(painted, painted[1:]):
                if end - start > 1:  # beside a gap the paint already fades: repeat what lies further in
                    for x in range(start - 2, end + 3):
                        row[x] = row[2 * (start - 3) - x if x - start < end - x else 2 * (end + 3) - x]
    return Image.fromarray(pixels)


def dds(image):
    """An uncompressed 32-bit DDS with all smaller copies."""
    image, levels = image.convert('RGBA'), []
    width, height = image.size
    size = image.size
    while True:
        r, g, b, a = (image.resize(size, Image.BOX) if levels else image).split()
        levels.append(Image.merge('RGBA', (b, g, r, a)).tobytes())
        if size == (1, 1):
            break
        size = tuple(max(1, n // 2) for n in size)
    pixel_format = struct.pack('<8I', 32, 0x41, 0, 32, 0xFF0000, 0xFF00, 0xFF, 0xFF000000)
    head = struct.pack('<7I44x', 124, 0x2100F, height, width, width * 4, 0, len(levels))
    return b'DDS ' + head + pixel_format + struct.pack('<5I', 0x401008, 0, 0, 0, 0) + b''.join(levels)


def write(find, folder):
    """Make all of them. find(texture name) returns the path of a picture of the game."""
    def read(name):
        return Image.open(find(name)).convert('RGB')
    os.makedirs(folder, exist_ok=True)
    made, skin = {}, read(SKIN)
    for name in sorted({*RED_NECKS, *SHIRTS}, key=lambda n: (n == SHADED, n)):
        image = read('act\\act_face_' + name)
        if name in SHIRTS:
            image = without_shirt(image, skin)
        if name in RED_NECKS:
            image = pale_neck(image)
        if name == SHADED:
            image = lit(image, made['face_' + SAME_MAN])
        made['face_' + name] = image
    made['face_02'] = pale_neck(without_shirt(unmasked(read('act\\act_face_mask_02'), read('act\\act_face_07')), skin))
    made['face_greh_01'] = parted(read('act\\act_face_greh_01'))
    for name, image in made.items():
        with open(os.path.join(folder, name + '.dds'), 'wb') as handle:
            handle.write(dds(image))
    return made
