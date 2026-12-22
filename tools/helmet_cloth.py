"""Fabric analogues of the shared cloth_mask item visual, on an actor skeleton.

The donor face supplies a fitted surface; only the nose/mouth patch is copied.
UVs stay inside the verified fabric rectangle of act_face_mask_04 (1024x512).
No game data is embedded here.
"""
import copy
import splice_ogf as ogf


def fabric_part(model, variant):
    part = copy.deepcopy(next(p for p in model.parts if p.texture.lower() == 'act\\act_face_07'))
    to_head = ogf.inverse(model.pose['bip01_head'])
    local = [ogf.apply(to_head, part.position(v)) for v in part.vertices]

    def inside(triangle):
        x, y, z = [sum(local[i][axis] for i in triangle) / 3 for axis in range(3)]
        # Top crosses the bridge of the nose, leaving eyes and chosen face visible.
        bottom = -0.012 if variant == 'clothmask' else -0.052 + 0.75 * abs(y)
        return bottom < x < 0.071 - 0.18 * abs(y) and abs(y) < 0.066 and z > 0.067

    part.keep(inside)
    for vertex in part.vertices:
        point = ogf.apply(to_head, part.position(vertex))
        # Clearance from the underlying face; preserve the actor's fitted profile.
        point[1] *= 1.045
        point[2] += 0.006
        start = 0 if part.links == 1 else part.links
        vertex[start:start + 3] = ogf.apply(model.pose['bip01_head'], point)
        u = (496 + 128 * min(1, max(0, (point[1] + .070) / .140))) / 1024
        v = (320 + 30 * min(1, max(0, (.075 - point[0]) / .135))) / 512
        uv = len(vertex) - (3 if part.links == 1 else 2)
        vertex[uv:uv + 2] = [u, v]
    part.texture = 'act\\act_face_mask_04'
    part.chunks = [(i, (part.texture.encode('ascii') + b'\0' + data.split(b'\0', 1)[1])
                   if i == ogf.TEXTURE else data) for i, data in part.chunks]
    assert part.vertices and part.triangles
    return part
