"""Small mesh helpers on numpy arrays, in the head bone's frame.

x up, y sideways, z forward, metres.
"""
import collections
import copy
import math
import struct

import numpy as np

import splice_ogf as ogf
from helmet_collar import blend, four_links


def frame(model):
    inv = ogf.inverse(model.pose['bip01_head'])
    return np.array(inv[0]), np.array(inv[1])


def points_of(model, part):
    turn, shift = frame(model)
    start = 0 if part.links == 1 else part.links
    return np.array([v[start:start + 3] for v in part.vertices]) @ turn.T + shift


def corners(model, parts):
    """Triangles of all parts, n x 3 x 3."""
    found = [points_of(model, p)[np.array(p.triangles, int)] for p in parts if p.triangles]
    return np.concatenate(found) if found else np.zeros((0, 3, 3))


def shift_part(model, part, offset):
    """Copy of part moved by offset, given in the head's frame."""
    turn = np.array(model.pose['bip01_head'][0])
    move = turn @ np.array(offset, float)
    start = 0 if part.links == 1 else part.links
    result = copy.copy(part)
    result.chunks, result.vertices = list(part.chunks), []
    x, y, z = move.tolist()
    for vertex in part.vertices:
        vertex = list(vertex)
        vertex[start] += x
        vertex[start + 1] += y
        vertex[start + 2] += z
        result.vertices.append(vertex)
    return result


def ray(triangles, origins, ways, last=True):
    """Distance along each way to the last (or first) triangle hit; nan if none."""
    a, e1, e2 = triangles[:, 0], triangles[:, 1] - triangles[:, 0], triangles[:, 2] - triangles[:, 0]
    result = np.full(len(ways), np.nan)
    for i, (start, way) in enumerate(zip(origins, ways)):
        p = np.cross(way, e2)
        det = (e1 * p).sum(1)
        with np.errstate(divide='ignore', invalid='ignore'):
            s = start - a
            u = (s * p).sum(1) / det
            q = np.cross(s, e1)
            v = (q @ way) / det
            t = (e2 * q).sum(1) / det
            good = (np.abs(det) > 1e-13) & (u >= -1e-6) & (v >= -1e-6) & (u + v <= 1 + 1e-6) & (t > 1e-6)
        if good.any():
            result[i] = t[good].max() if last else t[good].min()
    return result


def cut_by(part, values):
    """(where values >= 0, where values < 0), cut exactly; either may be None."""
    values = [float(v) for v in values]
    if min(values) >= 0:
        return part, None
    if max(values) < 0:
        return None, part
    whole = copy.deepcopy(part)
    four_links(whole)
    made = {}

    def crossing(a, b):
        key = (min(a, b), max(a, b))
        if key not in made:
            a, b = key
            made[key] = len(whole.vertices)
            whole.vertices.append(blend(whole, whole.vertices[a], whole.vertices[b], values[a] / (values[a] - values[b])))
        return made[key]
    halves = []
    for side in (1, -1):
        triangles = []
        for t in whole.triangles:
            shape = []
            for a, b in zip(t, tuple(t[1:]) + tuple(t[:1])):
                if values[a] * side >= 0:
                    shape.append(a)
                if values[a] * values[b] < 0:
                    shape.append(crossing(a, b))
            if any(i < len(values) and values[i] * side > 0 for i in shape):
                triangles += [(shape[0], shape[j], shape[j + 1]) for j in range(1, len(shape) - 1)]
        half = copy.copy(whole)
        half.chunks, half.vertices, half.triangles = list(whole.chunks), [list(v) for v in whole.vertices], triangles
        half.keep(lambda t: True)
        halves.append(half if half.triangles else None)
    return tuple(halves)


def new_part(model, texture, shader, points, triangles, uv, weights):
    """A four-link part. weights: {bone number: share} per point."""
    points, triangles = np.asarray(points, float), np.asarray(triangles, int)
    normals = np.zeros_like(points)
    t = points[triangles]
    face = np.cross(t[:, 1] - t[:, 0], t[:, 2] - t[:, 0])
    # Points that share a place share the normal, across texture seams as well.
    names = {}
    group = np.array([names.setdefault(tuple(p), len(names)) for p in points.round(5).tolist()])
    total = np.zeros((len(names), 3))
    for k in range(3):
        np.add.at(total, group[triangles[:, k]], face)
    normals = total[group]
    normals /= np.maximum(np.linalg.norm(normals, axis=1), 1e-12)[:, None]
    side = np.cross(normals, [1., 0., 0.])
    weak = np.linalg.norm(side, axis=1) < 1e-4
    side[weak] = [0., 1., 0.]
    side /= np.linalg.norm(side, axis=1)[:, None]
    up = np.cross(normals, side)
    turn, shift = (np.array(x) for x in model.pose['bip01_head'])
    world = points @ turn.T + shift
    frames = [n @ turn.T for n in (normals, side, up)]
    vertices = []
    for i in range(len(points)):
        top = sorted(((b, w) for b, w in weights[i].items() if w > 1e-6), key=lambda x: -x[1])[:4]
        total_weight = sum(w for _, w in top)
        top = [(b, w / total_weight) for b, w in top]
        top += [(top[0][0], 0.)] * (4 - len(top))
        vertices.append([b for b, _ in top] + world[i].tolist() + frames[0][i].tolist() + frames[1][i].tolist()
                        + frames[2][i].tolist() + [w for _, w in top[:3]] + [float(uv[i][0]), float(uv[i][1])])
    low, high = world.min(0).tolist(), world.max(0).tolist()
    flat = [int(i) for t in triangles for i in t]
    raw = struct.pack('<II', 4, len(vertices)) + b''.join(struct.pack(ogf.LAYOUT[4], *v) for v in vertices)
    return ogf.Part(ogf.pack([
        (ogf.HEADER, ogf.header(4, ogf.STATIC_SKINNED, 0, low, high)),
        (ogf.TEXTURE, texture.encode('ascii') + b'\0' + shader.encode('ascii') + b'\0'),
        (ogf.VERTICES, raw), (ogf.INDICES, struct.pack('<I%dH' % len(flat), len(flat), *flat))]))


def rim_edges(points, triangles):
    """Open edges, by welded position: list of (point, point)."""
    keys = [tuple(p) for p in np.asarray(points).round(4).tolist()]
    count = collections.Counter()
    for t in triangles:
        for a, b in zip(t, tuple(t[1:]) + tuple(t[:1])):
            if keys[a] != keys[b]:
                count[tuple(sorted((keys[a], keys[b])))] += 1
    return [edge for edge, n in count.items() if n == 1]


def turned(degrees):
    a = math.radians(degrees)
    return np.array([[math.cos(a), 0, -math.sin(a)], [0, 1, 0], [math.sin(a), 0, math.cos(a)]])
