"""Cloth mask and bandana: the half mask printed on a donor's face, cut out along
its painted edge, lifted off the skin and laid over every aligned face.

No game data is embedded here.
"""
import copy

import splice_ogf as ogf
from helmet_collar import blend, four_links, line_inside
from helmet_skull import move

# Painted edges in the donor atlas, left half, mirrored at MIDDLE.
MIDDLE = .55
WHOLE_SIDE = 1  # of y, the side dropped before mirroring
PAINTED = ((.300, .600), (.344, .470), (.400, .536), (.450, .580), (.550, .594))
# The print ends under the nose; the cut goes over it, as a real mask is worn.
TOP = ((.300, .600), (.344, .470), (.400, .474), (.450, .472), (.500, .466), (.550, .462))
BOTTOM = ((.300, .700), (.345, .775), (.390, .816), (.480, .864), (.550, .872))
TEXTURES = {'clothmask': 'act\\act_face_mask_04', 'bandana': 'act\\act_face_mono_02'}


def _edge(points, u):
    u = min(u, 2 * MIDDLE - u)
    if u <= points[0][0]:
        return points[0][1]
    for (a, low), (b, high) in zip(points, points[1:]):
        if u <= b:
            return low + (high - low) * (u - a) / (b - a)
    return points[-1][1]


def _outside(vertex):
    u, v = vertex[-2:]
    return max(_edge(TOP, u) - v, v - _edge(BOTTOM, u), .305 - min(u, 2 * MIDDLE - u))


def _weave(vertex):
    """Continue the printed weave above the painted edge by folding it back."""
    edge = _edge(PAINTED, vertex[-2]) + .012
    if vertex[-1] < edge:
        vertex[-1] = edge + (edge - vertex[-1]) * .5


def _split(part):
    """Halve every edge, so that the curved cut stays smooth."""
    middle, triangles = {}, []

    def half(a, b):
        key = (min(a, b), max(a, b))
        if key not in middle:
            middle[key] = len(part.vertices)
            part.vertices.append(blend(part, part.vertices[a], part.vertices[b], .5))
        return middle[key]
    for a, b, c in part.triangles:
        ab, bc, ca = half(a, b), half(b, c), half(c, a)
        triangles += [(a, ab, ca), (ab, b, bc), (ca, bc, c), (ab, bc, ca)]
    part.triangles = triangles


def _mirror(model, part):
    """The donor's print is whole on one side only: use that side twice."""
    pose = model.pose['bip01_head']
    inv = ogf.inverse(pose)
    start, count = 0 if part.links == 1 else part.links, len(part.vertices)
    for vertex in part.vertices[:count]:
        other = list(vertex)
        for block in range(4):
            at = start + block * 3
            origin = block == 0
            q = [sum(inv[0][r][k] * other[at + k] for k in range(3)) + inv[1][r] * origin for r in range(3)]
            q[1] = -q[1]
            other[at:at + 3] = [sum(pose[0][r][k] * q[k] for k in range(3)) + pose[1][r] * origin for r in range(3)]
        part.vertices.append(other)
    part.triangles += [(a + count, c + count, b + count) for a, b, c in part.triangles]


def fabric_part(model, variant, every, middle):
    """model: the aligned donor whose face wears the printed mask."""
    part = copy.deepcopy(next(p for p in model.parts if p.texture.lower() == TEXTURES['clothmask']))
    four_links(part)
    # Only the neighbourhood of the mask is worth splitting.
    part.keep(lambda t: min(_outside(part.vertices[i]) for i in t) < .06)
    _split(part)
    inv = ogf.inverse(model.pose['bip01_head'])
    side = [ogf.apply(inv, part.position(v))[1] for v in part.vertices]
    out = [max(_outside(v), WHOLE_SIDE * y) for v, y in zip(part.vertices, side)]
    made, triangles = {}, []

    def crossing(a, b):
        key = (min(a, b), max(a, b))
        if key not in made:
            a, b = key
            made[key] = len(part.vertices)
            part.vertices.append(blend(part, part.vertices[a], part.vertices[b], out[a] / (out[a] - out[b])))
        return made[key]
    for t in part.triangles:
        shape = []
        for a, b in zip(t, t[1:] + t[:1]):
            if out[a] <= 0:
                shape.append(a)
            if (out[a] < 0 < out[b]) or (out[b] < 0 < out[a]):
                shape.append(crossing(a, b))
        triangles += [(shape[0], shape[j], shape[j + 1]) for j in range(1, len(shape) - 1)]
    part.triangles = triangles
    part.keep(lambda t: True)
    _mirror(model, part)
    assert len(part.triangles) > 200, 'cloth donor changed'

    for vertex in part.vertices:
        _weave(vertex)

    def lay(q):
        # Cover every nose and chin, but do not stand off the cheeks for one face's ears.
        front, side = every.fit(q, .0025, .001), middle.fit(q, .0035, .001)
        share = min(1, max(0, (q[2] - .060) / .030))
        return [a + (b - a) * share for a, b in zip(side, front)]
    move(model, part, lay)
    line_inside(model, part, lambda points: True)
    part.texture = TEXTURES[variant]
    part.chunks = [(i, (part.texture.encode('ascii') + b'\0' + data.split(b'\0', 1)[1])
                    if i == ogf.TEXTURE else data) for i, data in part.chunks]
    return part
