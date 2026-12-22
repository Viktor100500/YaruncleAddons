"""Collar topology, rotation, and radial opacity without game resources."""
import math
from pathlib import Path
import sys
import types
import unittest
sys.path.insert(0,str(Path(__file__).resolve().parents[1]/'tools'))
import helmet_neck as neck
import splice_ogf as ogf

class CollarTest(unittest.TestCase):
    def test_closed_outward_and_pose_independent(self):
        for angles in [(0,0,0),(.2,.8,-.4)]:
            model=types.SimpleNamespace(bones=['bip01_neck','bip01_head'],pose={'bip01_head':(ogf.rotation(*angles),[.3,1.7,-.4])})
            part=neck.neck_part(model)
            self.assertTrue(neck.validate_neck(model,part)['watertight'])
            # Every horizontal ray from the neck axis crosses the side surface.
            inv=ogf.inverse(model.pose['bip01_head'])
            points=[ogf.apply(inv,part.position(v)) for v in part.vertices]
            for height in [-.16,-.10,-.04]:
                for angle in range(0,360,15):
                    direction=[0,math.sin(math.radians(angle)),math.cos(math.radians(angle))]
                    origin=[height,0,-.008];hits=0
                    for a,b,c in part.triangles:
                        q0,q1,q2=[points[i] for i in (a,b,c)]
                        def sub(a,b):return [a[i]-b[i] for i in range(3)]
                        def dot(a,b):return sum(x*y for x,y in zip(a,b))
                        def cross(a,b):return [a[1]*b[2]-a[2]*b[1],a[2]*b[0]-a[0]*b[2],a[0]*b[1]-a[1]*b[0]]
                        e1,e2=sub(q1,q0),sub(q2,q0);h=cross(direction,e2);det=dot(e1,h)
                        if abs(det)<1e-9:continue
                        s=sub(origin,q0);u=dot(s,h)/det;q=cross(s,e1);v=dot(direction,q)/det;t=dot(e2,q)/det
                        hits += t>0 and u>=-1e-7 and v>=-1e-7 and u+v<=1+1e-7
                    self.assertGreater(hits,0,(height,angle))

if __name__=='__main__':unittest.main()
