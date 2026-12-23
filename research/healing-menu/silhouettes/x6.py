from e5 import *
def base():
    m,r=build5(u=.41,f=.07);M=r['mask'];xs=np.where(M[int(M.shape[0]*.4)])[0];cx=int(np.median(np.where(r['zone']==0)[1]));Y,X=np.mgrid[:M.shape[0],:M.shape[1]]
    ys=np.where(M[:int(.62*M.shape[0]),cx])[0].max();w=(abs(X-cx)<34*SS)&(abs(Y-ys)<30*SS);op=cv2.morphologyEx(M.astype(np.uint8),cv2.MORPH_OPEN,cv2.getStructuringElement(2,(34*SS+1,)*2))>0
    k=(w&M&~op)|((abs(X-cx)<7*SS)&(Y>421*SS)&(Y<450*SS)&M);r['zone'][k]=-1;r['sub'][k]=-1;r['mask']=M&~k;r['cx']=cx;return m,r,feats(r)
def save(n,r,t):
    M=r['mask'];dn=lambda x:cv2.resize(x.astype(np.float32),None,fx=1/SS,fy=1/SS,interpolation=cv2.INTER_AREA);A=dn(M*1.);np.savez_compressed(f'o{n}.npz',A=A,T=dn(np.clip(t,0,1)*M)/np.maximum(A,1e-4),Z=np.array([dn((r['zone']==k)*1.) for k in range(6)]))
def tone(m,r,q,k):
    M=q['M'];fr=1-np.clip(q['n'][...,2],0,1);tex=lambda *n:np.isin(r['sub'],[i for i,s in enumerate(m['subs']) if s['tex'] in n])
    suit=tex('suit');glass=tex('lens');line=thick(clean(q['dep'],16),2.2);sb=thick(q['sub'],1.8);zz=np.where(M,r['z'],r['z'][M].min()-1).astype(np.float32);k3=np.ones((3,3));hd=r['zone']==0
    line|=thick(clean(((cv2.dilate(zz,k3)-zz)>.011)&hd&M,14),1.6);rib=tex('metal')&(r['uv'][...,0]<-.45)&(r['zone']>1)
    al=np.clip(.13+.9*fr**1.4+.30*(1-q['ao']),0,1);old=np.clip(.26+.84*np.clip(al+B(al*M,5*SS)*.35,.14,1),0,1)
    l=np.clip(lit(q,(-.3,.65,.7))*.62+q['ao']*.46,0,1)
    if k=='a':t=np.clip(.30+.75*l,0,1);t=np.where(suit,t*.80,t);t[line|sb]*=.26;t[rib&~(line|sb)]*=.42
    if k=='b':t=np.clip(.45*old+.62*l,0,1);t=np.where(suit,t*.84,t);t[line|sb]*=.30
    if k=='c':t=np.select([l<.52],[.66],1.);t=np.where(suit,t*.80,t);t[line|sb]*=.28
    H0,W0=M.shape;Y,X=np.mgrid[:H0,:W0].astype(np.float32);u=(X-r['cx'])/(86*SS);pl=np.zeros(M.shape,bool)
    for y0,c,x1 in((208,6,.90),(245,9,.94),(281,4,.80)):pl|=(abs(Y-(y0+c*u*u)*SS)<1.15*SS)&(abs(u)<x1)
    pl&=suit&(r['zone']==1);t[pl]*=.42
    hub=glass;t[hub]=.10;t[gaps(r,3.4)]=.10;return t
if __name__=='__main__':
    m,r,q=base()
    for i,k in enumerate('a'):save(31+i,r,tone(m,r,q,k))
    full=[(1,0)]*6;ims=[comp(i,s) for i,s in((31,S0),(31,full))]+[cv2.resize(comp(31,full)[:420,60:-60],None,fx=2,fy=2,interpolation=3)];sm_=np.hstack([cv2.resize(x,None,fx=.36,fy=.36,interpolation=3) for x in ims[:2]]);top=np.hstack(ims);b=np.full((sm_.shape[0],top.shape[1],3),20,np.uint8);b[:,:sm_.shape[1]]=sm_;cv2.imwrite('x5.png',np.vstack([top,b]))
