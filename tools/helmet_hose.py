"""Lead an outfit's own air hoses to the inlet of whichever mask is worn.

A hose starts at a tank on the back. In the original models its front end is
fixed to one mask, or hangs on the chest. Here the part from the tank to the
shoulder stays as it is, and the front end is bent to each mask's inlet, or goes
into the hood or under the collar when the head has no gas mask.
Head bone's frame: x up, y sideways, z forward, metres.
"""
import collections
import copy
import math

import splice_ogf as ogf
from helmet_collar import four_links

# Triangles of every reviewed hose to the face, all of one texture island.
HOSES = (176, 192, 198, 214, 224, 387, 420)
# From this ring on, forward of the ear, the hose is bent.
FREE = .040
SINK = .006
# mask: (point inside it, way the hose comes from) for one hose from the left
# shoulder; it ends below the chin, as on the original outfits.
_CHIN = (-.020, .012, .118), (-.88, .30, .36)
_VALVE = (.000, .003, .110), (-.85, .20, .48)
_SNOUT = (-.012, .004, .150), (-.90, .22, .37)  # as on the original GP-5
CENTRE = {'resp': _CHIN, 'pbf': _CHIN, 'exo': _CHIN, 'ach7': _CHIN, 'gp10': _CHIN,
          'sphere': _VALVE, 'sphere08': _VALVE, 'm40': _VALVE, 'm50': _VALVE,
          'gp5': _SNOUT, 'ppm88': _SNOUT,
          # The scientists' shell takes a hose in the cloth beside the visor, like a SEVA.
          'ssp99': ((.010, .020, .030), (-.12, .96, .10))}
# Hoses that come around the cheeks end at the side of the mask; where a filter
# has that place they go to the chin from below, and to the socket of a snout.
SIDE = (-.022, .020, .112), (-.10, .97, .22)
LOW = (-.045, .016, .112), (-.72, .60, .35)
SOCKET = (-.012, .004, .150), (-.45, .80, .40)
CLOTH = (.040, .020, .015), (-.10, .90, -.42)
LEFT_FILTER, TWO_FILTERS, SNOUTS = ('sphere', 'sphere08', 'm40', 'm50'), ('resp', 'pbf', 'exo', 'ach7', 'gp10'), ('gp5', 'ppm88')
# A hose made for a mask keeps its way up to this far from its end.
RESHAPED = .10
# One that ends at the side of the head is bent from here on.
BESIDE = -.050
# Two hoses that ended at the back of a sealed hood have a longer way to a mask,
# so they are stretched from this ring on.
STRETCH = 3
# Without a mask a hose is tucked under the collar: degrees from the front for one
# from the shoulder and one from behind, how far below and inside the edge, and how
# steeply it goes in. Those of a sealed suit are fixed to its collar this far below the edge.
BEFORE, BEHIND = 50, 115
DEPTH, INSIDE, STEEP = .075, .024, 1.
BELOW = .002
# Below this height an original hose ends at something on the chest.
ON_CHEST = -.145


def _sub(a, b):
    return [x - y for x, y in zip(a, b)]


def _dot(a, b):
    return sum(x * y for x, y in zip(a, b))


def _cross(a, b):
    return [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]]


def _unit(a):
    length = math.sqrt(_dot(a, a)) or 1.
    return [x / length for x in a]


def _hit(triangles, start, way):
    """Distance along way to the first triangle, or None."""
    best = None
    for a, b, c in triangles:
        e1, e2 = _sub(b, a), _sub(c, a)
        p = _cross(way, e2)
        det = _dot(e1, p)
        if abs(det) < 1e-14:
            continue
        s = _sub(start, a)
        u = _dot(s, p) / det
        q = _cross(s, e1)
        v, distance = _dot(way, q) / det, _dot(e2, q) / det
        if u >= 0 and v >= 0 and u + v <= 1 and distance > 0 and (best is None or distance < best):
            best = distance
    return best


def inlets(ident, model, parts):
    """{'centre': (end of the hose, way out), 'side': the same at y > 0, ...} on a fitted mask."""
    if ident not in CENTRE:
        return None
    inv, triangles = ogf.inverse(model.pose['bip01_head']), []
    for part in parts:
        points = [ogf.apply(inv, part.position(v)) for v in part.vertices]
        triangles += [[points[i] for i in t] for t in part.triangles]
    result = {}
    left = CLOTH if ident == 'ssp99' else SOCKET if ident in SNOUTS else SIDE if ident not in LEFT_FILTER + TWO_FILTERS else LOW
    right = CLOTH if ident == 'ssp99' else SOCKET if ident in SNOUTS else LOW if ident in TWO_FILTERS else SIDE
    right = tuple(tuple(x * s for x, s in zip(v, (1, -1, 1))) for v in right)
    for name, (inner, way) in (('centre', CENTRE[ident]), ('left', left), ('right', right)):
        way = _unit(way)
        far = [inner[k] + way[k] * .2 for k in range(3)]
        distance = _hit(triangles, far, [-x for x in way])
        assert distance is not None and distance < .2, 'no inlet on ' + ident
        result[name] = [far[k] - way[k] * (distance + SINK) for k in range(3)], way
    return result


def _islands(part, points):
    """Triangles joined through corners of equal position and texture place."""
    parent = {}

    def root(a):
        while parent.setdefault(a, a) != a:
            parent[a] = parent[parent[a]]
            a = parent[a]
        return a
    keys = []
    for point, vertex in zip(points, part.vertices):
        uv = vertex[-3:-1] if part.links == 1 else vertex[-2:]
        keys.append(tuple(round(x, 4) for x in list(point) + list(uv)))
    for t in part.triangles:
        for i in t[1:]:
            parent[root(keys[i])] = root(keys[t[0]])
    found = collections.defaultdict(list)
    for t in part.triangles:
        found[root(keys[t[0]])].append(tuple(t))
    return list(found.values())


def take_hoses(model, part):
    """Remove the hoses to the face from an outfit part and return them as parts."""
    inv = ogf.inverse(model.pose['bip01_head'])
    points = [ogf.apply(inv, part.position(v)) for v in part.vertices]
    result, taken = [], set()
    islands = _islands(part, points)
    places = [{tuple(round(x, 4) for x in points[i]) for t in island for i in t} for island in islands]
    for island, own_places in zip(islands, places):
        own = [points[i] for t in island for i in t]
        low, high = ([f(p[k] for p in own) for k in range(3)] for f in (min, max))
        front = low[2] < -.12 and high[2] > .09
        sealed = len(island) == 192 and high[2] < 0 and min(abs(low[1]), abs(high[1])) > .05 and low[1] * high[1] > 0
        if len(island) in HOSES and low[0] > -.25 and high[0] < .15 and (front or sealed):
            hose, wanted = copy.deepcopy(part), set(island)
            for other, place in zip(islands, places):  # the metal end of some is a piece of its own
                if len(other) == 48 and len(place) == 32 and min(math.dist(a, b) for a in place for b in own_places) < .002:
                    wanted |= set(other)
                    for i in {i for t in other for i in t}:  # not welded, so that both keep their rings
                        hose.vertices[i][0 if hose.links == 1 else hose.links] += .0003
            hose.keep(lambda t: tuple(t) in wanted)
            if not _tube(model, hose):
                continue
            four_links(hose)
            result.append(hose)
            taken |= wanted
    if taken:
        # The metal tip and the dark inside of the front end are pieces of their own.
        ends = [_rings(model, hose)[2][-1] for hose in result]
        for island in islands:
            own = [points[i] for t in island for i in t]
            tip = len(island) in (6, 48) and min(p[2] for p in own) > .15 and max(p[0] for p in own) < -.01 \
                and max(model.head_share(part, t) for t in island) > .5
            inside = len(island) == 6 and any(all(math.dist(p, end) < .03 for p in own) for end in ends)
            if tip or inside:
                taken |= set(island)
        part.keep(lambda t: tuple(t) not in taken)
    return result


def _rings(model, part):
    """Rings of vertex numbers from the tank to the front end."""
    inv = ogf.inverse(model.pose['bip01_head'])
    points = [ogf.apply(inv, part.position(v)) for v in part.vertices]
    keys = [tuple(round(x, 4) for x in p) for p in points]
    near, edges = collections.defaultdict(set), collections.Counter()
    for t in part.triangles:
        for a, b in zip(t, tuple(t[1:]) + tuple(t[:1])):
            a, b = keys[a], keys[b]
            if a != b:
                near[a].add(b)
                near[b].add(a)
                edges[frozenset((a, b))] += 1
    rim = {p for edge, count in edges.items() if count == 1 for p in edge}
    # Start at an open end; one that hangs on the chest has a lid on the tank side.
    first = min(rim, key=lambda p: p[2])
    ring = {p for p in rim if math.dist(p, first) < .07}
    order, seen = [ring], set(ring)
    while True:
        ring = {q for p in order[-1] for q in near[p]} - seen
        if not ring:
            break
        seen |= ring
        order.append(ring)
    if first[2] > 0:
        order.reverse()
        while len(order[0]) < 7:  # the lid
            order[1] |= order.pop(0)
    if len(seen) < len(near):  # a metal end that is not sewn to the hose
        middle = [sum(p[k] for p in order[-1]) / len(order[-1]) for k in range(3)]
        ring = set(sorted(rim - seen, key=lambda p: math.dist(p, middle))[:8])
        while ring:
            order.append(ring)
            seen |= ring
            ring = {q for p in ring for q in near[p]} - seen
    numbers = collections.defaultdict(list)
    for i, key in enumerate(keys):
        numbers[key].append(i)
    middles = [[sum(p[k] for p in ring) / len(ring) for k in range(3)] for ring in order]
    return points, [[i for p in ring for i in numbers[p]] for ring in order], middles


def _tube(model, part):
    """Whether a piece is one ring after another, unlike a collar of equal size."""
    try:
        points, rings, _ = _rings(model, part)
    except ValueError:  # no open end
        return False
    sizes = [len({tuple(round(x, 4) for x in points[i]) for i in ring}) for ring in rings]
    return len(rings) >= 12 and min(sizes) >= 7 and max(sizes) <= 14


def _bezier(a, b, c, d, t):
    s = 1 - t
    return [s ** 3 * a[k] + 3 * s * s * t * b[k] + 3 * s * t * t * c[k] + t ** 3 * d[k] for k in range(3)]


def _turn(a, b, v):
    """v rotated by the smallest turn that brings direction a to b."""
    axis, cosine = _cross(a, b), _dot(a, b)
    share = _dot(axis, v) / (1 + cosine) if cosine > -.99 else 0.
    side = _cross(axis, v)
    return [v[k] * cosine + side[k] + axis[k] * share for k in range(3)]


def _tangents(line):
    return [_unit(_sub(line[min(j + 1, len(line) - 1)], line[max(j - 1, 0)])) for j in range(len(line))]


def bend(model, hose, end, way, follow):
    """Copy of the hose whose front end is at end, coming from direction way.

    follow: the front end is fixed to the head instead of the chest.
    """
    result = copy.deepcopy(hose)
    points, rings, middles = _rings(model, result)
    sealed = middles[-1][2] < 0
    if sealed:
        keep, first = len(rings) - 4, STRETCH
    else:
        limit = .015 if len(rings) > 18 else FREE
        keep = first = next(j for j, m in enumerate(middles) if m[2] > limit) - 1
        if end[2] < middles[-1][2] - .06:  # to the side of the head: it must not come forward first
            keep = first = max(1, next(j for j, m in enumerate(middles) if m[2] > BESIDE) - 1)
        elif follow and middles[-1][0] > -.10:
            left = [sum(math.dist(a, b) for a, b in zip(middles[j:], middles[j + 1:])) for j in range(len(middles))]
            keep = first = max(first, max(j for j, l in enumerate(left) if l >= RESHAPED))
    old = _tangents(middles)
    start, count = middles[keep], len(rings) - 1 - first
    reach = math.dist(start, end)
    path = [start, [start[k] + old[keep][k] * reach * .45 for k in range(3)],
            [end[k] + way[k] * reach * .50 for k in range(3)], end]
    # Rings at equal distances along the curve.
    fine = [_bezier(*path, i / 400) for i in range(401)]
    for a, b in zip(middles[first:keep][::-1], middles[first + 1:keep + 1][::-1]):
        fine = [[a[k] + (b[k] - a[k]) * i / 40 for k in range(3)] for i in range(40)] + fine
    length = [0.]
    for a, b in zip(fine, fine[1:]):
        length.append(length[-1] + math.dist(a, b))
    line = middles[:first + 1]
    for j in range(1, count + 1):
        line.append(fine[next(i for i, l in enumerate(length) if l >= length[-1] * j / count - 1e-9)])
    new = _tangents(line)
    new[-1] = [-x for x in _unit(way)]
    pose = model.pose['bip01_head']
    inv = ogf.inverse(pose)
    head = model.bones.index('bip01_head')
    # The hose leaves the last fixed ring with that ring's share of the head.
    fixed = [result.weights(result.vertices[i]) for i in rings[first]]
    before = sum(w for links in fixed for b, w in links if model.bones[b] in ogf.HEAD_BONES) / len(fixed)
    base = collections.Counter()
    for ring in [rings[first]] + rings:
        for i in ring:
            for bone, weight in result.weights(result.vertices[i]):
                if model.bones[bone] not in ogf.HEAD_BONES and weight > 0:
                    base[bone] += weight
        if base:
            break
    else:
        base[model.bones.index('bip01_spine2')] = 1.
    total = sum(w for _, w in base.most_common(3))
    for j in range(first + 1, len(rings)):
        share = (j - first) / count
        share = share * share * (3 - 2 * share)
        share = before + ((1. if follow else 0.) - before) * share
        weights = {bone: weight / total * (1 - share) for bone, weight in base.most_common(3)}
        weights[head] = weights.get(head, 0.) + share
        links = sorted(weights.items(), key=lambda item: -item[1])[:4]
        links += [(links[0][0], 0.)] * (4 - len(links))
        for i in rings[j]:
            vertex = result.vertices[i]
            offset = _turn(old[j], new[j], _sub(points[i], middles[j]))
            vertex[4:7] = ogf.apply(pose, [line[j][k] + offset[k] for k in range(3)])
            for block in (7, 10, 13):
                local = ogf.apply((inv[0], (0, 0, 0)), vertex[block:block + 3])
                vertex[block:block + 3] = ogf.apply((pose[0], (0, 0, 0)), _turn(old[j], new[j], local))
            vertex[:4] = [bone for bone, _ in links]
            vertex[16:19] = [weight for _, weight in links[:3]]
    return result


def _into_hood(triangles, middles):
    """(end, way out) where a hose from behind meets the hood, or None if there is no cloth on its way.

    It keeps its own course, as on the sealed suit, and only its last bit is longer or shorter.
    """
    way = _tangents(middles)[-1]
    start = [middles[-1][k] - way[k] * .08 for k in range(3)]
    distance = _hit(triangles, start, way)
    if distance is None or distance > .16:
        return None
    return [start[k] + way[k] * (distance + SINK) for k in range(3)], [-x for x in way]


def _into_collar(rim, side, angle):
    """(end, way out) inside the collar, at an angle from the front on the hose's side."""
    heights, reach = rim
    column = round(side * angle / 360 * len(heights)) % len(heights)
    out = math.sin(math.radians(angle)) * side, math.cos(math.radians(angle))
    far = max(float(reach[column]) - INSIDE, .040)
    end = [float(heights[column]) - DEPTH, far * out[0], far * out[1] - .012]
    return end, _unit([STEEP, out[0], out[1]])


def _onto_collar(triangles, rim, side):
    """(end, way out) on the back of a sealed suit's wide collar, as its hoses met the hood."""
    heights, _ = rim
    column = round(side * BEHIND / 360 * len(heights)) % len(heights)
    out = math.sin(math.radians(BEHIND)) * side, math.cos(math.radians(BEHIND))
    start = [float(heights[column]) - BELOW, .045 * out[0], .045 * out[1] - .012]
    distance = _hit(triangles, start, [0., *out])
    assert distance is not None and distance < .10, 'no collar behind'
    return [start[0], *(start[k] + out[k - 1] * (distance - .003) for k in (1, 2))], _unit([.45, *out])


def hose_variants(model, hoses, targets, rim, cloth, hood=()):
    """[[parts with the hood up], [parts for each inlet of targets], ..., [parts without a hood]]

    Without a gas mask no hose ends in the air: those of a sealed suit go into the
    hood where they went into it in the original, all others under the collar.
    rim: (heights, distances) of the collar's edge; cloth, hood: triangles of the
    collar and of the raised hood.
    """
    if not hoses:
        return []
    result = []
    for target in ['hood'] + list(targets) + ['collar']:
        parts = []
        for hose in hoses:
            _, rings, middles = _rings(model, hose)
            sign = 1 if sum(m[1] for m in middles) > 0 else -1
            sealed = middles[-1][2] < 0
            cheek = len(rings) > 18 or sealed
            if isinstance(target, str):
                if middles[-1][0] < ON_CHEST:  # screwed to the respirator that hangs there
                    parts.append(copy.deepcopy(hose))
                    continue
                hooded = _into_hood(hood, middles) if sealed and target == 'hood' else None
                place = hooded or (_onto_collar(cloth, rim, sign) if sealed else
                                   _into_collar(rim, sign, BEHIND if cheek else BEFORE))
                parts.append(bend(model, hose, *place, bool(hooded)))
            else:
                end, way = target[('left' if sign > 0 else 'right') if cheek else 'centre']
                parts.append(bend(model, hose, end, way, True))
        result.append(parts)
    return result
