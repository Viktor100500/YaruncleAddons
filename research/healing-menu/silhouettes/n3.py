import cv2,numpy as np
W,H=1024,1536
R='/mnt/project-files/medicine-ui/silhouettes/refs/ref%d.png'
EX=[(1024,0),(640,30),(664,62),(686,120),(682,165),(655,184),(634,186),(628,206),(612,216),(596,238),(604,246),(650,274),(666,278),(696,306),(713,370),(722,430),(740,495),(753,545),(770,600),(780,660),(778,690),(788,750),(781,800),(748,828),(722,826),(722,730),(690,600),(668,560),(668,730),(682,800),(694,880),(704,980),(711,1060),(725,1140),(739,1200),(746,1270),(728,1292),(736,1360),(766,1408),(806,1440),(806,1480),(1024,1480)]
NECK={1:[(484,186),(500,212),(528,236),(566,253),(600,248),(612,236)],2:[(432,236),(462,234),(470,262),(484,282),(510,293),(536,282),(546,262),(556,234),(592,236)]}
GAPW={1:9,2:5}
el=lambda k:cv2.getStructuringElement(cv2.MORPH_ELLIPSE,(k,k))
def gray(i):return cv2.cvtColor(cv2.imread(R%i),6).astype(np.float32)
def big(m,a):
    n,l,s,_=cv2.connectedComponentsWithStats(m.astype(np.uint8));k=s[:,4]>=a;k[0]=0;return k[l]
def fill(m,amax):
    n,l,s,_=cv2.connectedComponentsWithStats((~m).astype(np.uint8));k=s[:,4]<amax;k[0]=0;return m|k[l]
def zones(i):
    g=gray(i);s=cv2.GaussianBlur(g,(0,0),{1:1.6,2:2.2,3:1.5}[i]);m=s>{1:41,2:62,3:40}[i]
    if i==1:e=np.zeros((H,W),np.uint8);cv2.fillPoly(e,[np.array(EX)],1);m&=e==0
    if i==1:m=cv2.morphologyEx(big(m,300).astype(np.uint8),cv2.MORPH_CLOSE,el(9))>0
    if i==2:m=cv2.morphologyEx(big(m,300).astype(np.uint8),cv2.MORPH_CLOSE,el(7))>0
    if i in NECK:
        c=np.zeros((H,W),np.uint8);cv2.polylines(c,[np.array(NECK[i])],False,1,GAPW[i],cv2.LINE_8);
    m=fill(big(m,2500),{1:26000,2:9000,3:60000}[i])
    if i==2: # everything inside the hood belongs to the head
        h=np.zeros((H,W),np.uint8);cv2.fillPoly(h,[np.array([(432,236),(440,150),(510,60),(580,150),(592,236),(556,234),(546,262),(536,282),(510,290),(484,282),(470,262),(462,234)])],1);hm=cv2.morphologyEx((m&(np.arange(H)[:,None]<240)).astype(np.uint8),cv2.MORPH_CLOSE,el(121))>0;m|=(h>0)&hm|((h>0)&(np.arange(H)[:,None]>=234))
    if i in NECK:m&=c==0
    m=cv2.morphologyEx(m.astype(np.uint8),cv2.MORPH_OPEN,el(3))>0
    n,l,s,ct=cv2.connectedComponentsWithStats(m.astype(np.uint8),connectivity=4);o=np.argsort(-s[1:,4])[:6]+1
    print(i,[(tuple(s[k][:5]),ct[k].round().tolist()) for k in np.argsort(-s[1:,4])[:9]+1]);return g,l,o,ct,m
if __name__=='__main__':
    T=[]
    C=np.array([[80,80,255],[80,255,80],[255,160,60],[60,220,255],[255,80,255],[255,255,80]],float)
    for i in(1,2,3):
        g,l,o,ct,m=zones(i);v=np.dstack([np.clip(g*1.6,0,255)]*3)
        for j,k in enumerate(o):v[l==k]=v[l==k]*.6+C[j]*.4
        T.append(v[::2,::2])
    cv2.imwrite('n3.png',np.hstack(T).astype(np.uint8))
