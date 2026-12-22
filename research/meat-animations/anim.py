# new eating motion, built on the source take with added weight, reaction and staging
from lib import *
import math,mathutils
from mathutils import Matrix,Vector,Euler,noise
G='/tmp/g/en3/main/gamedata/meshes/'; H="/tmp/g/x/G.A.M.M.A/modpack_addons/Teivaz's Gunslinger Exo Animations Port/gamedata/meshes/anomaly_weapons/hands/wpn_hand_exo.ogf"
S=bpy.context.scene; S.render.fps=30
def L(p,m):
    A=ogf(p); o=[x for x in A if x.type=='ARMATURE'][0]; a=omf(o,m)[0]; o.animation_data_create(); o.animation_data.action=a; o.animation_data.action_slot=a.slots[0]; return o,A,a
h,hA,ha=L(H,G+'anomaly_weapons/hud_hands_animation/liz_plate.omf')
i,iA,ia=L(G+'dynamics/liz/liz_plate_dog_hud.ogf',G+'anomaly_weapons/hud_animation/liz_plate_hud_animation.omf')
N=225
src=[]
for f in range(N+1):
    S.frame_set(f); src.append(({b.name:b.matrix.copy() for b in h.pose.bones},{b.name:b.matrix.copy() for b in i.pose.bones}))
def rel(f): return (src[f][1]['d_fork'].inverted()@src[f][1]['d_meat'])
ref1,ref2=rel(97),rel(176)
on=[f for f in range(N) if (rel(f).translation-ref1.translation).length<1e-3]; on2=[f for f in range(N) if (rel(f).translation-ref2.translation).length<1e-3]
seg=[]
for f in on:
    if seg and seg[-1][1]==f-1: seg[-1][1]=f
    else: seg.append([f,f])
seg=[q for q in seg if q[1]-q[0]>5]; print('held',seg,[loc_ for loc_ in ()]); G1,G2=seg[0][0],seg[1][0]
loc=lambda f:(src[f][1]['wpn_body'].inverted()@src[f][1]['d_meat']).translation
print('meat in tin',[ [round(x,3) for x in loc(f)] for f in (20,60,130)])
def sm(a,b,x): t=max(0,min(1,(x-a)/(b-a))); return t*t*t*(t*(6*t-15)+10)
def win(a,b,c,d,x): return sm(a,b,x)*(1-sm(c,d,x))
def imp(f,f0,amp,per=9,dec=7): # damped knock
    t=f-f0; return 0 if t<0 else amp*math.exp(-t/dec)*math.sin(6.2832*t/per+.0)
def about(p,T,E): return Matrix.Translation(p+T)@Euler(E,'XYZ').to_matrix().to_4x4()@Matrix.Translation(-p)
n3=lambda f,s,k:noise.noise(Vector((f*s,k*7.3,1.7)))
def offs(f):
    dig=max(win(50,66,90,101,f),win(126,142,164,176,f)); chew=max(win(103,111,124,134,f),win(181,189,200,212,f)); hold=win(6,26,200,220,f)
    T=Vector((.012,-.008,.030))*dig+Vector((.004,0,.012))*(hold-dig if hold>dig else 0); E=Vector((math.radians(7),0,math.radians(-3)))*dig
    # breathing / inertia, shared by both hands
    T+=Vector((n3(f,.021,1)*.0030,n3(f,.017,2)*.0025,n3(f,.024,3)*.0035+.0013*math.sin(f*.085)))*hold; E+=Vector((n3(f,.019,4),n3(f,.022,5),n3(f,.02,6)))*math.radians(1.6)*hold
    both=(T.copy(),E.copy())
    # tin reacts: weight on arrival, fork presses, food tears free, chewing bob
    TL=Vector((0,0,-imp(f,19,.0045,16,9)-imp(f,68,.0045)-imp(f,78,.0035)-imp(f,144,.0045)-imp(f,154,.0035)+imp(f,G1+1,.005)+imp(f,G2+1,.005)))
    EL=Vector((imp(f,19,.05,18,10)+imp(f,68,.035)-imp(f,G1+1,.045),imp(f,78,-.035)+imp(f,144,-.04)+imp(f,G2+1,.045),0))
    TL.z+=.0016*math.sin(f*.72)*chew; EL.y+=.012*math.sin(f*.36)*chew
    return dig,both,TL,EL
def right(f,dig,both):
    # wrist works the fork: small twist while spearing, lift overshoot
    t=Vector((0,0,0)); e=Vector((0,0,0)); mouth=max(win(101,109,116,126,f),win(176,182,190,202,f))
    k=max(dig,1-mouth*.75) if 44<f<215 else sm(40,50,f)*(1-sm(208,222,f))
    e.y=math.radians(5)*(math.sin((f-70)*.42)*win(66,74,82,90,f)+math.sin((f-146)*.42)*win(142,150,158,166,f))
    return both[0]*k,both[1]*k,t,e
hn=bpy.data.actions.new('yar_meat_hands'); it=bpy.data.actions.new('yar_meat_item')
for a in(hn,it): a.xray.fps=30; a.xray.speed=1; a.xray.accrue=ha.xray.accrue; a.xray.falloff=ha.xray.falloff; a.xray.flags=ha.xray.flags
# extra food bones
bpy.ops.object.select_all(action='DESELECT'); bpy.context.view_layer.objects.active=i; i.select_set(True); bpy.ops.object.mode_set(mode='EDIT')
for n in('d_food1','d_food2'):
    e=i.data.edit_bones.new(n); r=i.data.edit_bones['wpn_body']; e.head,e.tail,e.roll=r.head,r.tail,r.roll; e.parent=r
bpy.ops.object.mode_set(mode='OBJECT')
for n in('d_food1','d_food2'):
    b=i.data.bones[n]; s=i.data.bones['d_meat']; b.xray.gamemtl=s.xray.gamemtl; b.xray.mass.value=s.xray.mass.value
    pb=i.pose.bones[n]; 
for o,a in((h,hn),(i,it)): 
    o.animation_data.action=a
    for p in o.pose.bones: p.rotation_mode='QUATERNION'
prev={}
def key(o,P,f):
    for b in o.pose.bones:
        m=P[b.name]; r=b.bone.matrix_local
        if b.parent: L_=(b.parent.bone.matrix_local.inverted()@r).inverted()@(P[b.parent.name].inverted()@m)
        else: L_=r.inverted()@m
        q=L_.to_quaternion(); k=(o.name,b.name)
        if k in prev and prev[k].dot(q)<0: q.negate()
        prev[k]=q; b.location=L_.translation; b.rotation_quaternion=q; b.keyframe_insert('location',frame=f,group=b.name); b.keyframe_insert('rotation_quaternion',frame=f,group=b.name)
def sub(o,root):
    r=set(); 
    for b in o.pose.bones:
        p=b
        while p and p.name!=root: p=p.parent
        if p: r.add(b.name)
    return r
SL,SR=sub(h,'l_clavicle'),sub(h,'r_clavicle')
for f in range(N+1):
    HP,IP=src[f]; dig,both,TL,EL=offs(f); piv=Vector(IP['wpn_body'].translation)
    ML=about(piv,TL,EL)@about(piv,*both); tr,er,t,e=right(f,dig,both); hp=Vector(HP['r_hand'].translation)
    MR=about(hp,t,e)@about(piv,tr,er)
    P={n:(ML@m if n in SL else MR@m if n in SR else m.copy()) for n,m in HP.items()}; key(h,P,f)
    body=ML@IP['wpn_body']; Q={'wpn_body':body,'d_fork':MR@IP['d_fork']}
    held=any(q[0]<=f<=q[1] for q in seg); Q['d_meat']=(MR if held else ML)@IP['d_meat']
    # blend parent switch over 3 frames before pickup
    for g in(G1,G2):
        if g-3<=f<g: Q['d_meat']=Matrix(( (ML@IP['d_meat']).lerp(MR@IP['d_meat'],(f-g+4)/4)))
    for n,g in(('d_food1',G1),('d_food2',G2)): Q[n]=body@Matrix.Translation(Vector((0,-.030*sm(g-3,g+3,f),0)))
    key(i,Q,f)
print('food axis check',i.data.bones['wpn_body'].matrix_local.to_3x3()@Vector((0,-1,0)))
for x in iA:
    if x.type=='MESH' and x.name.endswith('00'): bpy.data.objects.remove(x)
for a in list(bpy.data.actions):
    if a not in(hn,it): bpy.data.actions.remove(a)
hn.name='yar_eat_meat_hands'; it.name='yar_eat_meat'; hn.use_fake_user=it.use_fake_user=True
bpy.ops.wm.save_as_mainfile(filepath='/tmp/g/build/anim.blend'); print('ok')
