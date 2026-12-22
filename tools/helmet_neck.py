"""Continuous opaque collar under every replaceable head, in target rest pose.

The separate body part is never a hideable skin-neck part. No outfit vertices
are moved. UVs use the same verified fabric patch as helmet_cloth.py.
"""
import collections
import math
import struct
import splice_ogf as ogf

TEXTURE = 'act\\act_face_mask_04'
SEGMENTS = 32


def components(model, part):
    """Weld position seams for connectivity; never weld the actual mesh."""
    inv = ogf.inverse(model.pose['bip01_head'])
    points = [ogf.apply(inv, part.position(v)) for v in part.vertices]
    keys = [tuple(round(x, 5) for x in p) for p in points]
    adjacent = collections.defaultdict(set)
    for tri in part.triangles:
        for a in tri:
            adjacent[keys[a]].update(keys[b] for b in tri)
    unseen = set(adjacent)
    result = []
    while unseen:
        stack = [min(unseen)]; found = set()
        while stack:
            p = stack.pop()
            if p in found:
                continue
            found.add(p); unseen.discard(p); stack.extend(adjacent[p] - found)
        result.append(([t for t in part.triangles if keys[t[0]] in found], found))
    return result


def clean_helmet(ident, model, parts):
    """Remove the verified steel donor's disconnected collar, keeping straps.

    No generic size filter: small isolated glass, filters and buckles are real.
    The spatial guard prevents a future donor change from deleting helmet parts.
    """
    removed = 0
    if ident != 'steel':
        return removed
    for part in parts:
        if part.texture.lower() != 'act\\act_stalker_nebo_2':
            continue
        rejected = set()
        for triangles, points in components(model, part):
            low = [min(p[k] for p in points) for k in range(3)]
            high = [max(p[k] for p in points) for k in range(3)]
            if len(triangles) == 18 and low[0] < -.08 and high[0] < .045:
                rejected.update(map(tuple, triangles))
        if rejected:
            removed += len(rejected)
            part.keep(lambda t: tuple(t) not in rejected)
    return removed


def neck_part(model):
    """Return a watertight, anatomically compact, two-bone cloth collar."""
    head = model.bones.index('bip01_head')
    neck = model.bones.index('bip01_neck')
    vertices, triangles, local = [], [], []
    # x is up, y lateral, z forward. The raised rear rim overlaps the nape;
    # its front drops under the jaw. Inferior rings disappear into the collar.
    rings = [(-.180,.092,.082,.0),(-.115,.078,.070,.15),
             (-.055,.067,.065,.52),(.065,.067,.074,1.)]
    for level,(height,ry,rz,wh) in enumerate(rings):
        for j in range(SEGMENTS):
            angle = 2*math.pi*j/SEGMENTS
            y,z = ry*math.sin(angle), rz*math.cos(angle)-.008
            x = height
            if level == len(rings)-1:
                x += -.045*math.cos(angle) # rear .110 / front .020
            q = [x,y,z]; local.append(q)
            position = ogf.apply(model.pose['bip01_head'],q)
            n = [0,math.sin(angle),math.cos(angle)]
            tangent = [0,math.cos(angle),-math.sin(angle)]
            # Rotate all tangent-frame vectors into the target skeleton pose.
            rotate = (model.pose['bip01_head'][0],[0,0,0])
            n = ogf.apply(rotate,n); tangent = ogf.apply(rotate,tangent)
            binormal = [n[1]*tangent[2]-n[2]*tangent[1], n[2]*tangent[0]-n[0]*tangent[2], n[0]*tangent[1]-n[1]*tangent[0]]
            u = (496+128*j/SEGMENTS)/1024
            v = (320+30*level/(len(rings)-1))/512
            vertices.append([neck,head]+position+n+tangent+binormal+[wh,u,v])
    for ring in range(len(rings)-1):
        for j in range(SEGMENTS):
            k=(j+1)%SEGMENTS; a=ring*SEGMENTS+j;b=ring*SEGMENTS+k;c=(ring+1)*SEGMENTS+j;d=(ring+1)*SEGMENTS+k
            triangles.extend([(a,b,c),(b,d,c)])
    # Caps are triangulated as fans using ring vertices: no exposed hollow tube.
    for j in range(1,SEGMENTS-1):
        triangles.append((0,j+1,j))
        at=(len(rings)-1)*SEGMENTS
        triangles.append((at,at+j,at+j+1))
    triangles = [(a,c,b) for a,b,c in triangles]
    low=[min(v[k] for v in local) for k in range(3)]
    high=[max(v[k] for v in local) for k in range(3)]
    raw = struct.pack('<II',2,len(vertices))+b''.join(struct.pack(ogf.LAYOUT[2],*v) for v in vertices)
    flat=[i for t in triangles for i in t]
    data=ogf.pack([(ogf.HEADER,ogf.header(4,ogf.STATIC_SKINNED,0,low,high)),
                   (ogf.TEXTURE,TEXTURE.encode()+b'\0models\\model_pn\0'),
                   (ogf.VERTICES,raw),(ogf.INDICES,struct.pack('<I%dH'%len(flat),len(flat),*flat))])
    return ogf.Part(data)


def validate_neck(model, part):
    """Cheap validation for each of the 201 generated collar parts."""
    assert part.texture == TEXTURE and part.links == 2
    assert len(part.vertices)==128 and len(part.triangles)==252
    edges=collections.Counter(tuple(sorted((a,b))) for t in part.triangles for a,b in zip(t,t[1:]+t[:1]))
    assert set(edges.values())=={2}, 'collar must be watertight'
    directed=collections.Counter((a,b) for t in part.triangles for a,b in zip(t,t[1:]+t[:1]))
    assert all(directed[a,b]==directed[b,a] for a,b in directed), 'inconsistent winding'
    inv=ogf.inverse(model.pose['bip01_head'])
    points=[ogf.apply(inv,part.position(v)) for v in part.vertices]
    volume = sum(sum(points[a][k]*([points[b][1]*points[c][2]-points[b][2]*points[c][1],points[b][2]*points[c][0]-points[b][0]*points[c][2],points[b][0]*points[c][1]-points[b][1]*points[c][0]])[k] for k in range(3)) for a,b,c in part.triangles)/6
    assert volume > .001, 'inward winding'
    assert min(p[0] for p in points)<-.179 and max(p[0] for p in points)>.059
    for v in part.vertices:
        assert {model.bones[b] for b,w in part.weights(v)} <= {'bip01_head','bip01_neck'}
        assert all(0<=w<=1 for b,w in part.weights(v))
        assert .484<=v[-2]<=.610 and .624<=v[-1]<=.685
    return {'vertices':len(part.vertices),'triangles':len(part.triangles),'watertight':True}


def finish_helmet(ident, model, parts):
    """Clip the scientist hood's ragged head-share cut to an even collar rim.

    Applied after fitting. Glass and all other donor materials are untouched.
    Intersections retain interpolated UVs, normals and exact two-bone weights.
    """
    if ident != 'ssp99':
        return
    inv=ogf.inverse(model.pose['bip01_head'])
    for part in parts:
        if part.texture.lower() != 'act\\act_scientist_suit_red':
            continue
        assert part.links == 2
        converted=[]
        for vertex in part.vertices:
            weights=part.weights(vertex)
            bones=[b for b,w in weights]+[weights[0][0]]*2
            values=[w for b,w in weights]+[0.,0.]
            converted.append(bones+vertex[2:14]+values[:3]+vertex[-2:])
        part.vertices=converted;part.links=4;part.format=4
        points=[ogf.apply(inv,part.position(v)) for v in part.vertices]
        vertices=list(part.vertices); triangles=[]; intersections={}
        def intersect(a,b):
            key=tuple(sorted((a,b)))
            if key in intersections:return intersections[key]
            factor=(.055-points[a][0])/(points[b][0]-points[a][0])
            av,bv=part.vertices[a],part.vertices[b]
            out=[x+(y-x)*factor for x,y in zip(av,bv)]
            weights=collections.defaultdict(float)
            for v,wfactor in [(av,1-factor),(bv,factor)]:
                for bone,w in part.weights(v):weights[bone]+=w*wfactor
            weights={b:w for b,w in weights.items() if w>1e-7}
            assert len(weights)<=4, 'unexpected hood rim skinning'
            bones=list(weights)
            values=[weights[b] for b in bones]
            while len(bones)<4:bones.append(bones[0]);values.append(0.)
            out[:4]=bones;out[16:19]=values[:3]
            for start in (7,10,13):
                length=math.sqrt(sum(x*x for x in out[start:start+3]))
                if length:out[start:start+3]=[x/length for x in out[start:start+3]]
            index=len(vertices);vertices.append(out);intersections[key]=index
            return index
        for tri in part.triangles:
            poly=[]
            for a,b in zip(tri,tri[1:]+tri[:1]):
                inside_a=points[a][0]>=.055;inside_b=points[b][0]>=.055
                if inside_a:poly.append(a)
                if inside_a!=inside_b:poly.append(intersect(a,b))
            for j in range(1,len(poly)-1):triangles.append((poly[0],poly[j],poly[j+1]))
        part.vertices=vertices;part.triangles=triangles;part.keep(lambda t:True)
