from x6 import *
from n3 import gray
def rank(a):o=a.ravel().argsort(kind='stable');q=np.empty(a.size,np.float32);q[o]=np.linspace(0,1,a.size);return q.reshape(a.shape)
def exo_maps(HH=1000):
    m,r,q=base();M=q['M'];tex=lambda *n:np.isin(r['sub'],[i for i,s in enumerate(m['subs']) if s['tex'] in n]);suit=tex('suit');glass=tex('lens')
    l=np.clip(lit(q,(-.3,.65,.7))*.62+q['ao']*.46,0,1);k3=np.ones((3,3));zz=np.where(M,r['z'],r['z'][M].min()-1).astype(np.float32);hd=r['zone']==0
    line=thick(clean(q['dep'],16),2.6)|thick(q['sub'],2.4)|thick(clean(((cv2.dilate(zz,k3)-zz)>.011)&hd&M,14),2.0);rib=tex('metal')&(r['uv'][...,0]<-.45)&(r['zone']>1)
    H0,W0=M.shape;Y,X=np.mgrid[:H0,:W0].astype(np.float32);u=(X-r['cx'])/(86*SS);pl=np.zeros(M.shape,bool)
    for y0,c,x1 in((208,6,.90),(245,9,.94),(281,4,.80)):pl|=(abs(Y-(y0+c*u*u)*SS)<1.6*SS)&(abs(u)<x1)
    pl&=suit&(r['zone']==1);fr=1-np.clip(q['n'][...,2],0,1)
    k=HH/H0;rs=lambda a:cv2.resize(a.astype(np.float32),None,fx=k,fy=k,interpolation=cv2.INTER_AREA)
    return dict(M=rs(M),l=rs(l),line=rs(line),rib=rs(rib),pl=rs(pl),suit=rs(suit),glass=rs(glass),gap=rs(gaps(r,7)),fr=rs(fr),ao=rs(q['ao']),Z=np.array([rs(r['zone']==j) for j in range(6)]))
def grain(E):
    rg=np.random.default_rng(8);sh=E['M'].shape;w=lambda s:cv2.GaussianBlur(rg.standard_normal(sh).astype(np.float32),(0,0),s)*s
    n=rank(1.0*w(.62)+.5*w(1.2)+.36*w(7)+.42*w(24)) # specks gathered into worn patches, as in the reference
    s=np.clip((E['l']-.36)/.46,0,1);cover=.42+.55*s**.75;cover=np.where(E['suit']>.5,cover-.05,cover+.02)
    cover=cover*(1-.93*np.clip(E['line'],0,1))*(1-.75*E['rib'])*(1-.80*np.clip(E['pl'],0,1))
    light=1/(1+np.exp((n-cover)/.05));fine=rank(w(.8)+.4*w(3));t=.13+light*(.72+.25*fine)
    t=cv2.GaussianBlur(t.astype(np.float32),(0,0),.45);bl=np.clip(E['glass']*1.2,0,1);t=t*(1-bl)+.05*bl;g=np.clip(E['gap'],0,1);t=t*(1-g)+.05*g
    # torn outline
    yy,xx=np.mgrid[:sh[0],:sh[1]].astype(np.float32);dx,dy=w(1.6),w(1.6);A=cv2.remap(E['M'],xx+dx*.8,yy+dy*.8,cv2.INTER_LINEAR);return A,np.clip(t,0,1)
def xray(E):
    rg=np.random.default_rng(4);w=cv2.GaussianBlur(rg.standard_normal(E['M'].shape).astype(np.float32),(0,0),.8)
    M=E['M'];d=cv2.distanceTransform((M>.5).astype(np.uint8),cv2.DIST_L2,5);rim=np.exp(-d/11);e=np.clip(E['fr'],0,1)**1.3
    t=.30+.52*e+.46*rim+.16*(1-E['ao']);t=np.where(E['suit']>.5,t*.86,t+.10);t*=1-.70*np.clip(E['line'],0,1);t*=1-.45*E['rib'];t*=1-.35*np.clip(E['pl'],0,1);t+=w*.075;bl=np.clip(E['glass'],0,1);t=t*(1-bl)+.05*bl
    g=np.clip(E['gap'],0,1);t=t*(1-g)+.05*g;glow=cv2.GaussianBlur(M,(0,0),4)*.0;return np.maximum(M,glow),np.clip(t,0,1)
if __name__=='__main__':
    E=exo_maps();o=[]
    for n,f in((90,grain),(91,xray)):
        A,T=f(E);np.savez_compressed(f'o{n}.npz',A=A,T=T,Z=E['Z']);o+=[comp(n,S0),comp(n,[(1,0)]*6)]
    top=np.hstack(o[:3]+[comp(82,[(1,0)]*6)]);sm=np.hstack([cv2.resize(x,None,fx=.3,fy=.3,interpolation=3) for x in o]);b=np.full((sm.shape[0],top.shape[1],3),20,np.uint8);b[:,:sm.shape[1]]=sm;cv2.imwrite('g1.png',np.vstack([top,b]))
