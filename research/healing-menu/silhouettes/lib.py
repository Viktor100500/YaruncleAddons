import ogf,rast,numpy as np,cv2
from rast import RX,RY,RZ
GLASS=('gas_mask_glass','act_stalker_head_glass','act_stalker_head_glass_02','act_gp7wm_glass','act_att_gasmask_maska','gap_2dae_buyck_jeroen_glass_r')
def nm(s):return s['tex'].split('\\')[-1]
def get(p,drop=(),add=None,weld=False):
    m=_get(p);m['subs']=[s for s in m['subs'] if nm(s) not in drop]
    if add:m['subs']+=[s for s in _get(add[0])['subs'] if nm(s) in add[1]]
    for s in m['subs']:
        if nm(s) in GLASS:s['P']=s['P']+s['N']*.005
        s['g']=nm(s) in GLASS
        if weld:
            _,ix=np.unique(np.round(s['P'],4),axis=0,return_inverse=True);ix=ix.ravel();a=np.zeros((ix.max()+1,3));np.add.at(a,ix,s['N']);s['N']=a[ix];s['N']/=np.linalg.norm(s['N'],axis=1,keepdims=True)+1e-9
    return m
def _get(p):
    m=ogf.load(p);_,J=rast.rest(m['bones']);sz=np.sign(J['bip01_l_toe0'][2]-J['bip01_l_foot'][2]) or 1;sx=np.sign(J['bip01_l_hand'][0]);S=np.array([sx,1,sz])
    M=np.diag(S)
    m['S']=M
    for s in m['subs']:s['P']=s['P']*S;s['N']=s['N']*S
    m['J']={k:v*S for k,v in J.items()};return m
_r=rast.rest
def pose(m,ps,**k):
    rast.rest=lambda b:([q[0] for q in b],m['J']);g=rast.pose(m,ps,**k);rast.rest=_r;return g
def down(l=58,r=58,cl=6,fl=12,fr=12,out=0):
    # l,r = degrees arms drop; f = forearm bends forward
    P={}
    for s,q,a,f in(('l',-1,l,fl),('r',1,r,fr)):
        P[f'bip01_{s}_clavicle']=RZ(q*cl);P[f'bip01_{s}_upperarm']=RZ(q*(a-cl));P[f'bip01_{s}_forearm']=RZ(q*4)@RY(-q*0)@rot(q,a,f)
        for i in(1,2):P[f'bip01_{s}_finger{i}1']=curl(q,a,40);P[f'bip01_{s}_finger{i}']=curl(q,a,25);P[f'bip01_{s}_finger{i}2']=curl(q,a,30)
    return P
def ax(v,a):
    v=np.array(v,float);v/=np.linalg.norm(v);a=np.radians(a);K=np.array([[0,-v[2],v[1]],[v[2],0,-v[0]],[-v[1],v[0],0]]);return np.eye(3)+np.sin(a)*K+(1-np.cos(a))*K@K
# rest-space axis: arms rest pointing out along +-x (slightly down); bend towards +z(front)
def rot(q,a,f):return ax([0,1,0],q*f) if q<0 else ax([0,1,0],f*1) 
def curl(q,a,d):return ax([0,0,1],q*d)
