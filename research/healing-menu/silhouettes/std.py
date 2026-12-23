from var import *
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components as CC
import subprocess,glob
W=400;OX=(W-324)//2
HEADP='M162 26C138 26 127 46 127 74L131 104C142 121 182 121 193 104L197 74C197 46 186 26 162 26Z'
CH='M124 115C140 134 184 134 200 115C216 128 240 134 253 148C240 176 232 206 230 246C190 253 134 253 94 246C92 206 84 176 71 148C84 134 108 128 124 115Z'
BE='M95 259C134 266 190 266 229 259C222 296 224 336 239 369C190 377 134 377 85 369C100 336 102 296 95 259Z'
AR='M64 154C80 176 88 206 84 238C82 262 76 280 72 304C68 332 62 352 60 376C66 396 68 424 60 440C50 450 38 436 34 416C30 396 28 384 29 362C26 334 26 312 30 286C30 240 30 180 64 154Z'
AL='M260 154C244 176 236 206 240 238C242 262 248 280 252 304C256 332 262 352 264 376C258 396 256 424 264 440C274 450 286 436 290 416C294 396 296 384 295 362C298 334 298 312 294 286C294 240 294 180 260 154Z'
LR='M84 381C108 386 134 388 157 388C160 440 152 500 134 556C132 600 132 630 122 664C108 694 106 730 110 800C110 808 108 812 100 812L62 812C52 812 52 802 58 790C72 766 76 740 74 712C64 684 58 656 64 622C74 570 76 540 78 500C76 460 78 420 84 381Z'
LL='M240 381C216 386 190 388 167 388C166 440 174 500 192 556C198 600 200 630 212 664C228 694 230 730 230 800C230 808 232 812 240 812L280 808C290 807 288 796 282 786C268 764 262 740 262 710C272 684 276 656 268 622C256 570 252 540 248 500C250 460 248 420 240 381Z'
Z6=[[HEADP],[CH,BE],[AR],[AL],[LR],[LL]]
def raster(paths):
    # svg paths -> supersampled mask through a tiny bezier flattener
    m=np.zeros((840*4,W*4),np.uint8)
    for d in paths:
        import re
        cur=None;pts=[]
        for c,a in re.findall(r'([MCLZ])([^MCLZ]*)',d):
            v=np.array([float(q) for q in re.findall(r'-?[\d.]+',a)]).reshape(-1,2)
            if c in'ML':pts+=list(v);cur=v[-1]
            elif c=='C':
                for k in range(0,len(v),3):
                    t=np.linspace(0,1,40)[1:,None];p0,p1,p2,p3=cur,*v[k:k+3];pts+=list((1-t)**3*p0+3*(1-t)**2*t*p1+3*(1-t)*t*t*p2+t**3*p3);cur=p3
        cv2.fillPoly(m,[np.round((np.array(pts)+[OX,0])*4*16).astype(np.int32)],255,cv2.LINE_AA,4)
    return cv2.resize(m,(W*SS,840*SS),interpolation=cv2.INTER_AREA)>127
def frame(sx):
    m=get('m/merc_rasvet.ogf',weld=True);m['subs']=[q for q in m['subs'] if nm(q)=='act_stalker_mercexo4a'];s=m['subs'][0]
    _,ix=np.unique(np.round(s['P'],4),axis=0,return_inverse=True);ix=ix.ravel();I=ix[s['I']];n=ix.max()+1
    c=CC(coo_matrix((np.ones(len(I)*2),(np.r_[I[:,0],I[:,1]],np.r_[I[:,1],I[:,2]])),shape=(n,n)),directed=False)[1][I[:,0]];body=np.bincount(c).argmax()
    P=arms(m,((-.36,-1,-.08),(-.12,-1,.1)),((.36,-1,-.08),(.12,-1,.1)),grip=.7);legs(P,(2,1.5,4),(-2,3,2))
    g=pose(m,P);g['V'][:,0]*=sx;g['S']=np.where(c==body,0,1);sc=812-26;V=g['V'];k=sc/1.87*SS
    # same camera as the drawn body
    A=np.c_[(V[:,0]-m['J']['bip01_pelvis'][0]*sx)*k+(162+OX)*SS,812*SS-V[:,1]*k];zb=np.full((840*SS,W*SS),-9.);lab=np.zeros(zb.shape,np.int16);zn=np.zeros(zb.shape,np.int16);zt=g['Z'].argmax(1)
    for t,(a,b,d) in enumerate(g['I']):
        q=np.round(A[[a,b,d]]).astype(np.int32);x0,y0=np.maximum(q.min(0),0);x1,y1=q.max(0)+1
        if x1<=x0 or y1<=y0:continue
        mm=np.zeros((y1-y0,x1-x0),np.uint8);cv2.fillConvexPoly(mm,q-[x0,y0],1);z=V[[a,b,d],2].mean();sl=np.s_[y0:y1,x0:x1];h,w=zb[sl].shape;o=(mm[:h,:w]>0)&(z>zb[sl]);zb[sl][o]=z;lab[sl][o]=g['S'][t];zn[sl][o]=zt[a]
    return lab==1,zn
def paint(M,seed=int(__import__('os').environ.get('SEED',7))):
    global rng
    import var;var.rng=np.random.default_rng(seed);sh=M.shape
    def st(sx,sy): # broad slanted strokes
        a=var.rng.random((int(sh[0]/sy)+3,int(sh[1]*1.6/sx)+3),dtype=np.float32);a=cv2.resize(a,(int(sh[1]*1.6),sh[0]),interpolation=cv2.INTER_CUBIC)
        T=np.float32([[1,.45,-.45*sh[0]*.55],[0,1,0]]);return cv2.warpAffine(a,T,sh[::-1],borderMode=cv2.BORDER_REFLECT)
    n=st(34*SS,19*SS)*.52+st(12*SS,8*SS)*.28+st(5*SS,4*SS)*.2
    patch=noise(sh,70*SS);edge=B(M,8*SS);w=n+.30*(sm(patch,.35,.85)-.5)+.16*(1-edge)
    q=np.quantile(w[M],.942);chip=clean(w>q,34);core=clean(w>q+.035,20)
    scr=np.zeros(sh,np.uint8);r=np.random.default_rng(seed+1)
    for _ in range(11):
        x,y=r.uniform(.15,.85)*sh[1],r.uniform(.12,.95)*sh[0];l=r.uniform(26,70)*SS;an=r.uniform(-2.4,-1.9);cv2.line(scr,(int(x),int(y)),(int(x+l*np.cos(an)),int(y-l*np.sin(an))),1,int(r.uniform(1.5,3)*SS),cv2.LINE_AA)
    scr=(scr>0)&(st(9*SS,9*SS)>.42)
    return 1-.38*(chip|scr)-.22*core
def ell(w):return cv2.getStructuringElement(cv2.MORPH_ELLIPSE,(int(w*SS)|1,)*2)
def save(i,z,A):
    dn=lambda x:cv2.resize(x.astype(np.float32),(W,840),interpolation=cv2.INTER_AREA);np.savez_compressed(f'o{i}.npz',A=dn(A),T=np.ones((840,W),np.float32),Z=np.array([dn((z==k)*1.) for k in range(6)]))
bm=[np.any([B(raster([d]),6*SS)>.5 for d in p],0) for p in Z6];z=np.full(bm[0].shape,-1)
for k,q in enumerate(bm):z[q]=k
wear=paint(cv2.dilate((z>=0).astype(np.uint8),ell(60))>0)
save(11,z,(z>=0)*wear)
# exoskeleton: the parts of the in-game frame, redrawn with few straight strokes. x<162 side is given, the other is mirrored
def part(k,pts,w=None,mir=True,closed=False):return k,pts,w,mir,closed
PARTS=[ # drawn first = lies lower
 part(4,[(60,398),(50,520),(48,590)],15),part(4,[(48,590),(46,800)],14),                       # leg struts
 part(4,[(38,498),(142,512),(136,548),(38,534)],None,closed=True),                              # thigh cuff
 part(4,[(36,652),(130,658),(124,690),(36,684)],None,closed=True),                              # shin cuff
 part(4,[(38,799),(118,799),(118,819),(34,819)],None,closed=True),                              # foot plate
 part(1,[(76,352),(248,352),(250,386),(74,386)],None,False,True),                               # belt
 part(1,[(196,338),(236,338),(236,398),(196,398)],None,False,True),                             # battery on the belt
 part(2,[(114,104),(74,112),(36,160),(14,246)],17),part(2,[(14,246),(13,366)],14),              # shoulder arc and arm strut
 part(2,[(4,228),(92,236),(90,266),(4,260)],None,closed=True),part(2,[(6,322),(78,328),(76,356),(6,352)],None,closed=True)]
JO=[(2,(14,246),14),(4,(48,590),17)] # joints
def mk(pts,w,closed):
    m=np.zeros(z.shape,np.uint8);p=np.round((np.array(pts,float)+[OX,0])*SS*16).astype(np.int32)
    if closed:
        cv2.fillPoly(m,[p],1,cv2.LINE_8,4);return cv2.morphologyEx(m,cv2.MORPH_OPEN,ell(9))>0
    cv2.polylines(m,[p],False,1,int(w*SS),cv2.LINE_8,4);return m>0
base=z.copy();G=ell(11)
def put(k,m):
    base[(cv2.dilate(m.astype(np.uint8),G)>0)]=-1;base[m]=k
sw={2:3,4:5,1:1}
for k,pts,w,mir,cl in PARTS:
    put(k,mk(pts,w,cl))
    if mir:put(sw[k],mk([(324-x,y) for x,y in pts],w,cl))
for k,(x,y),r in JO:
    for kk,xx in((k,x),(sw[k],324-x)):
        m=np.zeros(z.shape,np.uint8);cv2.circle(m,((int(xx)+OX)*SS,y*SS),r*SS,1,-1);put(kk,m>0);base[cv2.circle(np.zeros(z.shape,np.uint8),((int(xx)+OX)*SS,y*SS),int(4.5*SS),1,-1)>0]=-1
h=cv2.dilate(bm[0].astype(np.uint8),ell(16))>0;base[h&~bm[0]]=-1;base[bm[0]]=0
keep=clean(base>=0,260);out=np.where(keep,base,-1)
save(12,out,(out>=0)*wear)
if __name__=='__main__':
    c=[comp(i,S0) for i in(11,12)];c+=[comp(i,[(1,0)]*6) for i in(11,12)];big=np.hstack(c);sm=np.full((840,120,3),20,np.uint8)
    for j in range(2):q=cv2.resize(c[j],None,fx=.36,fy=.36,interpolation=3)[:,14:130];sm[20+j*320:20+j*320+q.shape[0],2:2+q.shape[1]]=q
    cv2.imwrite('std.png',np.hstack([big,sm]))
