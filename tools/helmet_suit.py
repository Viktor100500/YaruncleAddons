"""Take an outfit apart without changing it.

A mask changes nothing but the mask: the outfit keeps its hood, collar and head
exactly as the original model has them ('up'). Only a hard helmet needs room, so
for it the hood and the collar above the neck line exist a second time, cut off
('down'). Everything both states share is 'core'.

Head bone's frame: x up, y sideways, z forward, metres.
"""
import copy

import splice_ogf as ogf
from helmet_collar import cut_head, four_links, line_inside, pieces
from helmet_hood import _hood
from helmet_skull import outward


def part_of(part, triangles):
    """Copy of part with the given triangles only."""
    used = {}
    for t in triangles:
        for i in t:
            used.setdefault(i, len(used))
    result = copy.copy(part)
    result.chunks = list(part.chunks)
    result.vertices = [list(part.vertices[i]) for i in used]
    result.triangles = [tuple(used[i] for i in t) for t in triangles]
    return result


def join(parts):
    """One part of several with the same texture, or None."""
    parts = [p for p in parts if p]
    if len(parts) < 2:
        return parts[0] if parts else None
    result = copy.copy(parts[0])
    result.chunks, result.vertices, result.triangles = list(parts[0].chunks), [], []
    if len({p.links for p in parts}) > 1:
        for part in parts:
            four_links(part)
        result.links, result.format = parts[0].links, parts[0].format
    for part in parts:
        first = len(result.vertices)
        result.vertices += part.vertices
        result.triangles += [tuple(first + i for i in t) for t in part.triangles]
    assert len(result.vertices) < 65536
    return result


def set_texture(part, texture):
    part.texture = texture
    part.chunks = [(i, texture.encode('ascii') + b'\0' + data.split(b'\0', 1)[1] if i == ogf.TEXTURE else data)
                   for i, data in part.chunks]


def head_points(model, part):
    inv = ogf.inverse(model.pose['bip01_head'])
    return [ogf.apply(inv, part.position(v)) for v in part.vertices]


def take(model, part, wanted):
    """Remove the connected pieces for which wanted(size, points) holds and return them, or None."""
    points, found = head_points(model, part), []
    for piece in pieces(points, part.triangles):
        if model.head_share(part, piece[0]) > .3 and wanted(len(piece), [points[i] for t in piece for i in t]):
            found += piece
    if not found:
        return None
    result, gone = part_of(part, found), set(map(tuple, found))
    part.keep(lambda t: tuple(t) not in gone)
    return result


def _signs(part):
    """Triangles by the positions of their corners; cutting renumbers them.

    The order of the corners counts: some cloth has a triangle for either side.
    """
    result = {}
    for t in part.triangles:
        corners = [tuple(round(x, 5) for x in part.position(part.vertices[i])) for i in t]
        first = corners.index(min(corners))
        result[tuple(corners[first:] + corners[:first])] = tuple(t)
    return result


def divide(model, part, sealed=False, keep_gear=False, loose=False):
    """(core, up, down, hood) of an outfit part, each a part or None.

    hood tells whether 'up' holds a hood. Head gear that is neither hood nor
    collar is in none of them, unless keep_gear. sealed: the hood is one with a
    visor and is not the outfit's own. loose: nothing of the hood stays 'down'.
    """
    core, up, down, hooded = [], [], [], False
    points = head_points(model, part)
    for piece in pieces(points, part.triangles):
        if not any(model.head_share(part, t) > 0 for t in piece):
            core.append(tuple(map(tuple, piece)))
            continue
        own = part_of(part, piece)
        cut = copy.deepcopy(own)
        if cut_head(model, cut) is None:
            core.append(tuple(map(tuple, piece)))
            continue
        before, after = _signs(own), _signs(cut)
        rest = [t for s, t in before.items() if s in after]
        gone = part_of(own, [t for s, t in before.items() if s not in after])
        less = [t for s, t in after.items() if s not in before]
        less = part_of(cut, less) if less else None
        hood = _hood(model, gone) if not sealed else None
        if hood and hood.triangles:
            wanted = _signs(hood)
            above, hooded = [t for s, t in _signs(gone).items() if s in wanted], True
        else:
            corners = [points[i] for t in piece for i in t]
            collar = rest and max(p[0] for p in corners) < .10 and not any(
                .0 < p[0] < .09 and abs(p[1]) < .04 and p[2] > .09 for p in corners)
            above = gone.triangles if collar or keep_gear else []
        if loose and above and hood and hood.triangles:
            up.append(own)
            continue
        if rest:
            core.append(part_of(own, rest))
        if above:
            up.append(part_of(gone, above))
            down.append(less)
        else:
            core.append(less)
    whole = [t for c in core if isinstance(c, tuple) for t in c]
    core = join([part_of(part, whole) if whole else None] + [c for c in core if not isinstance(c, tuple)])
    up, down = join(up), join(down)
    if up:
        line_inside(model, up, facing=outward)
    return core, up, down, hooded and bool(up)
