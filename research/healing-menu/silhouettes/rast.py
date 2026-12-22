import numpy as np,ogf,math
def RX(a):a=math.radians(a);c,s=math.cos(a),math.sin(a);return np.array([[1,0,0],[0,c,-s],[0,s,c]])
def RY(a):a=math.radians(a);c,s=math.cos(a),math.sin(a);return np.array([[c,0,s],[0,1,0],[-s,0,c]])
def RZ(a):a=math.radians(a);c,s=math.cos(a),math.sin(a);return np.array([[c,-s,0],[s,c,0],[0,0,1]])
def rest(bones):
    G={};names=[b[0] for b in bones]
    for b in bones:
        n,p,r=b;x,y,z=r[:3];h,pp,bb=-y,-x,-z
        sh,ch,sp,cp,sb,cb=math.sin(h),math.cos(h),math.sin(pp),math.cos(pp),math.sin(bb),math.cos(bb)
        M=np.eye(4);M[:3,:3]=[[ch*cb-sp*sh*sb,-cp*sb,sp*ch*sb+sh*cb],[sp*sh*cb+ch*sb,cp*cb,sh*sb-sp*ch*cb],[-cp*sh,sp,cp*ch]];M[3,:3]=r[3:]
        G[n]=M@G[p] if p in G else M
    return names,{n:G[n][3,:3] for n in names}
def zone(n):
    if any(k in n for k in('head','eye','jaw','neck')):return 0
    if 'l_' in n and any(k in n for k in('upperarm','forearm','hand','finger')):return 3
    if 'r_' in n and any(k in n for k in('upperarm','forearm','hand','finger')):return 2
    if 'l_' in n and any(k in n for k in('thigh','calf','foot','toe')):return 5
    if 'r_' in n and any(k in n for k in('thigh','calf','foot','toe')):return 4
    return 1
def pose(m,ps,skip=()):
    names,J=rest(m['bones']);D={}
    for n,p,_ in m['bones']:
        L=np.eye(4)
        if n in ps:
            R=ps[n];L[:3,:3]=R;L[:3,3]=J[n]-R@J[n]
        D[n]=D[p]@L if p in D else L
    DD=np.array([D[n] for n in names]);Z=np.array([zone(n) for n in names]);V=[];N=[];I=[];UV=[];ZN=[];S=[];o=0;NB=[]
    for si,s in enumerate(m['subs']):
        t=s['tex'].split('\\')[-1]
        if t in skip:continue
        B=s['B'].reshape(len(s['P']),-1);W=s['W'];M=(DD[B]*W[...,None,None]).sum(1)
        V.append(np.einsum('nij,nj->ni',M[:,:3,:3],s['P'])+M[:,:3,3]);N.append(np.einsum('nij,nj->ni',M[:,:3,:3],s['N']))
        zw=np.zeros((len(B),6));[np.add.at(zw,(np.arange(len(B)),Z[B[:,k]]),W[:,k]) for k in range(B.shape[1])]
        ZN.append(zw);UV.append(s['uv']);I.append(s['I']+o);S.append(np.full(len(s['I']),si));o+=len(B)
    return dict(V=np.vstack(V),N=np.vstack(N),Z=np.vstack(ZN),UV=np.vstack(UV),I=np.vstack(I),S=np.concatenate(S),J=J,D=D)
def render(g,H=1200,yaw=0,pitch=0,pad=.03,ysc=None,thick=False):
    R=RX(pitch)@RY(yaw);V=g['V']@R.T;N=g['N']@R.T
    used=V[np.unique(g['I'])];mn,mx=used.min(0),used.max(0);sc=H*(1-2*pad)/(mx[1]-mn[1]);W=int((mx[0]-mn[0])*sc+2*pad*H)+1
    # character looks towards -z or +z; flip decided by caller through yaw
    X=(V[:,0]-mn[0])*sc+pad*H;Y=(mx[1]-V[:,1])*sc+pad*H;Zd=V[:,2]
    zb=np.full((H,W),-1e9);nb=np.zeros((H,W,3),np.float32);zn=np.zeros((H,W,6),np.float32);uv=np.zeros((H,W,2),np.float32);sb=np.full((H,W),-1,np.int16);th=np.zeros((H,W),np.float32)
    A=np.c_[X,Y]
    for t,(a,b,c) in enumerate(g['I']):
        p,q,r=A[a],A[b],A[c]
        x0=max(int(min(p[0],q[0],r[0])),0);x1=min(int(max(p[0],q[0],r[0]))+2,W);y0=max(int(min(p[1],q[1],r[1])),0);y1=min(int(max(p[1],q[1],r[1]))+2,H)
        d=(q[1]-r[1])*(p[0]-r[0])+(r[0]-q[0])*(p[1]-r[1])
        if abs(d)<1e-9 or x1<=x0 or y1<=y0:continue
        xs=np.arange(x0,x1)+.5;ys=(np.arange(y0,y1)+.5)[:,None]
        u=((q[1]-r[1])*(xs-r[0])+(r[0]-q[0])*(ys-r[1]))/d;v=((r[1]-p[1])*(xs-r[0])+(p[0]-r[0])*(ys-r[1]))/d;w=1-u-v
        ins=(u>=-1e-4)&(v>=-1e-4)&(w>=-1e-4)
        if not ins.any():continue
        z=u*Zd[a]+v*Zd[b]+w*Zd[c];S=np.s_[y0:y1,x0:x1]
        th[S]+=np.where(ins,z*(1 if d>0 else -1),0)
        m=ins&(z>zb[S])
        if not m.any():continue
        zb[S][m]=z[m];uu,vv,ww=u[m][:,None],v[m][:,None],w[m][:,None]
        nb[S][m]=uu*N[a]+vv*N[b]+ww*N[c];zn[S][m]=uu*g['Z'][a]+vv*g['Z'][b]+ww*g['Z'][c];uv[S][m]=uu*g['UV'][a]+vv*g['UV'][b]+ww*g['UV'][c];sb[S][m]=g['S'][t]
    nb/=np.linalg.norm(nb,axis=2,keepdims=True)+1e-9
    return dict(z=zb,n=nb,zone=np.where(sb>=0,zn.argmax(2),-1),uv=uv,sub=sb,mask=sb>=0,thick=np.abs(th),sc=sc)
