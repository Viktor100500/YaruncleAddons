import struct,numpy as np
def chunks(b):
    o=0;r={}
    while o+8<=len(b):
        t,s=struct.unpack_from('<II',b,o);r[t&0x7fffffff]=b[o+8:o+8+s];o+=8+s
    return r
def zs(b,o):
    e=b.index(0,o);return b[o:e].decode('cp1251','replace'),e+1
def eul(r): # xray setXYZi
    import math
    x,y,z=r;sh,ch=math.sin(x),math.cos(x);sp,cp=math.sin(y),math.cos(y);sb,cb=math.sin(z),math.cos(z)
    cc,cs,sc,ss=ch*cb,ch*sb,sh*cb,sh*sb
    return None
def load(p):
    c=chunks(open(p,'rb').read());out={'subs':[],'bones':[]}
    # children chunk = 9
    for i,sub in sorted(chunks(c[9]).items()) if 9 in c else []:
        k=chunks(sub);tex,o=zs(k[2],0);sh,_=zs(k[2],o)
        v=k[3];fmt,n=struct.unpack_from('<II',v)
        link={0x12071980:1,1:1,0x240e3300:2,2:2,3:3,4:4}.get(fmt)
        body=v[8:]
        F=lambda a,b:np.frombuffer(body,np.uint8).reshape(n,-1)[:,a:b].copy()
        st=len(body)//n
        f=lambda a,m:F(a,a+4*m).copy().view('<f4').reshape(n,m)
        if link==1: P=f(0,3);N=f(12,3);uv=f(48,2);B=F(56,60).view('<u4');W=np.ones((n,1))
        else:
            B=F(0,2*link).view('<u2');q=2*link
            P=f(q,3);N=f(q+12,3);w=f(q+48,link-1);uv=f(q+48+4*(link-1),2)
            if link==2: W=np.c_[1-w[:,0],w[:,0]]
            else: W=np.c_[w,1-w.sum(1)]
        idx=k[4];ni=struct.unpack_from('<I',idx)[0];I=np.frombuffer(idx,'<u2',ni,4).reshape(-1,3).astype(int)
        if 6 in k: # swi progressive: use LOD0
            s=k[6];cnt=struct.unpack_from('<4II',s,0)[4];off,nt,nv=struct.unpack_from('<IHH',s,20);I=np.frombuffer(idx,'<u2',nt*3,4+off*2).reshape(-1,3).astype(int)
        out['subs'].append(dict(tex=tex,sh=sh,P=P,N=N,uv=uv,B=B.astype(int),W=W,I=I,st=st,fmt=fmt))
    if 13 in c:
        b=c[13];n=struct.unpack_from('<I',b)[0];o=4
        for _ in range(n):
            a,o=zs(b,o);p2,o=zs(b,o);o+=60;out['bones'].append([a,p2])
    if 16 in c:
        b=c[16];o=0
        for q in out['bones']:
            o+=4;_,o=zs(b,o);o+=112;o+=4+4*0
            # jointIK: type4 limits3*(2+1+1)f=48 spring damp 8 ikflags4 breakforce breaktorque 8 friction4 =76
            o+=76-4+0
            r=struct.unpack_from('<6f',b,o);o+=24+16;q+= [r]
    out['keys']={k:len(v) for k,v in c.items()}
    return out
