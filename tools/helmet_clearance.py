"""Head-local donor clearance; call once after head selection, before transfer/remap."""
import math
import splice_ogf as ogf
from helmet_skull import move, outer_points

def fit_helmet(ident, model, parts):
    """Mutate only selected helmet vertices, retaining topology, weights and UVs."""
    if ident not in {'steel', 'ach7', 'exo', 'ppm88', 'gp10', 'm50'}:
        return parts
    pose = model.pose['bip01_head']
    inv = ogf.inverse(pose)
    for part in parts:
        material = part.texture.lower()
        sx, sy, sz, dx, dz = 1., 1., 1., 0., 0.
        if ident == 'steel':
            sx, sz, dx, dz = 1.06, 1.18, .0012, .0096
        elif ident == 'ach7' and 'helmet_ach' in material:
            sx, dx = 1.04, -.0012
        elif ident == 'exo':
            dz = 0. if 'armor_military' in material else .018
            if 'armor_military' in material:
                sx, dx = 1.05, .001
        elif ident == 'ppm88':
            sx, dx, sz, dz = 1., .004, 1.075, .00675
        elif ident == 'm50':
            dx = .004
        elif ident == 'gp10':
            sz, dz = 1.16, .0144
        start = 0 if part.links == 1 else part.links
        for vertex in part.vertices:
            x,y,z = ogf.apply(inv, part.position(vertex))
            vertex[start:start+3] = ogf.apply(pose, (sx*x+dx,sy*y,sz*z+dz))
            # Affine inverse transpose preserves shading normals; tangents use J.
            for block in range(1,4):
                off = start+3*block
                v = ogf.apply((inv[0],(0,0,0)),vertex[off:off+3])
                v = (v[0]/sx,v[1]/sy,v[2]/sz) if block==1 else (v[0]*sx,v[1]*sy,v[2]*sz)
                length = math.sqrt(sum(a*a for a in v)) or 1.
                vertex[off:off+3] = ogf.apply((pose[0],(0,0,0)),[a/length for a in v])
    return parts


def rest_straps(ident, model, parts, skull):
    """Lay the edges and the straps of a soft mask on the head."""
    if ident not in {'m40', 'm50', 'ppm88'}:
        return
    def lay(q):
        fitted = skull.fit(q, .002, .003)
        top = (q[0] - .100) / .025
        edge = (.085 - q[2]) / .020 if math.dist(q, fitted) < .022 else 0.
        weight = min(1, max(0, top, edge))
        return [a + (b - a) * weight for a, b in zip(q, fitted)]
    for part in parts:
        if 'glass' not in part.texture.lower():
            move(model, part, lay)


def clear_nape(ident, model, parts, skull):
    """Widen the back of an open hard helmet over the hair of every face.

    The chin strap and the hem at the neck stay where they were.
    """
    if ident not in {'sphere08', 'exo', 'ach7', 'steel'}:
        return
    # The nape panel of this one is short and slants towards the neck.
    slanted = ident == 'sphere08'
    low, inner, limit = (.025, .060, .045) if slanted else (.010, .070, .018)
    tight = [q for part in parts if 'glass' not in part.texture.lower() for q in outer_points(model, part)
             # The rim and the padding under the shell are no measure for it.
             if q[0] > low and math.hypot(q[1], q[2]) > inner]
    room = skull.widen(tight, .003, lambda q: (min(1, max(0, (.050 - q[2]) / .050))
                                              * min(1, max(0, (q[0] + .040) / .050))), limit)
    for part in parts:
        move(model, part, room)
