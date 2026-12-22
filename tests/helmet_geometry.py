"""Resource-free geometry regressions; optionally check the private Dolg donor.
Usage: python3 tests/helmet_geometry.py [--dolg-donor /private/2_24.ogf]
"""
import argparse
import collections
import copy
import math
from pathlib import Path
import struct
import sys
sys.path.insert(0,str(Path(__file__).resolve().parents[1]/'tools'))
import splice_ogf as ogf
from helmet_clearance import fit_helmet


def check_dolg(path):
    from helmet_nape import fix_dolg
    model=ogf.Model(str(path))
    part=next(p for p in model.parts if p.texture.lower()=='act\\act_face_dolg_01')
    original=copy.deepcopy(part)
    assert (len(part.vertices),len(part.triangles))==(865,935)
    inv=ogf.inverse(model.pose['bip01_head'])
    def boundary(p):
        points=[ogf.apply(inv,p.position(v)) for v in p.vertices]
        keys=[tuple(round(x,5) for x in q) for q in points]
        counts=collections.Counter(tuple(sorted((keys[a],keys[b]))) for t in p.triangles for a,b in zip(t,t[1:]+t[:1]))
        return counts
    before=boundary(part)
    adj=collections.defaultdict(set)
    for (a,b),n in before.items():
        if n==1:adj[a].add(b);adj[b].add(a)
    unseen=set(adj);components=[]
    while unseen:
        stack=[next(iter(unseen))];comp=set()
        while stack:
            k=stack.pop()
            if k in comp:continue
            comp.add(k);unseen.discard(k);stack.extend(adj[k])
        components.append(comp)
    contour=max(components,key=len)
    assert len(contour)==45
    cut={e for e,n in before.items() if n==1 and e[0] in contour and max(q[0] for q in e)>=-.075}
    assert cut
    fix_dolg(model,part)
    assert part.texture==original.texture and part.links==original.links
    assert part.triangles[:935]==list(map(tuple,original.triangles))
    layout=struct.Struct(ogf.LAYOUT[part.links])
    assert [layout.pack(*v) for v in part.vertices[:865]]==[layout.pack(*v) for v in original.vertices]
    after=boundary(part)
    assert all(after[e]==2 for e in cut), 'rear cut remains open above lower neck'
    directed=collections.defaultdict(list)
    points=[tuple(round(x,5) for x in ogf.apply(inv,part.position(v))) for v in part.vertices]
    for n,t in enumerate(part.triangles):
        for a,b in zip(t,t[1:]+t[:1]):
            ka,kb=points[a],points[b];directed[tuple(sorted((ka,kb)))].append((ka,kb,n>=935))
    for edge,uses in directed.items():
        if not any(u[2] for u in uses):continue
        if len(uses)==1:assert max(q[0] for q in edge)<-.075, 'new open head edge'
        else:
            assert len(uses)==2 and uses[0][:2]==uses[1][1::-1], 'inconsistent patch winding'
    assert len(part.vertices)>865 and len(part.triangles)>935
    assert set(i for t in part.triangles for i in t)==set(range(len(part.vertices)))
    for v in part.vertices[865:]:
        assert all(math.isfinite(x) for x in v)
        assert all(0<=b<len(model.bones) and 0<=w<=1 for b,w in part.weights(v))
        assert abs(sum(w for _,w in part.weights(v))-1)<1e-6
        assert all(0<=x<=1 for x in v[-2:])
    rebuilt=ogf.Part(part.build())
    assert rebuilt.triangles==part.triangles
    print('PASS Dolg: original 865 vertices/935 triangles packed-identical, rear seam closed, finite UV/weights and OGF roundtrip')


def check_clearance():
    class Model:
        pose={'bip01_head':(((1,0,0),(0,1,0),(0,0,1)),(0,0,0))}
    class Part:
        links=1
        triangles=[(0,0,0)]
        def __init__(self,texture):
            self.texture=texture
            self.vertices=[[.1,.2,.3, 1.,0.,0., 0.,1.,0., 0.,0.,1., .4,.5,3]]
        def position(self,v):return v[:3]
    cases=[('steel','steel',.1072,.3636),('ach7','helmet_ach',.1028,.3),('exo','armor_military',.106,.3),('exo','glass',.1,.318),('ppm88','mask',.124,.32925),('gp10','mask',.1,.3624),('m50','mask',.124,.3),('ssp99','shell',.098,.272)]
    for ident,material,x,z in cases:
        part=Part(material);original=copy.deepcopy(part)
        fit_helmet(ident,Model(),[part])
        assert abs(part.vertices[0][0]-x)<1e-7 and abs(part.vertices[0][2]-z)<1e-7
        assert abs(part.vertices[0][1]-(.18 if ident=='ssp99' else .2))<1e-7 and part.vertices[0][-3:]==original.vertices[0][-3:]
        assert part.triangles==original.triangles
    untouched=Part('face');original=copy.deepcopy(untouched.vertices)
    fit_helmet('f07',Model(),[untouched]);assert untouched.vertices==original
    print('PASS eight helmet clearance transforms, topology/UV/skinning and unrelated donor preservation')

def check_gp5(path):
    from helmet_filter import attach_gp5_filter, check_gp5_filter, GP5_FILTER
    class Source:
        def find(self,visual):return str(path)
    model=ogf.Model(str(path));parts=[]
    original=next(p for p in model.parts if p.texture.lower()==GP5_FILTER)
    attach_gp5_filter(Source(),model,parts)
    part=check_gp5_filter(model,parts)
    assert [v[-3:-1] if part.links==1 else v[-2:] for v in part.vertices]==[v[-3:-1] if original.links==1 else v[-2:] for v in original.vertices]
    assert list(map(tuple,part.triangles))==list(map(tuple,original.triangles))
    assert list(map(tuple,ogf.Part(part.build()).triangles))==list(map(tuple,part.triangles))
    for bad in ([], [part,part]):
        try:check_gp5_filter(model,bad)
        except AssertionError:pass
        else:raise AssertionError('missing/duplicate filter accepted')
    print('PASS native GP5 canister 175 vertices/228 triangles, source UV/topology, head weights, bounds and OGF roundtrip')

if __name__=='__main__':
    parser=argparse.ArgumentParser(description=__doc__);parser.add_argument('--dolg-donor',type=Path);parser.add_argument('--gp5-donor',type=Path);args=parser.parse_args()
    check_clearance()
    if args.dolg_donor:check_dolg(args.dolg_donor)

    if args.gp5_donor:check_gp5(args.gp5_donor)
