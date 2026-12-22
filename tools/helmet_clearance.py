"""Head-local donor clearance; call once after head selection, before transfer/remap."""
import math
import splice_ogf as ogf

def fit_helmet(ident, model, parts):
    """Mutate only selected helmet vertices, retaining topology, weights and UVs."""
    if ident not in {'steel', 'ach7', 'exo', 'ppm88', 'gp10', 'm50', 'ssp99'}:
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
            sx, dx, sz, dz = 1., .024, 1.075, .00675
        elif ident == 'm50':
            dx = .024
        elif ident == 'ssp99':
            # Uniform reduction about the cranial centre, not the neck origin.
            sx = sy = sz = .90
            dx, dz = .08*(1-sx), .02*(1-sz)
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
