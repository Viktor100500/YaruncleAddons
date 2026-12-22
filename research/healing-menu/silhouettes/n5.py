import n3,n4,cv2,numpy as np
from n4 import *
def edit():
    a=cv2.imread(R%3);g0=a.copy()
    # 1. close the old leg cuts: relight the hip band from the distance to the outline, as on the rest of the body
    e=np.zeros((H,W),np.uint8)
    for p in([(340,700),(360,710),(380,722),(410,744),(430,767),(449,793),(464,822),(474,856)],[(680,700),(660,710),(640,722),(610,745),(590,766),(570,793),(555,822),(546,856)]):cv2.polylines(e,[np.array(p)],False,255,19)
    g=cv2.cvtColor(a,6).astype(np.float32);bl=cv2.GaussianBlur(g,(0,0),1.5);m=bl>42
    # outline: fit smooth edges through the rows that the cuts did not touch
    m=fill(big(m,3000),60000);w0=np.zeros((H,W),bool);w0[600:1000,330:692]=1;rows=np.arange(600,960);mm=m.copy()
    def edge(f,bad):
        v=np.array([f(np.where(m[y,330:690])[0]+330) for y in rows],float);k=np.isfinite(v)&~((rows>=bad[0])&(rows<=bad[1]))&(rows>bad[0]-50)&(rows<bad[1]+50);p=np.polyfit(rows[k]-750,v[k],4);u=v.copy();b=(rows>=bad[0])&(rows<=bad[1]);u[b]=np.polyval(p,rows[b]-750);return u
    Lo=edge(lambda x:x.min(),(690,735));Ro=edge(lambda x:x.max(),(690,735))
    Li=edge(lambda x:x[x<505].max() if (x<505).any() else np.nan,(806,866));Ri=edge(lambda x:x[x>515].min() if (x>515).any() else np.nan,(806,866))
    for n,y in enumerate(rows):
        r=np.zeros(W,bool);r[int(round(Lo[n])):int(round(Ro[n]))+1]=1
        if 690<=y<=870:
            if y>=768:r[int(round(Li[n]))+1:int(round(Ri[n]))]=0
            mm[y]=r&(np.arange(W)>330)&(np.arange(W)<690)|(m[y]&((np.arange(W)<=330)|(np.arange(W)>=690)))
    m=cv2.GaussianBlur(mm.astype(np.float32),(0,0),2.2)>.5;d=cv2.distanceTransform(m.astype(np.uint8),cv2.DIST_L2,5);ok=(m&w0)&(cv2.dilate(e,el(19))==0)
    q0=np.arange(0,150,3);b=np.array([np.median(g[ok&(d>=q)&(d<q+3)]) if (ok&(d>=q)&(d<q+3)).sum()>30 else np.nan for q in q0]);v=np.isfinite(b);prof=np.interp(q0,q0[v],b[v]);prof[2:]=cv2.GaussianBlur(prof[2:].astype(np.float32).reshape(-1,1),(1,9),2).ravel()
    ds=np.where(d>8,cv2.GaussianBlur(d,(0,0),6),d);model=np.where(m,np.interp(ds,q0+1.5,prof),24).astype(np.float32);model=cv2.GaussianBlur(model,(0,0),1.4)
    # keep the picture's own large-scale light: scale the model to its surroundings
    wt=(ok&m).astype(np.float32);ra=cv2.GaussianBlur(wt*g/np.maximum(model,20),(0,0),30)/np.maximum(cv2.GaussianBlur(wt,(0,0),30),1e-3);model=np.where(m,model*np.clip(ra,.6,1.5),model)
    hp=g-cv2.GaussianBlur(g,(0,0),2.5);Y,X=np.mgrid[:H,:W];gr=hp[460+Y%140,420+X%180]
    k=np.clip((Y-672)/26,0,1)*np.clip((890-Y)/26,0,1)*((X>325)&(X<700));k=k*k*(3-2*k);k=np.where(cv2.dilate(e,el(9))>0,1,k)
    new=model+np.where(m,gr,gr*.3);a=a*(1-k[...,None])+new[...,None]*np.array([.985,1.,1.005])*k[...,None]
    # 2. turn the hands over: mirror each one about its own forearm axis
    yy,xx=np.mgrid[:H,:W].astype(np.float32)
    for cx,cy,dx in((212,685,-.46),(806,685,.46)):
        d=np.array([dx,.89]);d/=np.linalg.norm(d);
        q=np.arange(-60,61);bb=cv2.GaussianBlur(g,(0,0),1.5);c=[bb[int(round(cy-d[0]*t)),int(round(cx+d[1]*t))]>45 for t in q];lo=hi=60
        while c[lo-1]:lo-=1
        while c[hi+1]:hi+=1
        o=(q[lo]+q[hi])/2;print('wrist',q[lo],q[hi]);cx,cy=cx+d[1]*o,cy-d[0]*o;rx,ry=xx-cx,yy-cy;s=rx*d[0]+ry*d[1];mx,my=2*s*d[0]-rx+cx,2*s*d[1]-ry+cy
        m=cv2.remap(a.astype(np.float32),mx.astype(np.float32),my.astype(np.float32),cv2.INTER_CUBIC,borderMode=cv2.BORDER_REFLECT);k=np.clip((s+7)/14,0,1)*np.clip((165-np.hypot(rx,ry))/12,0,1)*(abs(xx-cx)<112);a=a*(1-k[...,None])+m*k[...,None]
    return np.clip(a,0,255).astype(np.uint8)
BELT=[(340,628),(400,640),(455,646),(510,648),(565,646),(620,640),(680,628)]
def setup():
    a=edit();cv2.imwrite('ref3b.png',a);old=n3.gray;n3.gray=lambda i:cv2.cvtColor(a,6).astype(np.float32) if i==3 else old(i)
    n4.CUT[3]=CUT[3][:3]+[(BELT,10),([(510,648),(510,790)],9)]
if __name__=='__main__':
    setup();print(out(3));from var import comp,S0
    a=cv2.imread('ref3b.png');x=np.clip(a.astype(float)*1.7,0,255).astype(np.uint8)[:1000]
    o=[cv2.resize(x,None,fx=1,fy=1),comp(83,S0),comp(83,[(1,0)]*6)];cv2.imwrite('n5.png',np.hstack(o))
