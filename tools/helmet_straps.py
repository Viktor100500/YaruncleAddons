"""Head straps of the gas masks, laid on the actual surface of a head.

The straps start under the edge of the mask, run over the hair without a gap and
meet in a pad on the back of the head. Heads of the same shape share one set.
"""
import numpy as np

from helmet_mesh import corners, new_part, ray
from helmet_skull import CENTRE

TEXTURE, SHADER = 'act\\mask_briz\\mask_briz', 'models\\model'
# The strap printed in that texture: along u, across v; and its back pad.
ALONG, ACROSS = (.27, .78), (.064, .114)
PAD = (.075, .215), (.056, .122)
WIDTH, THICK, LIFT = .0155, .0022, .0006
# Way points of the straps for a head whose nose is at helmet_face.NOSE.
CROWN = (.118, 0., -.10)
FULL = (
    (CROWN, (.185, 0., -.05), (.200, 0., .010), (.182, 0., .060), (.150, 0., .092)),
    (CROWN, (.115, .055, -.075), (.108, .080, -.010), (.095, .075, .045), (.085, .066, .075)),
    (CROWN, (.070, .050, -.085), (.022, .072, -.030), (.000, .072, .022), (-.012, .062, .062), (-.012, .052, .080)),
)
HALF = (
    ((.150, 0., -.085), (.140, .050, -.060), (.100, .082, .000), (.045, .076, .050), (.005, .062, .085)),
    ((.020, 0., -.09), (.012, .050, -.060), (-.004, .070, .000), (-.012, .066, .045), (-.022, .054, .080)),
)
KINDS = {'full': FULL, 'half': HALF}
STEP = .006


def _curve(guides):
    """Unit ways from CENTRE at equal steps along a smooth line through guides."""
    ways = np.array(guides) - CENTRE
    ways = np.concatenate([[2 * ways[0] - ways[1]], ways, [2 * ways[-1] - ways[-2]]])
    line = []
    for a, b, c, d in zip(ways, ways[1:], ways[2:], ways[3:]):
        for t in np.linspace(0, 1, 40, endpoint=False):
            line.append(.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
    line.append(ways[-2])
    line = np.array(line)
    length = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(line, axis=0), axis=1))])
    at = np.linspace(0, length[-1], max(4, int(length[-1] / STEP) + 1))
    line = np.stack([np.interp(at, length, line[:, k]) for k in range(3)], 1)
    return line / np.linalg.norm(line, axis=1)[:, None], at


def lines(kind):
    """[(ways of the middle, distances, mirrored)] of every strap."""
    result = []
    for guides in KINDS[kind]:
        flat = all(abs(g[1]) < 1e-6 for g in guides)
        for sign in (1,) if flat else (1, -1):
            result.append(_curve([(x, y * sign, z) for x, y, z in guides]))
    return result


def _surface(triangles, ways):
    found = ray(triangles, [np.array(CENTRE)] * len(ways), ways)
    good = ~np.isnan(found)
    if not good.any():
        return None
    return np.interp(np.arange(len(ways)), np.arange(len(ways))[good], found[good])


def _ease(radius):
    """A strap is taut: it spans small dents and is never below the surface."""
    result = radius.copy()
    for _ in range(12):
        near = np.concatenate([[result[0]], result, [result[-1]]])
        result = np.maximum(radius, (near[:-2] + 2 * near[1:-1] + near[2:]) / 4)
    return result


def profile(triangles):
    """Surface distances along all straps, to compare the shape of two heads."""
    return np.concatenate([_surface(triangles, ways) for kind in KINDS for ways, _ in lines(kind)])


def harness(model, parts, kind, triangles=None):
    """A part with all straps of this kind on the head made of parts."""
    if triangles is None:
        triangles = corners(model, parts)
    head = model.bones.index('bip01_head')
    points, faces, uv = [], [], []

    def ribbon(ways, at, width, along, across, thick):
        side = np.gradient(ways, axis=0)
        side = np.cross(ways, side)
        side /= np.linalg.norm(side, axis=1)[:, None]
        rows = []
        for offset in (-.5, 0., .5):
            distance = .095
            moved = ways * distance + side * width * offset
            moved /= np.linalg.norm(moved, axis=1)[:, None]
            rows.append((moved, _ease(_surface(triangles, moved))))
        # Edge on the skin, two upper corners, the middle, and back down.
        shape = [(rows[0], LIFT - .004), (rows[0], thick), (rows[1], thick), (rows[2], thick), (rows[2], LIFT - .004)]
        first, count = len(points), len(ways)
        share = (at - at[0]) / (at[-1] - at[0])
        for (moved, radius), lift in shape:
            points.extend(CENTRE + moved * (radius + lift)[:, None])
        for k in range(5):
            v = across[0] + (across[1] - across[0]) * (0, .06, .5, .94, 1)[k]
            u = along[0] + (along[1] - along[0]) * share
            uv.extend((float(a), v) for a in u)
        own = []
        for k in range(4):
            for i in range(count - 1):
                a, b = first + k * count + i, first + k * count + i + 1
                c, d = a + count, b + count
                own.extend([(a, b, c), (b, d, c)])
        corner = np.array(points[first:])[np.array(own) - first]
        out = np.cross(corner[:, 1] - corner[:, 0], corner[:, 2] - corner[:, 0])
        if (out * (corner.mean(1) - CENTRE)).sum() < 0:
            own = [(a, c, b) for a, b, c in own]
        faces.extend(own)

    for ways, at in lines(kind):
        long = min(1., at[-1] / .30)
        ribbon(ways, at, WIDTH, (ALONG[0], ALONG[0] + (ALONG[1] - ALONG[0]) * long), ACROSS, THICK)
    if kind == 'full':
        # Cross-shaped straps meet under one pad.
        up = _curve([(.145, 0., -.085), CROWN, (.088, 0., -.10)])
        ribbon(*up, .034, *PAD, THICK + .0016)
    return new_part(model, TEXTURE, SHADER, points, faces, uv, [{head: 1.}] * len(points))


def shapes(heads, limit=.0025):
    """Group heads of the same shape: ([index of the group of each], [triangles of the widest])."""
    found = [profile(t) for t in heads]
    groups, member = [], []
    for i, own in enumerate(found):
        for g, (base, _) in enumerate(groups):
            apart = np.abs(own - found[base])
            if apart.max() < 2 * limit and apart.mean() < limit / 2:
                groups[g][1].append(i)
                member.append(g)
                break
        else:
            groups.append((i, [i]))
            member.append(len(groups) - 1)
    return member, [np.concatenate([heads[i] for i in own]) for _, own in groups]

