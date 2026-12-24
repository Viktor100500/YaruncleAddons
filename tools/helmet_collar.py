"""Cut an outfit's own hood or helmet off along one smooth line.

Choosing whole triangles leaves a saw-tooth rim that sticks up beside the new
head. Here triangles are split exactly on the cut surface, scraps of the old
head gear are dropped, and the inside of the collar gets its own faces (the game
draws one side only, so an open collar used to be see-through).

All limits are in the head bone's frame: x up, y sideways, z forward, metres.
"""
import collections
import copy
import math

import splice_ogf as ogf

# Cut height at the nape and under the chin.
REAR, FRONT = (-.085, .020), (.075, -.052)


def cut_height(z):
    share = min(1, max(0, (z - REAR[0]) / (FRONT[0] - REAR[0])))
    return REAR[1] + (FRONT[1] - REAR[1]) * share


def four_links(part):
    """Store the part with four bones per vertex so that blends stay exact."""
    if part.links == 4:
        return
    vertices = []
    for vertex in part.vertices:
        start = 0 if part.links == 1 else part.links
        uv = vertex[-3:-1] if part.links == 1 else vertex[-2:]
        weights = part.weights(vertex)
        weights += [(weights[0][0], 0.)] * (4 - len(weights))
        vertices.append([b for b, _ in weights] + vertex[start:start + 12] +
                        [w for _, w in weights[:3]] + list(uv))
    part.vertices, part.links, part.format = vertices, 4, 4


def blend(part, a, b, t):
    """The four-link vertex at share t of the way from a to b."""
    out = [x + (y - x) * t for x, y in zip(a, b)]
    weights = collections.defaultdict(float)
    for vertex, share in ((a, 1 - t), (b, t)):
        for bone, weight in part.weights(vertex):
            weights[bone] += weight * share
    top = sorted(weights.items(), key=lambda item: -item[1])[:4]
    total = sum(w for _, w in top)
    top = [(bone, w / total) for bone, w in top]
    top += [(top[0][0], 0.)] * (4 - len(top))
    out[:4] = [bone for bone, _ in top]
    out[16:19] = [w for _, w in top[:3]]
    for start in (7, 10, 13):
        length = math.sqrt(sum(x * x for x in out[start:start + 3])) or 1.
        out[start:start + 3] = [x / length for x in out[start:start + 3]]
    return out


def pieces(points, triangles):
    """Connected groups of triangles, joined across texture seams."""
    points = points if isinstance(points, dict) else dict(enumerate(points))
    keys = {i: tuple(round(x, 4) for x in p) for i, p in points.items()}
    parent = {}

    def root(k):
        while parent.setdefault(k, k) != k:
            parent[k] = parent[parent[k]]
            k = parent[k]
        return k
    for t in triangles:
        for i in t[1:]:
            parent[root(keys[i])] = root(keys[t[0]])
    found = collections.defaultdict(list)
    for t in triangles:
        found[root(keys[t[0]])].append(t)
    return list(found.values())


def cut_head(model, part):
    """Remove the head gear of an outfit part above the cut line.

    Returns that head gear uncut, as a part of its own, or None.
    """
    if not any(model.head_share(part, t) > 0 for t in part.triangles):
        return None
    four_links(part)
    whole = copy.deepcopy(part)
    head = {i for i, name in enumerate(model.bones) if name in ogf.HEAD_BONES}
    inv = ogf.inverse(model.pose['bip01_head'])
    vertices = part.vertices
    points = [ogf.apply(inv, part.position(v)) for v in vertices]
    share = [sum(w for b, w in part.weights(v) if b in head) for v in vertices]
    # In front of the second limit only a chin guard or a mask of the old head hangs.
    over = [max(p[0] - cut_height(p[2]), min(p[2] - .100, p[0] + .100)) for p in points]
    made, result, touched = {}, [], set()

    def crossing(a, b):
        key = (min(a, b), max(a, b))
        if key not in made:
            a, b = key
            t = over[a] / (over[a] - over[b])
            made[key] = len(vertices)
            vertices.append(blend(part, vertices[a], vertices[b], t))
            points.append([x + (y - x) * t for x, y in zip(points[a], points[b])])
            share.append(share[a] + (share[b] - share[a]) * t)
            over.append(0.)
        return made[key]

    for piece in pieces(points, part.triangles):
        weight = sum(share[i] for t in piece for i in t) / 3 / len(piece)
        low = min(points[i][0] for t in piece for i in t)
        # Masks, filters, visors and straps of the old head gear go completely.
        if weight > .5 and (low > -.09 or weight > .97):
            continue
        # The lowest ring of the scientists' sealed hood is tied to the neck alone.
        hooded = 'scientist_suit' in part.texture and any(share[i] > .9 for t in piece for i in t)
        for t in piece:
            loose = max(share[i] for i in t) > .3 or hooded and all(
                math.hypot(points[i][1], points[i][2]) < .17 for i in t)
            if not loose or max(over[i] for i in t) <= 0:
                result.append(tuple(t))
                continue
            shape = []
            for a, b in zip(t, tuple(t[1:]) + tuple(t[:1])):
                if over[a] <= 0:
                    shape.append(a)
                if (over[a] < 0 < over[b]) or (over[b] < 0 < over[a]):
                    shape.append(crossing(a, b))
            result += [(shape[0], shape[j], shape[j + 1]) for j in range(1, len(shape) - 1)]
            touched.update(shape)
    # What the cut separates from the body would float around the neck.
    kept = []
    for piece in pieces(points, result):
        low = min(points[i][0] for t in piece for i in t)
        if low > -.09 and any(i in touched for t in piece for i in t):
            continue
        kept += piece
    part.triangles = kept
    part.keep(lambda t: True)
    intact = set(kept)
    whole.keep(lambda t: tuple(t) not in intact)
    return whole if whole.triangles else None


def near_collar(points):
    return any(p[0] > -.50 and math.hypot(p[1], p[2]) < .45 for p in points)


def line_inside(model, part, wanted=near_collar, facing=None):
    """Give the cloth around the neck, or all wanted triangles, an inner side.

    facing(points, normals), if given, chooses the triangles instead.
    """
    inv = ogf.inverse(model.pose['bip01_head'])
    points = [ogf.apply(inv, part.position(v)) for v in part.vertices]
    start = 0 if part.links == 1 else part.links
    copies, extra = {}, []
    for t in part.triangles:
        corners = [points[i] for i in t]
        if facing:
            turn = [part.vertices[i][start + 3:start + 6] for i in t]
            chosen = facing(corners, [[sum(inv[0][r][k] * n[k] for k in range(3)) for r in range(3)] for n in turn])
        else:
            chosen = wanted(corners)
        if not chosen:
            continue
        turned = []
        for i in t:
            if i not in copies:
                copies[i] = len(part.vertices)
                vertex = list(part.vertices[i])
                for k in range(start + 3, start + 6):
                    vertex[k] = -vertex[k]
                part.vertices.append(vertex)
            turned.append(copies[i])
        extra.append((turned[0], turned[2], turned[1]))
    assert len(part.vertices) < 65536
    part.triangles = list(part.triangles) + extra
