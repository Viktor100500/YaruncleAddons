"""Close Dolg 2_24's rear cut in donor rest coordinates, preserving original skin.
No resources embedded. Added nape uses the Dolg atlas' left fabric region.
"""
import collections
import math
import splice_ogf as ogf


def fix_dolg(model, part):
    assert part.texture.lower() == 'act\\act_face_dolg_01'
    assert part.links == 2
    start = part.links
    original = len(part.vertices)
    to = ogf.inverse(model.pose['bip01_head'])
    points = [ogf.apply(to, part.position(v)) for v in part.vertices]
    keys = [tuple(round(x, 5) for x in p) for p in points]
    edges = collections.defaultdict(list)
    for tri in part.triangles:
        for a, b in zip(tri, tri[1:] + tri[:1]):
            edges[tuple(sorted((keys[a], keys[b])))].append((a, b))
    boundary = [e[0] for e in edges.values() if len(e) == 1]
    adj = collections.defaultdict(list)
    representatives = {}
    for a, b in boundary:
        adj[keys[a]].append(keys[b]); adj[keys[b]].append(keys[a])
        representatives[keys[a]] = a; representatives[keys[b]] = b
    # Largest closed cut includes crown, both ears and neck bottom.
    unseen = set(adj); components = []
    while unseen:
        stack = [min(unseen)]; comp = set()
        while stack:
            k = stack.pop()
            if k in comp:
                continue
            comp.add(k); unseen.discard(k); stack.extend(adj[k])
        components.append(comp)
    comp = max(components, key=len)
    assert len(comp) == 45 and all(len(adj[k]) == 2 for k in comp), 'unexpected Dolg rear contour'
    first = min(comp); order = [first]; prev = None; cur = first
    while True:
        nxt = next(k for k in adj[cur] if k != prev)
        if nxt == first:
            break
        order.append(nxt); prev, cur = cur, nxt
    assert len(order) == len(comp)
    originals = [representatives[k] for k in order]
    rim = [points[i] for i in originals]
    # The original cut supplies exact seam coordinates and weights. New UV seam
    # vertices are coincident; no original position/UV/weight/normal is changed.
    lengths = [math.dist(a,b) for a,b in zip(rim,rim[1:]+rim[:1])]
    cumulative = [0.]
    for length in lengths[:-1]: cumulative.append(cumulative[-1]+length)
    # The inferior starting point is followed along the real contour; regular
    # inner rings distribute vertices by arc length, removing the ear notches.
    direction = 1 if rim[1][1] < rim[0][1] else -1
    angles = [math.pi+direction*2*math.pi*d/sum(lengths) for d in cumulative]
    rings = []
    new_local = {}
    for r in [1.0, .85, .65, .4, .16]:
        ring = []
        for i, point, angle in zip(originals, rim, angles):
            x, y, z = point
            blend = math.sqrt(1-r)
            local = [(1-blend)*(.075+r*(x-.075)) + blend*(.075+.12*r*math.cos(angle)),
                     (1-blend)*(-.003+r*(y+.003)) + blend*(-.003+.075*r*math.sin(angle)), 0.]
            lower = min(1., max(.3, (local[0]+.07)/.10))
            local[2] = z*r - .09*math.sqrt(max(0,1-r*r))*lower
            v = list(part.vertices[i])
            v[start:start+3] = ogf.apply(model.pose['bip01_head'], local)
            # First ring keeps original skinning exactly; inner rings smoothly
            # approach rigid head influence without extra bones or parts.
            if r < 1:
                head = model.bones.index('bip01_head')
                weights = dict(part.weights(v))
                other = next((b for b in weights if b != head), head)
                wh = r * weights.get(head, 0) + (1-r)
                v[:2] = [other, head]; v[start+12] = wh
            v[-2:] = [.035 + .265 * (local[1] + .09)/.18,
                       .40 + .50 * (.19-local[0])/.32]
            idx = len(part.vertices); part.vertices.append(v)
            new_local[idx] = local; ring.append(idx)
        rings.append(ring)
    pole = list(part.vertices[originals[0]])
    pole[:2] = [model.bones.index('bip01_head')]*2
    pole[start+12] = 0.0
    pole[start:start+3] = ogf.apply(model.pose['bip01_head'], [.075, -.003, -.09])
    pole[-2:] = [.163, .627]
    apex = len(part.vertices); part.vertices.append(pole); new_local[apex] = [.075,-.003,-.09]
    source_edge = next((a,b) for a,b in boundary if (keys[a] == order[0] and keys[b] == order[1]) or (keys[b] == order[0] and keys[a] == order[1]))
    new_triangles = []
    def add(a,b,c):
        q = [new_local[n] for n in (a,b,c)]
        # Only the lower neck remains open. The head cut itself is completely
        # sewn to ring zero above this deliberate inferior opening.
        if max(p[0] for p in q) < -.075:
            return
        # Construction walks outer[j] -> inner[k] -> outer[k], so its outer
        # edge runs backwards around the contour. Match source winding globally.
        if keys[source_edge[0]] != order[0]:
            b,c = c,b
        new_triangles.append((a,b,c))
    for outer, inner in zip(rings, rings[1:]):
        for j in range(len(order)):
            k = (j+1)%len(order)
            add(outer[j],inner[j],inner[k]); add(outer[j],inner[k],outer[k])
    for j in range(len(order)):
        add(rings[-1][j],apex,rings[-1][(j+1)%len(order)])
    # Area weighted normals and UV tangent frame for additions only.
    normals = {i:[0.,0.,0.] for i in new_local}
    for t in new_triangles:
        a,b,c = [part.position(part.vertices[i]) for i in t]
        u = [b[k]-a[k] for k in range(3)]; v = [c[k]-a[k] for k in range(3)]
        n = [u[1]*v[2]-u[2]*v[1],u[2]*v[0]-u[0]*v[2],u[0]*v[1]-u[1]*v[0]]
        for i in t:
            normals[i] = [normals[i][k]+n[k] for k in range(3)]
    def unit(v):
        mag = math.sqrt(sum(x*x for x in v))
        return [x/(mag or 1) for x in v]
    for i,n in normals.items():
        n = unit(n)
        if not any(n):
            continue  # unused inferior vertices are removed below
        # Texture U follows head lateral axis; orthogonalize against the normal.
        lateral = ogf.apply((model.pose['bip01_head'][0], [0,0,0]), [0,1,0])
        tangent = unit([lateral[k]-sum(a*b for a,b in zip(lateral,n))*n[k] for k in range(3)])
        binormal = [n[1]*tangent[2]-n[2]*tangent[1],n[2]*tangent[0]-n[0]*tangent[2],n[0]*tangent[1]-n[1]*tangent[0]]
        part.vertices[i][start+3:start+12] = n+tangent+binormal
    part.triangles.extend(new_triangles)
    # Remove only newly generated unused vertices; originals retain their indices.
    used = set(i for t in part.triangles for i in t)
    ids = list(range(original)) + [i for i in range(original,len(part.vertices)) if i in used]
    remap = {i:j for j,i in enumerate(ids)}
    part.vertices = [part.vertices[i] for i in ids]
    part.triangles = [tuple(remap[i] for i in t) for t in part.triangles]
    return part
