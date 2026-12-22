import std
from std import *
def model():
    m=get('m/merc_rasvet.ogf',drop=('act_cap2','act_eye_lightblue_cm','act_face_black'),add=HEAD,weld=True);out=[]
    for s in m['subs']:
        if nm(s)!='act_stalker_mercexo4a':out.append(s);continue
        _,ix=np.unique(np.round(s['P'],4),axis=0,return_inverse=True);ix=ix.ravel();I=ix[s['I']];n=ix.max()+1
        c=CC(coo_matrix((np.ones(len(I)*2),(np.r_[I[:,0],I[:,1]],np.r_[I[:,1],I[:,2]])),shape=(n,n)),directed=False)[1][I[:,0]];b=np.bincount(c).argmax()
        for t,k in(('suit',c==b),('frame',c!=b)):out.append({**s,'tex':t,'I':s['I'][k],'part':c[k]})
    m['subs']=out;return m
def run():
    m=model();P=spine({},5,head=5);P=arms(m,((-.40,-1,-.05),(-.16,-1,.2)),((.40,-1,-.05),(.16,-1,.2)),P,RX(5));legs(P,(2,2,2),(-2,2,2))
    r=shot(m,P,H,sx=.86);f=feats(r);fr=np.isin(r['sub'],[i for i,s in enumerate(m['subs']) if s['tex']=='frame']);M=f['M']
    fr=clean(fr,14);out={}
    l=B(lit(f,(-.4,.6,.7))*.72+f['ao']*.48,1.6*SS)
    edge=thick(clean(f['dep'],16),1.7);halo=(cv2.dilate(fr.astype(np.uint8),ell(5))>0)&~fr&M
    g=gaps(r,4.5)
    # suit a step darker than the frame, so the machine reads first
    def tone(body,shade,steps):
        t=np.select([l<.46,l<.70],steps[0],steps[1]) if steps else np.clip(.22+l*.85,0,1)
        t=np.where(fr,np.select([l<.42,l<.62],[.55,.80],1.),t*body);t[edge]*=.42;t[halo]=.12;t[f['gl']]=.12;hd=(r['zone']==0);t=np.where(hd&~f['gl'],np.where(edge,.35,np.select([l<.46,l<.66],[.42,.74],1.)),t);return t
    return r,M,g,fr,{'a':tone(.70,0,([.55,.80],1.)),'b':tone(1.,0,([.42,.78],1.)),'c':tone(.40,0,([.6,.85],1.))}
def store(i,r,M,g,t,wear=True):
    h,w=M.shape;x=np.where(M.any(0))[0];cx=(x[0]+x[-1])//2;WW=W*SS;pad=WW;Q=lambda a,v=0:np.pad(a,((0,0),(pad,pad)),constant_values=v)[:,cx+pad-WW//2:cx+pad+WW//2]
    M2,g2,t2,z2=Q(M&~g),Q(g),Q(t.astype(np.float32)),Q(r['zone'],-1);p=std.wear[:h,:] if wear else 1.
    dn=lambda q:cv2.resize(q.astype(np.float32),(W,840),interpolation=cv2.INTER_AREA);A=dn(M2*p);np.savez_compressed(f'o{i}.npz',A=A,T=dn(t2*M2*p)/np.maximum(A,1e-4),Z=np.array([dn((z2==k)*1.) for k in range(6)]));return x[-1]-x[0]
if __name__=='__main__':
    r,M,g,fr,T=run()
    for j,k in enumerate('abc'):print(k,store(13+j,r,M,g,T[k])/SS)
    ims=[comp(11,S0)]+[comp(i,S0) for i in(13,14,15)]+[comp(14,[(1,0)]*6)]
    big=np.hstack(ims);sm_=np.vstack([cv2.resize(q,None,fx=.383,fy=.383,interpolation=3)[:275] for q in ims[1:4]]);sm_=np.vstack([sm_,np.full((15,sm_.shape[1],3),20,np.uint8)]);cv2.imwrite('exo.png',np.hstack([big,sm_[:840]]))
