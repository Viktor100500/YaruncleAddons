from n3 import *
import json,base64
CUT={1:[([(367,256),(384,310),(382,360),(366,415),(362,470)],11),([(657,274),(641,330),(635,380),(635,440),(645,520),(660,600),(676,650)],11)],
 3:[([(462,196),(468,210),(480,223),(497,235),(511,239),(526,234),(542,221),(554,208),(560,194)],9),([(383,248),(391,285),(390,315),(379,355),(380,410)],10),([(635,248),(628,285),(630,315),(641,355),(637,410)],10),([(355,708),(410,744),(445,790),(474,850)],10),([(665,708),(610,748),(575,790),(546,850)],10)]}
ADD={1:[[(388,372),(440,372),(440,540),(376,540),(380,420)],[(662,1405),(730,1405),(730,1455),(662,1455)]]}
def seg(i):
    g,l,o,ct,m=zones(i);m=m.copy()
    if i==3:n,ll,s,_=cv2.connectedComponentsWithStats(m.astype(np.uint8));m=ll==1+np.argmax(s[1:,4])
    if i==1:m=np.isin(l,o)
    for p in ADD.get(i,[]):e=np.zeros((H,W),np.uint8);cv2.fillPoly(e,[np.array(p)],1);m|=e>0
    e=np.zeros((H,W),np.uint8)
    for p,w in CUT.get(i,[]):cv2.polylines(e,[np.array(p)],False,1,w)
    if i in NECK:cv2.polylines(e,[np.array(NECK[i])],False,1,GAPW[i])
    m&=e==0;n,l,s,ct=cv2.connectedComponentsWithStats(m.astype(np.uint8),connectivity=4);k=np.argsort(-s[1:,4])[:6]+1
    c={int(j):ct[j] for j in k};hd=min(c,key=lambda j:c[j][1]);r=[j for j in c if j!=hd];lg=sorted(r,key=lambda j:-c[j][1])[:2];r=[j for j in r if j not in lg];ar=sorted(r,key=lambda j:s[j,4])[:2];to=[j for j in r if j not in ar][0]
    ar.sort(key=lambda j:c[j][0]);lg.sort(key=lambda j:c[j][0]);Z=np.array([l==j for j in(hd,to,*ar,*lg)])
    if i==1: # nothing stays open inside a zone
        Z=np.array([fill(cv2.morphologyEx(z.astype(np.uint8),cv2.MORPH_CLOSE,el(13))>0,20000)&(e==0) for z in Z])
    print(i,s[k,4]);return g,Z,e>0
def tone(i,g):
    if i==2:return np.clip((g-24)/(158-24),0,1)**.85*.90+.10
    lo,hi,gm,fl={1:(22,128,.80,.17),3:(26,118,.80,.17)}[i];return fl+(1-fl)*np.clip((g-lo)/(hi-lo),0,1)**gm
def out(i,HH=1000):
    g,Z,cut=seg(i);S=Z.any(0);t=tone(i,g)
    d=cv2.distanceTransform((~S).astype(np.uint8),cv2.DIST_L2,5);glow=0*g
    a=cv2.GaussianBlur(S.astype(np.float32),(0,0),1.1)
    if i!=2: # keep the light around the edge
        gl=np.clip((cv2.GaussianBlur(g,(0,0),1.)-30)/90,0,1)*np.clip(1-d/11,0,1);a=np.maximum(a,gl*(cv2.GaussianBlur(cut.astype(np.float32),(0,0),1)<.3))
    ys,xs=np.where(S);pad=14;y0,y1=ys.min()-pad,ys.max()+pad;cx=(np.where(Z[1])[1].min()+np.where(Z[1])[1].max())//2;cx=(cx+xs.min()+xs.max()-cx)//2 if i==1 else cx;hw=max(cx-xs.min(),xs.max()-cx)+pad
    x0,x1=cx-hw,cx+hw;k=HH/(y1-y0);px=max(0,-x0);pr=max(0,x1-W);P=lambda q:np.pad(q.astype(np.float32),((0,0),(px,pr)),mode='constant')[y0:y1,x0+px:x1+px]
    rs=lambda q:cv2.resize(P(q),(int((x1-x0)*k),HH),interpolation=cv2.INTER_AREA);A=rs(a);T=rs(t*a)/np.maximum(A,1e-3);ZZ=np.array([rs(cv2.dilate(z.astype(np.uint8),el(9)) if i!=2 else z) for z in Z]);np.savez_compressed(f'o{80+i}.npz',A=A,T=np.clip(T,0,1),Z=ZZ);return A.shape
def cmp_(n,S,bg=(20,21,20)):
    import var;return var.comp(n,S)
if __name__=='__main__':
    from var import comp,S0
    o=[]
    for i in(1,2,3):print(out(i));o+=[comp(80+i,S0)]
    o.append(comp(82,[(1,0)]*6));top=np.hstack(o);sm=np.hstack([cv2.resize(x,None,fx=.31,fy=.31,interpolation=3) for x in o]);b=np.full((sm.shape[0],top.shape[1],3),20,np.uint8);b[:,:sm.shape[1]]=sm;cv2.imwrite('n4.png',np.vstack([top,b]))
