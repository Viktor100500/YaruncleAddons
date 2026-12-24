"""Keep an outfit's own soft hood when only a face mask is worn, and cut the
real half mask out of the respirator donor.

Everything is selected by connected pieces in the head bone's frame
(x up, z forward). No game data is embedded here.
"""
import copy

import splice_ogf as ogf
from helmet_neck import components

# Head ids that leave the outfit as it is, with its hood up. Hard helmets and the
# scientists' SSP-99 need the hood out of the way.
MASKS = ('resp', 'clothmask', 'bandana', 'bala', 'gp5', 'm40', 'm50', 'ppm88', 'pbf', 'gp10')

# Triangles in every soft hood of the 201 outfits, and in the linings that are
# separate pieces. Each was reviewed by rendering: native hard helmets, caps,
# balaclavas, straps and hoses have other counts and come off with the head gear.
HOODS = frozenset((84, 95, 128, 146, 160, 172, 174, 178, 179, 180, 184, 201, 205, 230, 265, 270,
                   344, 348, 350, 431, 444, 460, 606, 619))
# Camouflage nets are loose leaves, and are worn over the whole head.
NETS = ('ghill',)

# A hood wraps the back of the head; a mask, lens or filter does not.
HOOD_BACK = -0.03
HOOD_TOP = .12


def _covers_face(points):
    """A balaclava goes over the nose, where the opening of a hood is."""
    return any(.015 < x < .065 and abs(y) < .035 and z > .080 for x, y, z in points)


def _pieces(model, part, wanted):
    """Copy of part holding every connected piece wanted(low, high)."""
    result, keep = copy.deepcopy(part), set()
    for triangles, points in components(model, result):
        low = [min(p[k] for p in points) for k in range(3)]
        high = [max(p[k] for p in points) for k in range(3)]
        if wanted(low, high):
            keep.update(map(tuple, triangles))
    result.keep(lambda t: tuple(t) in keep)
    return result


def _islands(part, triangles):
    """Split a piece along its texture seams, where a face is sewn into a hood."""
    parent = {}

    def root(a):
        while parent.setdefault(a, a) != a:
            a = parent[a]
        return a

    def key(i):
        vertex = part.vertices[i]
        uv = vertex[-3:-1] if part.links == 1 else vertex[-2:]
        return tuple(round(x, 4) for x in list(part.position(vertex)) + list(uv))
    keys = {i: key(i) for t in triangles for i in t}
    for a, b, c in triangles:
        parent[root(keys[b])] = root(keys[a])
        parent[root(keys[c])] = root(keys[a])
    result = {}
    for t in triangles:
        result.setdefault(root(keys[t[0]]), []).append(t)
    return list(result.values())


def _hood(model, part):
    """Copy of part holding only its soft hood."""
    result = copy.deepcopy(part)
    if is_net(part):
        return result
    inv, keep = ogf.inverse(model.pose['bip01_head']), set()
    points = [ogf.apply(inv, result.position(v)) for v in result.vertices]
    for triangles, found in components(model, result):
        for piece in _islands(result, triangles) if _covers_face(found) else [triangles]:
            own = [points[i] for t in piece for i in t]
            if (len(piece) in HOODS and min(p[2] for p in own) < HOOD_BACK
                    and max(p[0] for p in own) > HOOD_TOP and not _covers_face(own)):
                keep.update(map(tuple, piece))
    result.keep(lambda t: tuple(t) in keep)
    return result


def _dome(model, part):
    """A visor from below the chin to above the forehead."""
    if 'glass' not in part.texture.lower():
        return False
    inv = ogf.inverse(model.pose['bip01_head'])
    heights = [ogf.apply(inv, part.position(v))[0] for v in part.vertices]
    return min(heights) < -.05 and max(heights) > .20


def is_net(part):
    return any(name in part.texture.lower() for name in NETS)


def respirator(model, part):
    """The half mask and its two filters, without the donor's hood and hose."""
    piece = copy.deepcopy(part)
    piece.keep(lambda t: model.head_share(piece, t) > 0.5)
    piece = _pieces(model, piece, lambda low, high: low[2] > 0.05 and high[0] > -0.03)
    assert len(piece.triangles) == 218, 'respirator donor changed'
    return piece
