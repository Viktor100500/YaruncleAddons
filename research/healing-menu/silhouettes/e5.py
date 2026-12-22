from var import *
import var,exo
from exo import *
WH='m/merc_ps5_wolfhound_outfit.ogf'
DROP_ARM={120,122,130,131,101,121,132,119,129,136,123}
DROP_LEG=set()
def mirror(fr,ids):
    n={i:(fr['part']==i).sum() for i in np.unique(fr['part'])};c={i:fr['P'][np.unique(fr['I'][fr['part']==i])].mean(0) for i in n};o=set(ids)
    for i in ids:
        t=c[i]*[-1,1,1];j=min((k for k in c if n[k]==n[i] and c[k][0]<0),key=lambda k:np.linalg.norm(c[k]-t))
        if np.linalg.norm(c[j]-t)<.06:o.add(j)
        else:print('no mirror',i)
    return o
def model(drop=DROP_ARM,head=True):
    import lib
    m=exo.model();fr=[s for s in m['subs'] if s['tex']=='frame'][0];d=mirror(fr,drop);k=~np.isin(fr['part'],list(d));fr['I']=fr['I'][k];fr['part']=fr['part'][k]
    if head:
        m['subs']=[s for s in m['subs'] if s['tex'] in('suit','frame')]
        q=get(WH,weld=True);m['subs']+=[s for s in q['subs'] if nm(s) in head]
    return m
def tube(pts,rad,z,sub,rib=.034,dep=.13,seg=14):
    """ribbed hose along a Catmull-Rom curve, returned as mesh pieces"""
    p=np.array(pts,float);p=np.vstack([2*p[0]-p[1],p,2*p[-1]-p[-2]]);C=[]
    for i in range(1,len(p)-2):
        t=np.linspace(0,1,60,endpoint=False)[:,None];a,b,c,d=p[i-1:i+3];C.append(.5*(2*b+(c-a)*t+(2*a-5*b+4*c-d)*t*t+(-a+3*b-3*c+d)*t**3))
    C=np.vstack(C+[p[-2:-1]]);L=np.r_[0,np.cumsum(np.linalg.norm(np.diff(C,axis=0),axis=1))];n=int(L[-1]/.0034);s=np.linspace(0,L[-1],n);C=np.c_[[np.interp(s,L,C[:,k]) for k in range(3)]].T
    T=np.gradient(C,axis=0);T/=np.linalg.norm(T,axis=1,keepdims=True);A=np.cross(T,[0,0,1.]);A/=np.linalg.norm(A,axis=1,keepdims=True);B_=np.cross(T,A)
    ph=np.cos(2*np.pi*s/rib);R=rad*(1+dep*np.tanh(2.5*ph));dR=np.gradient(R,s);th=np.linspace(0,2*np.pi,seg,endpoint=False)
    V=[];N=[]
    for t in th:
        u=A*np.cos(t)+B_*np.sin(t);V.append(C+u*R[:,None]);N.append(u-T*np.clip(dR,-1,1)[:,None])
    V=np.stack(V,1).reshape(-1,3);N=np.stack(N,1).reshape(-1,3);N/=np.linalg.norm(N,axis=1,keepdims=True)
    I=[];k=np.arange(seg);k2=(k+1)%seg
    for i in range(n-1):a=i*seg;I+=[np.c_[a+k,a+k2,a+seg+k],np.c_[a+k2,a+seg+k2,a+seg+k]]
    Z=np.zeros((len(V),6));Z[:,z]=1;return V,N,Z,np.vstack(I),sub,np.repeat((ph if dep else ph*0+1)[:,None],seg,0)
def addg(g,parts):
    for V,N,Z,I,sub,*u in parts:
        o=len(g['V']);g['V']=np.vstack([g['V'],V]);g['N']=np.vstack([g['N'],N]);g['Z']=np.vstack([g['Z'],Z]);g['UV']=np.vstack([g['UV'],np.c_[u[0] if u else np.ones(len(V)),np.zeros(len(V))]]);g['I']=np.vstack([g['I'],I+o]);g['S']=np.concatenate([g['S'],np.full(len(I),sub)])
    return g
def at(g,m,b):return (g['D'][b]@np.r_[m['J'][b],1])[:3]
def shotx(m,P,H,extra=None,**k):
    """shot() with extra geometry added after posing"""
    o=var.pose
    def p2(mm,ps,**kk):
        g=o(mm,ps,**kk);return extra(g,mm) if extra else g
    var.pose=p2
    try:return var.shot(m,P,H,**k)
    finally:var.pose=o
def grey(r):
    l=np.clip(r['n']@n_((-.4,.6,.7)),0,1)*200+35;l[~r['mask']]=30;return l.astype(np.uint8)
LZ=.128
DA={79,89,101,119,120,121,122,123,129,130,131,132,136}
DL={85,88,100,106,108,111,112}
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components as CC
def comps(s):
    _,ix=np.unique(np.round(s['P'],4),axis=0,return_inverse=True);ix=ix.ravel();I=ix[s['I']];n=ix.max()+1
    return CC(coo_matrix((np.ones(len(I)*2),(np.r_[I[:,0],I[:,1]],np.r_[I[:,1],I[:,2]])),shape=(n,n)),directed=False)[1][I[:,0]]
def exo5(hands=False):
    m=model(DA|DL,('act_stalker_neutral4b',))
    for s in m['subs']:
        if nm(s)=='act_stalker_neutral4b':
            c=comps(s);k=np.ones(len(c),bool)
            for i in np.unique(c):
                v=s['P'][np.unique(s['I'][c==i])]
                if v[:,1].min()>1.82:k[c==i]=False
            s['I']=s['I'][k]
        if s['tex']=='suit' and not hands:
            nmz=[b[0] for b in m['bones']];hb=np.array([('hand' in n or 'finger' in n) for n in nmz]);B0=s['B'].reshape(len(s['P']),-1);w=(hb[B0]*s['W']).sum(1);s['I']=s['I'][~(w[s['I']]>.5).all(1)]
    n=len(m['subs']);m['subs']+=[dict(m['subs'][0],tex=t,I=np.zeros((0,3),int),g=t=='lens') for t in('metal','lens','glove')];m['X']=dict(metal=n,lens=n+1,glove=n+2);return m
def blob(c,ax3,hs,e,z,sub,n=40):
    """superellipsoid: ax3 rows = axes, hs = half sizes, e = squareness"""
    u=np.linspace(-np.pi/2,np.pi/2,n);v=np.linspace(-np.pi,np.pi,2*n,endpoint=False);u,v=np.meshgrid(u,v,indexing='ij');f=lambda q,p:np.sign(q)*abs(q)**p
    a=2/e;d=np.stack([f(np.cos(u),a)*f(np.cos(v),a),f(np.cos(u),a)*f(np.sin(v),a),f(np.sin(u),a)],-1).reshape(-1,3)
    q=2-a;nn=np.stack([f(np.cos(u),q)*f(np.cos(v),q),f(np.cos(u),q)*f(np.sin(v),q),f(np.sin(u),q)],-1).reshape(-1,3)/hs;V=c+(d*hs)@ax3;N=nn@ax3;N/=np.linalg.norm(N,axis=1,keepdims=True)+1e-9
    I=[];m=2*n;k=np.arange(m);k2=(k+1)%m
    for i in range(n-1):A=i*m;I+=[np.c_[A+k,A+k2,A+m+k],np.c_[A+k2,A+m+k2,A+m+k]]
    Z=np.zeros((len(V),6));Z[:,z]=1;return V,N,Z,np.vstack(I),sub
def ring(c,nrm,R,r,z,sub):
    nrm=n_(nrm);a=n_(np.cross([0,1,0],nrm));b=np.cross(nrm,a);t=np.linspace(0,2*np.pi,49);p=c+R*(np.cos(t)[:,None]*a+np.sin(t)[:,None]*b)
    V=[];N=[];s=12
    for q in np.linspace(0,2*np.pi,s,endpoint=False):
        o=(np.cos(t)[:,None]*a+np.sin(t)[:,None]*b)*np.cos(q)+nrm*np.sin(q);V.append(p+r*o);N.append(o)
    V=np.stack(V,1).reshape(-1,3);N=np.stack(N,1).reshape(-1,3);I=[];k=np.arange(s);k2=(k+1)%s
    for i in range(48):A=i*s;I+=[np.c_[A+k,A+k2,A+s+k],np.c_[A+k2,A+s+k2,A+s+k]]
    Z=np.zeros((len(V),6));Z[:,z]=1;return V,N,Z,np.vstack(I),sub
def extra5(g,m):
    X=m['X'];out=[]
    H4=g['D']['bip01_head'];h=lambda p:(H4@np.r_[p,1])[:3];hv=lambda v:H4[:3,:3]@np.array(v,float)
    for s in(-1,1):
        n=hv((s*.38,.10,1));c=h((s*.0415,1.742,LZ));a=n_(np.cross([0,1,0],n));b=n_(np.cross(n,a));A=np.array([a,b,n_(n)])
        out.append(blob(c,A,np.array([.030,.030,.012]),2.,0,X['lens']));out.append(ring(c+n_(n)*.004,n,.030,.0055,0,X['metal']))
        out.append(tube([h((s*.032,1.828,.124)),h((s*.034,1.852,.110)),h((s*.036,1.868,.085)),h((s*.037,1.874,.045)),h((s*.037,1.868,.02))],.0062,0,X['metal'],dep=0))
    n=hv((0,-.12,1));out.append(ring(h((0,1.655,.158)),n,.017,.006,0,X['metal']))
    part=lambda q,b:g['V'][q]
    for s,b,z in((1,'l',3),(-1,'r',2)):
        if at(g,m,f'bip01_{b}_hand')[0]*s<0:raise SystemExit('side')
        S=at(g,m,f'bip01_{b}_upperarm');E=at(g,m,f'bip01_{b}_forearm');W=at(g,m,f'bip01_{b}_hand');d=n_(W-E);u=n_(E-S)
        o1=n_(np.array([s,0,0])-u*(u[0]*s));o2=n_(np.array([s,0,0])-d*(d[0]*s))
        up=E-u*.05+o1*.086;lo=E+d*.045+o2*.080;wr=W-d*.012+o2*.046
        top=h((s*.235,1.665,-.03)) if 0 else np.array([s*.235,g['top'] if 'top' in g else S[1]+.115,S[2]-.02])
        out.append(tube([top,top+[s*.06,-.006,0],S+o1*.112+u*.03,S+u*.14+o1*.106,up],.025,z,X['metal'],rib=.030,dep=.16))
        out.append(tube([up,lo],.016,z,X['metal'],dep=0));mid=lo*.4+wr*.6
        out.append(tube([lo,lo*.45+wr*.55],.024,z,X['metal'],dep=0));out.append(tube([lo*.5+wr*.5,wr],.013,z,X['metal'],dep=0))
        A=np.array([o2,n_(np.cross(d,o2)),d]);A[1]*=np.sign(A[1][2]) or 1
        out.append(blob(W+d*.074,A,np.array([.044,.050,.050]),3.0,z,X['glove']));out.append(blob(W+d*.02,A,np.array([.036,.040,.045]),2.3,z,X['glove']))
        T=n_(d*.8+o2*.42);T2=np.array([n_(np.cross(T,A[1])),A[1],T]);out.append(blob(W+d*.062-o2*.018+A[1]*.046,T2,np.array([.0155,.0175,.038]),2.3,z,X['glove']))
    return addg(g,out)
def build5(H_=H,u=.46,f=.14,grip=1):
    m=exo5();P=spine({},5,head=6);P=arms(m,((-u,-1,-.05),(-f,-1,.2)),((u,-1,-.05),(f,-1,.2)),P,RX(5));legs(P,(2,3,2),(-2,3,2))
    return m,shotx(m,P,H_,extra5)
