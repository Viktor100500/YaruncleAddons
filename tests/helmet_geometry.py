"""Resource-free geometry regressions; optionally check the private GP-5 donor.
Usage: python3 tests/helmet_geometry.py [--gp5-donor PATH]
"""
import argparse
import copy
import math
from pathlib import Path
import sys
sys.path.insert(0,str(Path(__file__).resolve().parents[1]/'tools'))
import splice_ogf as ogf
from helmet_clearance import fit_helmet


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
    cases=[('steel','steel',.1072,.3636),('ach7','helmet_ach',.1028,.3),('exo','armor_military',.106,.3),('exo','glass',.1,.318),('ppm88','mask',.104,.32925),('gp10','mask',.1,.3624),('m50','mask',.104,.3)]
    for ident,material,x,z in cases:
        part=Part(material);original=copy.deepcopy(part)
        fit_helmet(ident,Model(),[part])
        assert abs(part.vertices[0][0]-x)<1e-7 and abs(part.vertices[0][2]-z)<1e-7
        assert abs(part.vertices[0][1]-.2)<1e-7 and part.vertices[0][-3:]==original.vertices[0][-3:]
        assert part.triangles==original.triangles
    untouched=Part('face');original=copy.deepcopy(untouched.vertices)
    fit_helmet('f07',Model(),[untouched]);assert untouched.vertices==original
    print('PASS helmet clearance transforms, topology/UV/skinning and unrelated donor preservation')

def check_skull():
    from helmet_skull import CENTRE, Skull
    skull=Skull([],1.);radius=.1
    from helmet_skull import ROWS, COLUMNS
    skull.grid={(r,c):radius for r in range(ROWS) for c in range(COLUMNS)}
    away=lambda q:math.dist(q,CENTRE)
    inside=[CENTRE[0],CENTRE[1],CENTRE[2]-.08];lining=[CENTRE[0],CENTRE[1],CENTRE[2]-.07];front=[CENTRE[0],CENTRE[1],CENTRE[2]+.08]
    change=skull.widen([inside],.009,lambda q:1.)
    assert abs(away(change(inside))-.109)<1e-9
    assert away(change(inside))>away(change(lining)), 'layers must keep their order'
    assert change(front)==front, 'opposite side must stay'
    assert skull.widen([inside],.009,lambda q:0.)(inside)==inside
    print('PASS helmet widening: clearance, layer order and locality')

def check_tuck():
    from helmet_skull import CENTRE, Inside, ROWS, COLUMNS
    class Part:
        links=1
        triangles=[(0,0,0),(1,1,1)]
        def __init__(self,points):self.vertices=[list(p)+[0.]*9+[0.,0.,0] for p in points]
        def position(self,v):return v[:3]
    class Model:pose={'bip01_head':([[1,0,0],[0,1,0],[0,0,1]],[0,0,0])}
    hood=Inside(Model(),[])
    hood.grid={(r,c):.100 for r in range(ROWS) for c in range(COLUMNS)}
    ear=[CENTRE[0],CENTRE[1]+.106,CENTRE[2]];jaw=[CENTRE[0],CENTRE[1],CENTRE[2]+.080]
    part=Part([ear,jaw]);hood.tuck(Model(),[part],[part],.004)
    assert abs(math.dist(part.vertices[0][:3],CENTRE)-.096)<1e-9, 'hair must stay under the hood'
    assert part.vertices[1][:3]==jaw, 'the face must stay'
    print('PASS hair under a hood: clearance and locality')

def check_hose_bend():
    from helmet_hose import _turn, _bezier, _unit
    a,b=_unit([1,2,3]),_unit([-2,1,.5])
    assert math.dist(_turn(a,b,a),b)<1e-9 and abs(math.dist(_turn(a,b,[.1,.2,-.1]),(0,0,0))-math.dist([.1,.2,-.1],(0,0,0)))<1e-9
    assert _bezier([0,0,0],[1,0,0],[1,1,0],[0,1,0],1)==[0,1,0]
    print('PASS hose rings turn without stretching')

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
    parser=argparse.ArgumentParser(description=__doc__);parser.add_argument('--gp5-donor',type=Path);args=parser.parse_args()
    check_clearance()
    check_skull()
    check_tuck()
    check_hose_bend()
    if args.gp5_donor:check_gp5(args.gp5_donor)
