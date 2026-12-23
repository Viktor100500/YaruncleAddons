from lib import *
import json,sys,os
def n_(v):v=np.array(v,float);return v/np.linalg.norm(v)
def align(a,b):
    a,b=n_(a),n_(b);c=np.cross(a,b);s=np.linalg.norm(c)
    return np.eye(3) if s<1e-6 else ax(c,np.degrees(np.arctan2(s,a@b)))
def arms(m,tr,tl,P=None,base=np.eye(3),grip=1):
    """tr/tl = (upper-arm direction, forearm direction[, hand direction]) in final space, x>0 = screen right"""
    P=P or {};J=m['J']
    for s,q,t in(('l',-1,tl),('r',1,tr)):
        N=lambda b:J[f'bip01_{s}_{b}'];C=RZ(q*5);P[f'bip01_{s}_clavicle']=C;par=base@C
        for b,c,d in(('upperarm','forearm',t[0]),('forearm','hand',t[1]),('hand','finger2',t[2] if len(t)>2 else t[1])):
            R=align(N(c)-N(b),par.T@n_(d));P[f'bip01_{s}_{b}']=R;par=par@R
        for i in(1,2):
            for k,g in(('',25),('1',45),('2',35)):P[f'bip01_{s}_finger{i}{k}']=RZ(q*g*grip)
        P[f'bip01_{s}_finger01']=RZ(q*15*grip)
    return P
def legs(P,r=(0,0,0),l=(0,0,0)): # swing fwd, out, knee
    for s,q,t in(('r',-1,r),('l',1,l)):
        P[f'bip01_{s}_thigh']=RZ(q*t[1])@RX(-t[0]);P[f'bip01_{s}_calf']=RX(t[2]);P[f'bip01_{s}_foot']=RX(t[0]-t[2]*1.)
    return P
def spine(P,f=0,lean=0,head=0,tilt=0,turn=0):
    for b in('spine','spine1','spine2'):P['bip01_'+b]=RZ(lean/3)@RX(f/3)
    P['bip01_neck']=RX(head*.4);P['bip01_head']=RY(turn)@RZ(tilt)@RX(head*.6);return P
HANG=((-.32,-1,.0),(-.16,-1,.22)),((.32,-1,.0),(.16,-1,.22))
SS=2
def shot(name,P,H,skip=(),yaw=0,sx=1,belt=.04):
    m=name if isinstance(name,dict) else get('m/'+name+'.ogf');g=pose(m,P,skip=skip);g['V'][:,0]*=sx
    r=rast.render(g,H*SS,yaw=yaw);z=r['zone'].copy();M=r['mask']
    Rv=RY(yaw);ym=(g['V']@Rv.T)[np.unique(g['I'])];top=ym[:,1].max();x0=ym[:,0].min()
    pel=(g['D']['bip01_pelvis']@np.r_[m['J']['bip01_pelvis'],1])[:3]*[sx,1,1]@Rv.T
    by=(top-(pel[1]+belt))*r['sc']+.03*H*SS;cx=(pel[0]-x0)*r['sc']+.03*H*SS
    yy,xx=np.mgrid[:z.shape[0],:z.shape[1]];by=by+((xx-cx)/(.17*r['sc']))**2*-.012*r['sc']
    low=(z==1)&(yy>by);z[low&(xx<cx)]=4;z[low&(xx>=cx)]=5
    up=((z==4)|(z==5))&(yy<by);z[up]=1
    zz=(z+1).astype(np.uint8)
    for _ in range(3):zz=cv2.medianBlur(zz,9)
    z=np.where(M,np.where(zz>0,zz-1.,z),-1).astype(int)
    # drop tiny islands of a zone: hand them to the neighbour zone
    for k in range(6):
        n,lab,st,_=cv2.connectedComponentsWithStats((z==k).astype(np.uint8))
        for i in range(1,n):
            if st[i,4]<.0012*M.sum():
                c=lab==i;d=cv2.dilate(c.astype(np.uint8),np.ones((5,5)))>0;v=z[d&~c&(z>=0)]
                if len(v):z[c]=np.bincount(v).argmax()
    r['zone']=z;r['gl']=np.isin(r['sub'],[i for i,q in enumerate(m['subs']) if q.get('g')]);return r
B=lambda a,s:cv2.GaussianBlur(a.astype(np.float32),(0,0),s) if s<12 else cv2.resize(cv2.GaussianBlur(cv2.resize(a.astype(np.float32),None,fx=.25,fy=.25,interpolation=3),(0,0),s/4),a.shape[::-1])
def feats(r):
    M=r['mask'];h=M.shape[0]/800
    z=np.where(M,r['z'],np.nan);zf=np.where(M,r['z'],r['z'][M].min()-.15).astype(np.float32)
    ao=np.zeros(M.shape,np.float32)
    for s in(4,10,24):ao+=np.clip((B(zf,s*h)-zf)/(.012*s**.6),0,1)
    ao=1-np.clip(ao/2.2,0,1)
    zd=np.where(M,r['z'],r['z'][M].min()-1).astype(np.float32);k=np.ones((3,3))
    dep=(cv2.dilate(zd,k)-zd)>.022
    n=B3(r['n'],1.2*h);cr=np.zeros(M.shape,np.float32)
    for a in(0,1):cr+=np.linalg.norm(np.roll(n,-2,a)-np.roll(n,2,a),axis=2)
    s=r['sub'].astype(np.float32);sub=(cv2.dilate(s,k)!=cv2.erode(s,k))
    return dict(gl=r['gl']&M,M=M,ao=ao,dep=dep&M,cr=cr*h,sub=sub&M,n=n,h=h)
def B3(a,s):return cv2.GaussianBlur(a,(0,0),s)
def gaps(r,w): # transparent channel between the six zones
    z=(r['zone']+2).astype(np.float32);k=cv2.getStructuringElement(cv2.MORPH_ELLIPSE,(int(w*SS)|1,)*2)
    mx=cv2.dilate(z,k);zz=np.where(z==1,99,z);mn=cv2.erode(zz,k);return (mx!=mn)&(r['zone']>=0)&(mn>1)
def thick(m,w):return cv2.dilate(m.astype(np.uint8),cv2.getStructuringElement(cv2.MORPH_ELLIPSE,(max(1,int(w*SS)|1),)*2))>0
lit=lambda f,d:np.clip(f['n']@n_(d),0,1)
sm=lambda x,a,b:np.clip((x-a)/(b-a),0,1)**2*(3-2*np.clip((x-a)/(b-a),0,1))
rng=np.random.default_rng(3)
def noise(sh,s):
    a=rng.random((int(sh[0]/s)+2,int(sh[1]/s)+2),dtype=np.float32);a=cv2.resize(a,sh[::-1],interpolation=cv2.INTER_CUBIC);return a
def clean(m,a):
    n,l,s,_=cv2.connectedComponentsWithStats(m.astype(np.uint8));keep=s[:,4]>=a*SS*SS;keep[0]=False;return keep[l]
GL=('gas_mask_glass','act_stalker_head_glass','act_stalker_head_glass_02','act_gp7wm_glass','act_eye_lightblue_cm','act_stalker_nebo_5_white','gap_2dae_buyck_jeroen_glass_r')
H=840
OLD='m/stalker_old_outfit.ogf';HEAD=(OLD,('act_stalker_nebo_5_white','act_diger_slemnew','act_att_gasmask_maska','act_gasmask_metro_grey'))
def smooth(r,s): # redraw zone contours as calm vector-like shapes
    z=r['zone'];q=np.stack([B(z==k,s*SS) for k in range(6)]);r['zone']=np.where(q.sum(0)>.5,q.argmax(0),-1);r['mask']=r['zone']>=0
def isl(d,M,lo,hi): # drop dark specks and light specks
    d=clean(d&M,lo);return M&~clean(M&~d,hi)
def flat(f,l,cut,w=2,mn=20,lo=900):return isl(l<cut,f['M'],lo,250)|thick(clean(f['dep'],mn),w)|(thick(clean(f['sub'],60),2)&(np.arange(f['M'].shape[0])[:,None]<f['M'].shape[0]*.2))
def v1():
    m=get('m/stalker_neutral2c_merc.ogf',drop=('act_stalker_bandit_2','act_stalker_head_glass','act_face_mask_03'),add=('m/merc_ps5_wolfhound_outfit.ogf',('act_head_balaclava',)));P=arms(m,((-.44,-1,-.1),(-.02,-1,.1)),((.44,-1,-.1),(.02,-1,.1)),grip=.7);legs(P,(5,2,8),(-3,6,3));spine(P,4,head=5,tilt=-4)
    r=shot(m,P,H,sx=.80);M0=r['mask'];z=r['zone'];hd=cv2.morphologyEx((z==0).astype(np.uint8),cv2.MORPH_CLOSE,cv2.getStructuringElement(2,(56*SS+1,)*2))>0;z[hd&M0]=0;smooth(r,5);z=r['zone'];M=r['mask'];ys=np.where(z==1)[0];cut=ys.min()+.56*(ys.max()-ys.min());yy,xx=np.mgrid[:z.shape[0],:z.shape[1]];cx=xx[z==1].mean()
    g=gaps(r,9)|((z==1)&(abs(yy-cut+((xx-cx)/60)**2*1.5)<4.5*SS));return r,np.ones(z.shape),M&~g
def v2():
    m=get(OLD,weld=True);P=spine({},10,head=9,tilt=3);P=arms(m,*HANG,P,RX(10));legs(P,(3,1,3),(-2,2,2))
    r=shot(m,P,H,sx=.92);f=feats(r);l=lit(f,(-.45,.55,.7))*.65+f['ao']*.55
    d=flat(f,B(l,3*SS),.62);t=np.where(d,.40,1.);t[f['gl']]=.16;return r,t,f['M']&~gaps(r,5)
def v3():
    m=get('m/variantsRogue1Exohelps5m_neutral1_out.ogf',weld=True);P=spine({},8,head=6);P=arms(m,*HANG,P,RX(8));legs(P,(2,1,2),(-2,2,2))
    r=shot(m,P,H,sx=.93);f=feats(r);l=.09+1.0*lit(f,(-.4,.7,.6))*(.25+.75*f['ao'])+.22*(1-np.clip(f['n'][...,2],0,1))**3
    l=np.clip(l*(1-.45*thick(f['dep'],1.6)),0,1);l*=.965+.07*noise(l.shape,2*SS);l[f['gl']]*=.28;return r,np.clip(l*1.1,0,1),f['M']&~gaps(r,3.4)
def v4():
    m=get('m/merc_ps5_wolfhound_outfit.ogf');P=spine({},7,head=5);P=arms(m,*HANG,P,RX(7));legs(P,(2,1,2),(-2,2,2))
    r=shot(m,P,H,sx=.93);f=feats(r);M=f['M'];ed=M&~(cv2.erode(M.astype(np.uint8),cv2.getStructuringElement(2,(4*SS+1,)*2))>0)
    ln=thick(clean(f['dep'],24),2.8)|clean((f['cr']>.6),90)|thick(clean(f['sub'],70),1.8);zg=gaps(r,3.4)
    return r,np.ones(M.shape),np.where(ed|ln|zg,1.,.20)*M
def v5():
    m=get('m/merc_rasvet.ogf',drop=('act_cap2','act_eye_lightblue_cm','act_face_black'),add=HEAD);P=spine({},5,head=6);P=arms(m,((-.5,-1,-.05),(-.3,-1,.2)),((.5,-1,-.05),(.3,-1,.2)),P,RX(5));legs(P,(2,3,2),(-2,3,2))
    r=shot(m,P,H);f=feats(r);M=f['M'];fr=1-np.clip(f['n'][...,2],0,1);a=.13+.9*fr**1.4+.30*(1-f['ao'])+.55*thick(f['dep'],2)+.45*f['gl']
    b=np.clip(a,0,1);gl=B(b*M,5*SS)*.35;a=np.clip(b+gl,.14,1);return r,np.ones(M.shape),a*M*(1-.85*gaps(r,3.4))
def v6():
    m=get('m/trenchcoat_merc_scar_outfit.ogf',weld=True);P=spine({},12,head=13);P=arms(m,*HANG,P,RX(12));legs(P,(2,0,2),(-2,1,2))
    r=shot(m,P,H,sx=.95);f=feats(r);l=1.05*sm(lit(f,(-.75,.62,.02)),.10,.62)+.6*sm(lit(f,(.85,.35,-.05)),.30,.8)
    l=np.clip(l*(.35+.65*f['ao']),0,1);l=np.maximum(l,.20+.12*lit(f,(0,.3,1))*f['ao']);l[thick(clean(f['dep'],30),1.6)]*=.5;yy,xx=np.mgrid[:l.shape[0],:l.shape[1]];z=r['zone'];cx=xx[z==1].mean();by=yy[z==1].max();w=np.clip(1.6*np.exp(-((xx-cx)/(30*SS))**2-((yy-by+50*SS)/(34*SS))**2),0,1);l=l*(1-w)+.30*w;return r,np.clip(l,0,1),f['M']&~gaps(r,3.4)
def v7():
    m=get('m/stalker_neutral4hunter.ogf',weld=True);P={};spine(P,17,lean=-8,head=8,tilt=-6);base=RZ(-8)@RX(17)
    P=arms(m,((-.42,-1,-.02),(.80,-.10,.62),(1,-.05,.3)),((.16,-1,.16),(.03,-1,.12)),P,base);legs(P,(3,1,3),(15,7,26))
    r=shot(m,P,H,sx=.93);f=feats(r);l=lit(f,(-.45,.6,.6))*.65+f['ao']*.55
    d=flat(f,B(l,3*SS),.60,mn=50);t=np.where(d,.40,1.);t[f['gl']]=.16;return r,t,f['M']&~gaps(r,5)
def v8():
    m=get('m/nbc_coat_outfit.ogf',weld=True);P=spine({},6,head=4);P=arms(m,*HANG,P,RX(6));legs(P,(2,0,2),(-2,1,2))
    r=shot(m,P,H,sx=.95);f=feats(r);M=f['M'];l=B(lit(f,(-.25,.75,.6))*.62+f['ao']*.5,2.6*SS);d=clean((l<.60),90)|thick(clean(f['dep'],30),3)|thick(f['gl'],3)
    p0=~d&M;p=clean(p0,1500)|(clean(p0,60)&np.isin(r['zone'],(2,3)));w=noise(M.shape,11*SS)*.6+noise(M.shape,2.2*SS)*.4;big=noise(M.shape,60*SS);edge=B(p,4*SS);wear=(w>.86-.16*big)|((w>.70)&(edge<.6));wear=clean(wear,14);a=np.where(p&~wear,1.,0);a=np.maximum(a,.13*M);return r,np.ones(M.shape),a*(1-gaps(r,5))
def v9():
    m=get('m/isg_lcs_operator_outfit.ogf',weld=True);P=spine({},8,head=7);P=arms(m,((-.5,-1,-.05),(-.14,-1,.3)),((.5,-1,-.05),(.14,-1,.3)),P,RX(8));legs(P,(2,5,2),(-1,5,2))
    r=shot(m,P,H,sx=1.03);f=feats(r);l=B(lit(f,(-.35,.6,.7))*.7+f['ao']*.5,2.4*SS);t=np.select([l<.50,l<.80],[.46,.74],1.);t[thick(clean(f['dep'],30),2.4)]=.28;return r,t,f['M']&~gaps(r,5)
def v10():
    m=get('m/variantsRogue2NoExohps5m_neutral1_outfit.ogf',weld=True);P={};spine(P,13,head=8,turn=-14);P=arms(m,((-.25,-1,-.35),(-.1,-1,.25)),((.25,-1,.35),(.0,-.85,.6)),P,RX(13));legs(P,(26,1,14),(-17,1,16))
    r=shot(m,P,H,yaw=-33);f=feats(r);l=B(lit(f,(-.55,.6,.55))*.7+f['ao']*.5,2.4*SS);t=np.select([l<.48,l<.74],[.32,.64],1.);t[thick(clean(f['dep'],30),2)]=.2;t[f['gl']]=.14;return r,t,f['M']&~gaps(r,5)
PAL={9:('#5a5850','#b0862a','#a8392e')}
def fin(i):
    r,t,a=globals()[f'v{i}']();a=np.asarray(a,np.float32);t=np.asarray(t,np.float32);dn=lambda x:cv2.resize(x.astype(np.float32),None,fx=1/SS,fy=1/SS,interpolation=cv2.INTER_AREA)
    A=dn(a);T=dn(t*a)/np.maximum(A,1e-4);Z=[dn((r['zone']==k)*1.) for k in range(6)]
    np.savez_compressed(f'o{i}.npz',A=A,T=T,Z=np.array(Z));return i
# demo state per zone (permanent,temporary)
S0=[(1,0),(.72,.0),(.34,.0),(.85,.15),(.9,0),(.45,.25)]
C=[np.array(c,float) for c in((0xc9,0xc3,0xb6),(0xb0,0x86,0x2a),(0x5f,0x30,0x2a))]
def comp(i,S,bg=(20,21,20)):
    d=np.load(f'o{i}.npz');A,T,Z=d['A'],d['T'],d['Z'];h,w=A.shape;o=np.ones((h,w,3))*bg
    for k in range(6):
        ys=np.where(Z[k]>.5)[0];y0,y1=ys.min(),ys.max();yy=(y1-np.arange(h))/(y1-y0);p,q=S[k];CC=[np.array([int(c[j:j+2],16) for j in(1,3,5)],float) for c in PAL[i]] if i in PAL else C;col=np.where((yy<=p)[:,None],CC[0],np.where((yy<=p+q)[:,None],CC[1],CC[2]))[:,None]
        o+= (Z[k]*A)[...,None]*(col*T[...,None]-bg)
    return np.clip(o,0,255).astype(np.uint8)[:,:,::-1]
if __name__=='__main__':
    from concurrent.futures import ProcessPoolExecutor as E
    ids=[int(x) for x in sys.argv[1:]] or range(1,11)
    with E(4) as e:list(e.map(fin,ids))
    im=[];sm_=[]
    for i in range(1,11):
        c=comp(i,S0);w=np.full((H,440,3),20,np.uint8);x=(440-c.shape[1])//2
        if x<0:c=c[:,-x:-x+440];x=0
        w[:,x:x+c.shape[1]]=c;w=w.copy();q=cv2.resize(c,None,fx=290/H,fy=290/H,interpolation=3);w[-292:-2,-q.shape[1]-2:-2]=w[-292:-2,-q.shape[1]-2:-2];sm_.append(q);cv2.putText(w,str(i),(8,40),0,1.2,(255,255,255),2);im.append(w)
    cv2.imwrite('c1.jpg',np.hstack(im[:5]));cv2.imwrite('c2.jpg',np.hstack(im[5:]))
    hh=np.full((300,1700,3),20,np.uint8);x=5
    for q in sm_:
        hh[5:5+q.shape[0],x:x+q.shape[1]]=q;x+=q.shape[1]+25
    cv2.imwrite('c3.png',hh[:,:x])
