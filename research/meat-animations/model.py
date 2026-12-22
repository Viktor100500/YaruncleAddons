# builds labelled tin + 3D food per mutant; saves /tmp/g/build/<type>.blend and beauty render
from lib import *
import math,random,bmesh,mathutils
from mathutils import Vector,noise,Matrix
T=sys.argv[1]; BEAUTY=len(sys.argv)>2
os.makedirs('/tmp/g/build',exist_ok=True)
random.seed(hash(T)%1 or sum(map(ord,T)))
C=bpy.context.scene.collection
CX=-0.056; R=0.0505; Z0=0.0135; Z1=0.0586
def mat(name,cols,scale=60,rough=.45,bump=.4,detail=6,spots=None,dist=.0015):
    m=bpy.data.materials.new(name); m.use_nodes=True; nt=m.node_tree; b=nt.nodes['Principled BSDF']; b.inputs['Roughness'].default_value=rough
    b.inputs['Specular IOR Level'].default_value=.5
    tc=nt.nodes.new('ShaderNodeTexCoord'); n=nt.nodes.new('ShaderNodeTexNoise'); n.inputs['Scale'].default_value=scale; n.inputs['Detail'].default_value=detail; n.inputs['Roughness'].default_value=.65; n.inputs['Distortion'].default_value=.6
    nt.links.new(tc.outputs['Object'],n.inputs['Vector']); r=nt.nodes.new('ShaderNodeValToRGB'); nt.links.new(n.outputs['Fac'],r.inputs[0])
    e=r.color_ramp.elements; P=[.28,.45,.58,.75][:len(cols)] if len(cols)==4 else [.32,.5,.7][:len(cols)]
    while len(e)<len(cols): e.new(.5)
    for el,c,p in zip(e,cols,P): el.position=p; el.color=(*[ (int(c[i:i+2],16)/255)**2.2 for i in (0,2,4)],1)
    out=r.outputs[0]
    # charred edges via pointiness-like second noise
    n2=nt.nodes.new('ShaderNodeTexNoise'); n2.inputs['Scale'].default_value=scale*7; n2.inputs['Detail'].default_value=4; nt.links.new(tc.outputs['Object'],n2.inputs['Vector'])
    mx=nt.nodes.new('ShaderNodeMix'); mx.data_type='RGBA'; mx.blend_type='OVERLAY'; mx.inputs[0].default_value=.55; nt.links.new(out,mx.inputs[6]); nt.links.new(n2.outputs['Fac'],mx.inputs[7]); nt.links.new(mx.outputs[2],b.inputs['Base Color'])
    bp=nt.nodes.new('ShaderNodeBump'); bp.inputs['Strength'].default_value=bump; bp.inputs['Distance'].default_value=dist
    ad=nt.nodes.new('ShaderNodeMath'); ad.operation='ADD'; nt.links.new(n.outputs['Fac'],ad.inputs[0]); nt.links.new(n2.outputs['Fac'],ad.inputs[1]); nt.links.new(ad.outputs[0],bp.inputs['Height']); nt.links.new(bp.outputs[0],b.inputs['Normal'])
    return m
def obj(name,me,m,grp):
    o=bpy.data.objects.new(name,me); C.objects.link(o); me.materials.append(m); o['grp']=grp
    for p in me.polygons: p.use_smooth=True
    return o
def chunk(loc,size,m,grp,box=3.,sub=2,amp=.2,freq=2.2,rot=None,cuts=8):
    bm=bmesh.new(); bmesh.ops.create_icosphere(bm,subdivisions=sub,radius=1); sd=Vector((random.random()*50,random.random()*50,0))
    pl=[(Vector((random.gauss(0,1),random.gauss(0,1),random.gauss(0,1))).normalized(),random.uniform(.42,.72)) for _ in range(cuts)]
    for v in bm.verts:
        c=v.co.normalized(); k=(sum(abs(x)**box for x in c))**(-1/box); c=c*k
        c*=1+amp*noise.noise(c*freq*.6+sd)+amp*.6*noise.noise(c*freq*1.7+sd)
        for d,t in pl:
            q=c.dot(d)-t
            if q>0: c=c-d*q*.97
        v.co=Vector((c.x*size[0],c.y*size[1],c.z*size[2]))
    me=bpy.data.meshes.new('ch'); bm.to_mesh(me); o=obj('chunk',me,m,grp)
    o.rotation_euler=rot or [random.uniform(-.6,.6),random.uniform(-.6,.6),random.uniform(0,6.3)]; o.location=loc; return o
def tube(pts,r,m,grp,seg=6):
    cu=bpy.data.curves.new('n','CURVE'); cu.dimensions='3D'; cu.bevel_depth=r; cu.bevel_resolution=1; cu.resolution_u=3
    s=cu.splines.new('BEZIER'); s.bezier_points.add(len(pts)-1)
    for b,p in zip(s.bezier_points,pts): b.co=p; b.handle_left_type=b.handle_right_type='AUTO'
    t=bpy.data.objects.new('t',cu); C.objects.link(t); bpy.context.view_layer.update(); me=bpy.data.meshes.new_from_object(t.evaluated_get(bpy.context.evaluated_depsgraph_get())); bpy.data.objects.remove(t); me.materials.clear()
    return obj('tube',me,m,grp)
def dome(h,amp,freq,m,grp=0,base=.044,res=40,rad=.047,sharp=1.6):
    bm=bmesh.new(); rings=16; V=[]
    for i in range(rings+1):
        r=rad*i/rings; V.append([bm.verts.new((0,0,0)) for _ in range(res if i else 1)])
        for j,v in enumerate(V[i]):
            a=6.2832*j/res; p=Vector((r*math.cos(a),r*math.sin(a),0)); q=1-(r/rad)**sharp
            z=h*q+amp*(noise.noise(p*freq)+.6*noise.noise(p*freq*2.3)+.4*noise.noise(p*freq*4.9)); v.co=(CX+p.x,p.y,base+z)
    for i in range(rings):
        for j in range(res):
            k=(j+1)%res
            if i==0: bm.faces.new((V[0][0],V[1][j],V[1][k]))
            else: bm.faces.new((V[i][j],V[i+1][j],V[i+1][k],V[i][k]))
    me=bpy.data.meshes.new('dome'); bm.to_mesh(me); return obj('dome',me,m,grp)
def sector(x,y):  # portion eaten: 1 near fork side, 2 next, 0 stays
    return 1 if x>.012 else 2 if x>-.008 else 0
def pile(n,size,ms,z=.047,rad=.036,jit=.004,up=.006,**k):
    for i in range(n):
        r=rad*math.sqrt((i+.5)/n); a=i*2.39996+random.uniform(-.2,.2); x,y=r*math.cos(a),r*math.sin(a)
        s=[q*random.uniform(.8,1.25) for q in size]; chunk((CX+x+random.uniform(-jit,jit)*.5,y+random.uniform(-jit,jit)*.5,z+up*(1-(r/rad)**2)+random.uniform(-.0015,.002)),s,random.choice(ms),sector(x,y),**k)
brown=['1d0c06','4a2413','7a4425','b07a4a']; dark=['120805','2f170d','573019','8a5a38']
gravy=lambda c=('1a0a04','3a1a0b','5e3015'):mat('gravy',c,40,.18,.25)
bitecol=brown
if T=='lurker':
    m=[mat('a',brown,70),mat('b',['240d08','5c2a1a','8f4a30','b9785a'],80)]; dome(.001,.0015,60,gravy(),base=.043); pile(19,(.0118,.0098,.0082),m); pile(5,(.0105,.0092,.008),m,z=.0545,rad=.018,up=.002)
elif T=='pseudodog':
    m=[mat('a',['2a1206','66340f','985418','c98a40'],60,.35)]; dome(.001,.0015,60,gravy(('240f03','4f2608','7c430f')),base=.043); pile(17,(.0135,.011,.0088),m); pile(4,(.0115,.0098,.008),m,z=.0555,rad=.014,up=.001)
    g=mat('g',['2c3d12','567226','86a044'],90,.5,.2)
    for i in range(5): chunk((CX+.002+random.uniform(-.004,.004),random.uniform(-.004,.004),.0635),(.0042,.0022,.0007),g,0,box=2,sub=1,amp=.3)
elif T=='bloodsucker':
    a=mat('a',brown,65); p=mat('p',['8f6c34','b8924c','d0b070'],45,.35,.2); c=mat('c',['8a3a14','ad5522','c4723a'],50,.35,.2); dome(.001,.0015,60,gravy(('4a2408','7c4310','a8661e')),base=.0435); pile(24,(.0112,.0096,.0082),[a,a,p,p,c]); pile(5,(.0075,.0065,.0055),[a,p,c],z=.0555,rad=.014,up=.001)
elif T=='psysucker':
    a=mat('a',brown,75); r=mat('r',['5f1d10','8c3a20','a8583a'],50,.3,.2); g=mat('g',['3a4520','62713a','8a9558'],60,.4,.2); w=mat('w',['a08860','c0aa80','d6c6a0'],50,.4,.2); dome(.001,.0015,60,gravy(),base=.0435); pile(38,(.0082,.007,.006),[a,a,a,w,r,g]); pile(12,(.0078,.0068,.0058),[a,a,w,g,r],z=.0545,rad=.022,up=.003)
elif T=='dog':
    a=mat('a',dark,65); nn=mat('n',['9a7434','c49a50','dcb972'],50,.4,.15); dome(.002,.0015,60,gravy(),base=.043)
    for i in range(46):
        r0=random.uniform(.006,.034); a0=random.uniform(0,6.3); cx,cy=r0*math.cos(a0)*.6,r0*math.sin(a0)*.6; rr=random.uniform(.008,.02); pts=[]
        for k in range(6):
            t=a0+k*random.uniform(.7,1.1); x,y=cx+rr*math.cos(t),cy+rr*math.sin(t); d=math.hypot(x,y); s=min(1,.041/max(d,1e-6)); pts.append((CX+x*s,y*s,.0495+random.uniform(0,.005)+.003*(1-d*s/.041)))
        tube(pts,.00125,nn,sector(cx+rr*.3*math.cos(a0+2),0))
    pile(8,(.0125,.0105,.0088),[a],z=.0535,rad=.027,up=.003)
elif T in('flesh','boar'):
    if T=='flesh': cols=['4a0d08','84201a','a8483c','cfa090']; h=.011; bitecol=cols
    else: cols=['1a0e08','42281a','6e4a32','a68464']; h=.017
    a=mat('a',cols,90,.4,.5); dome(h*.8,.003,120,a,base=.044)
    for i in range(170):
        r=.041*math.sqrt(random.random()); an=random.uniform(0,6.3); x,y=r*math.cos(an),r*math.sin(an); z=.0455+h*(1-(r/.047)**1.6)
        if T=='boar': chunk((CX+x,y,z),(.0062*random.uniform(.7,1.4),.0018,.0014),a,sector(x,y),box=2.5,sub=1,amp=.35)
        else: chunk((CX+x,y,z),(.0034*random.uniform(.7,1.4),.0027,.0025),a,sector(x,y),box=2,sub=1,amp=.4)
elif T=='chimera':
    a=mat('a',['3a170c','74371f','a0603c','c79066'],55,.38,.35)
    nt=a.node_tree; b=nt.nodes['Principled BSDF']; src=b.inputs['Base Color'].links[0].from_socket; tc=nt.nodes.new('ShaderNodeTexCoord'); prev=src
    for ang in (.75,-.75):
        mp=nt.nodes.new('ShaderNodeMapping'); mp.inputs['Rotation'].default_value=(0,0,ang); w=nt.nodes.new('ShaderNodeTexWave'); w.inputs['Scale'].default_value=30; w.inputs['Distortion'].default_value=.8; w.inputs['Detail'].default_value=2
        rr=nt.nodes.new('ShaderNodeValToRGB'); rr.color_ramp.elements[0].position=.0; rr.color_ramp.elements[0].color=(.06,.03,.02,1); rr.color_ramp.elements[1].position=.28; rr.color_ramp.elements[1].color=(1,1,1,1)
        mx=nt.nodes.new('ShaderNodeMix'); mx.data_type='RGBA'; mx.blend_type='MULTIPLY'; mx.inputs[0].default_value=.9
        nt.links.new(tc.outputs['Object'],mp.inputs[0]); nt.links.new(mp.outputs[0],w.inputs[0]); nt.links.new(w.outputs[0],rr.inputs[0]); nt.links.new(prev,mx.inputs[6]); nt.links.new(rr.outputs[0],mx.inputs[7]); prev=mx.outputs[2]
    nt.links.new(prev,b.inputs['Base Color']); dome(.001,.0015,60,gravy(),base=.043)
    X=[-.036,-.0205,-.007,.0065,.0205,.036]
    for i in range(5):
        x0,x1=X[i],X[i+1]; xm=(x0+x1)/2; o=chunk((0,0,0),(.0385,.036,.0082),a,sector(xm+(.004 if i>2 else 0),0),box=3.2,sub=4,amp=.07,freq=2.4,rot=(0,0,0),cuts=0)
        random.seed(5); me=o.data; sd=Vector((3.3,1.7,0))
        for v in me.vertices:
            c=v.co; n_=noise.noise(Vector((c.x*50,c.y*50,0))+sd); c.y*=1+.12*noise.noise(Vector((c.x*30,3,0))); c.z=max(-.006,min(.0062,c.z))+.0014*n_; c.x=min(max(c.x,x0+.0004),x1-.0004)
        o.location=(CX,0,.0535+(.0012 if i%2 else 0)); o.rotation_euler=(0,.05*(i-2),0)
elif T=='snork':
    a=mat('a',['140a06','3b2015','6b4530','9a7860'],60,.4,.5); bo=mat('bone',['a89a80','cfc4aa','e6dfca'],60,.5,.2); dome(.001,.0015,60,gravy(),base=.043)
    pile(9,(.0085,.007,.0055),[a],z=.047)
    for i in range(3):
        y=-.018+i*.0175; chunk((CX-.004,y,.0555),(.027,.0092,.0085),a,(1,2,0)[2-i],box=3,sub=3,amp=.3,cuts=9,rot=(.1*i,-.14,.12-.1*i)); tube([(CX-.043,y-.004,.0632),(CX-.032,y-.002,.0605),(CX-.01,y,.0565)],.0021,bo,(1,2,0)[2-i])
# tin
def lathe(prof,name,m,seg=40,uv=None):
    bm=bmesh.new(); vs=[[bm.verts.new((CX+r*math.cos(6.28318*j/seg),r*math.sin(6.28318*j/seg),z)) for j in range(seg+1)] for r,z in prof]; ul=bm.loops.layers.uv.new('UVMap')
    L=[0]
    for a,b in zip(prof,prof[1:]): L.append(L[-1]+math.dist(a,b))
    for i in range(len(prof)-1):
        for j in range(seg):
            f=bm.faces.new((vs[i][j],vs[i][j+1],vs[i+1][j+1],vs[i+1][j]))
            for l,(ii,jj) in zip(f.loops,((i,j),(i,j+1),(i+1,j+1),(i+1,j))): l[ul].uv=(jj/seg,uv[ii] if uv else L[ii]/L[-1])
    me=bpy.data.meshes.new(name); bm.to_mesh(me); return obj(name,me,m,0)
sys.path.insert(0,'/tmp/g/scr'); import label
label.make(T.upper(),f'/tmp/g/build/{T}_tin.png')
tm=bpy.data.materials.new('tin'); tm.use_nodes=True; b=tm.node_tree.nodes['Principled BSDF']; t=tm.node_tree.nodes.new('ShaderNodeTexImage'); t.image=bpy.data.images.load(f'/tmp/g/build/{T}_tin.png'); tm.node_tree.links.new(t.outputs[0],b.inputs[0]); b.inputs['Roughness'].default_value=.45
r=R-.0012
prof=[(0.001,Z0+.0012),(r-.004,Z0+.0012),(r-.002,Z0),(R,Z0+.0008),(R,Z0+.003),(r,Z0+.0045),(r,Z1-.0052),(R,Z1-.004),(R+.0004,Z1-.001),(R-.0006,Z1),(R-.0018,Z1-.001),(R-.0022,Z1-.004),(R-.0024,Z1-.018)]
uv=[.0,.06,.09,.10,.13,.15,.80,.82,.85,.87,.89,.92,1.]
lathe(prof,'tin',tm,uv=uv)
# piece on the fork (bone d_meat): around x .0063...0385,y -.0159...013,z -.0106...01
bm_=[m for m in bpy.data.materials if m.name in('a',)][0]
b_=chunk((.0224,-.0015,0),(.0115,.0095,.008),bm_,9,rot=(0,0,.4),sub=3); 
bpy.context.view_layer.update()
print(T,'tris',sum(len(p.vertices)-2 for o in bpy.data.objects if o.type=='MESH' for p in o.data.polygons))
bpy.ops.wm.save_as_mainfile(filepath=f'/tmp/g/build/{T}.blend')
S=bpy.context.scene; c=bpy.data.cameras.new('c'); co=bpy.data.objects.new('c',c); C.objects.link(co); S.camera=co; co.location=(CX+.0,-.17,.2); co.rotation_euler=(Vector((CX,0,.036))-co.location).to_track_quat('-Z','Y').to_euler(); c.lens=62; c.clip_start=.001
for e,rot,sz in ((2.2,(.5,.6,0),.2),):
    l=bpy.data.lights.new('s','SUN'); l.energy=e; l.angle=sz; lo=bpy.data.objects.new('s',l); lo.rotation_euler=rot; C.objects.link(lo)
w=S.world or bpy.data.worlds.new('w'); S.world=w; w.use_nodes=True; w.node_tree.nodes['Background'].inputs[0].default_value=(.5,.52,.5,1); w.node_tree.nodes['Background'].inputs[1].default_value=.7
S.render.engine='CYCLES'; S.cycles.samples=24; S.cycles.use_denoising=False; S.render.resolution_x=S.render.resolution_y=420; S.render.filepath=f'/tmp/g/out/m_{T}.png'; bpy.ops.render.render(write_still=True)
