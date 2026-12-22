import random,math
from PIL import Image,ImageDraw,ImageFilter,ImageChops
L={'A':[[(0,1),(.45,0),(.95,1)],[(.18,.62),(.8,.6)]],'B':[[(0,0),(.02,1)],[(0,0),(.7,.1),(.65,.42),(.05,.48),(.85,.6),(.75,.97),(.02,1)]],'C':[[(.9,.12),(.45,0),(.05,.4),(.15,.88),(.55,1),(.95,.85)]],'D':[[(.05,0),(.05,1)],[(-.05,.02),(.6,.1),(.9,.5),(.6,.92),(0,1)]],'E':[[(.85,0),(.05,.04),(.05,1),(.9,.95)],[(.05,.5),(.7,.46)]],'F':[[(.9,0),(.05,.05),(.08,1)],[(.05,.5),(.7,.44)]],'G':[[(.9,.15),(.5,0),(.05,.45),(.25,.95),(.8,.92),(.88,.58),(.5,.58)]],'H':[[(.05,0),(.08,1)],[(.85,0),(.82,1)],[(.05,.52),(.85,.46)]],'I':[[(.4,0),(.42,1)]],'K':[[(.05,0),(.08,1)],[(.85,.02),(.1,.55),(.9,1)]],'L':[[(.1,0),(.08,.97),(.85,.93)]],'M':[[(0,1),(.12,0),(.5,.65),(.88,0),(1,1)]],'N':[[(.02,1),(.08,0),(.82,.98),(.88,0)]],'O':[[(.45,0),(.05,.4),(.2,.92),(.65,.97),(.92,.5),(.72,.06),(.4,0)]],'P':[[(.05,0),(.08,1)],[(.02,.02),(.75,.1),(.75,.45),(.08,.55)]],'R':[[(.05,0),(.08,1)],[(.02,.02),(.75,.08),(.72,.42),(.1,.52),(.9,1)]],'S':[[(.85,.1),(.4,0),(.1,.25),(.8,.62),(.7,.93),(.05,.95)]],'U':[[(.05,0),(.12,.8),(.5,1),(.82,.8),(.88,0)]],'Y':[[(.05,0),(.45,.48),(.9,0)],[(.45,.48),(.4,1)]],'T':[[(0,.03),(.95,0)],[(.47,.02),(.5,1)]]}
def noise(w,h,s,lo,hi):
    a=Image.effect_noise((max(2,w//s),max(2,h//s)),90).resize((w,h),3); return a.point(lambda v:int(lo+(hi-lo)*v/255))
def smooth(p):
    o=[]
    for i in range(len(p)-1):
        a,b,c,d=p[max(i-1,0)],p[i],p[i+1],p[min(i+2,len(p)-1)]
        for k in range(8):
            t=k/8; o.append(tuple(.5*((2*b[n])+(-a[n]+c[n])*t+(2*a[n]-5*b[n]+4*c[n]-d[n])*t*t+(-a[n]+3*b[n]-3*c[n]+d[n])*t**3) for n in(0,1)))
    return o+[p[-1]]
def make(txt,path,W=2048,H=512):
    random.seed(txt); g=Image.merge('RGB',[noise(W,H,3,a,b) for a,b in((104,134),(105,134),(102,128))]) # metal
    st=noise(W,H,40,150,255); g=ImageChops.multiply(g,Image.merge('RGB',[st]*3)); d=ImageDraw.Draw(g)
    y=lambda v:int(H*(1-v))
    for _ in range(260):
        x=random.randrange(W); yy=random.randrange(H); l=random.randint(8,60); c=random.randint(120,190); d.line((x,yy,x+l,yy+random.randint(-3,3)),fill=(c,c,c-6))
    # paper label between uv .15...80
    top,bot=y(.775),y(.175); P=Image.merge('RGB',[noise(W,bot-top,6,a,b) for a,b in((168,196),(158,184),(126,150))]); st=noise(W,bot-top,90,140,255); P=ImageChops.multiply(P,Image.merge('RGB',[st,st.point(lambda v:int(v*.98)),st.point(lambda v:int(v*.94))]))
    m=Image.new('L',(W,bot-top),255); dm=ImageDraw.Draw(m)
    for x in range(0,W,7): e=random.choice((0,1,2,2,3,9)); dm.rectangle((x,0,x+7,e),fill=0); e=random.choice((0,1,2,3,3,10)); dm.rectangle((x,bot-top-e,x+7,bot-top),fill=0)
    g.paste(P,(0,top),m); d=ImageDraw.Draw(g,'RGBA')
    for _ in range(9): # grease stains
        x=random.randrange(W); yy=random.randrange(top,bot); r=random.randint(18,70); s=Image.new('RGBA',(r*4,r*4)); ImageDraw.Draw(s).ellipse((r,r,3*r,3*r*.9),fill=(70,42,16,random.randint(40,95))); g.paste(s.filter(ImageFilter.GaussianBlur(r*.25)),(x-2*r,yy-2*r),s.filter(ImageFilter.GaussianBlur(r*.25)))
    ink=Image.new('L',(W,H),0); di=ImageDraw.Draw(ink); h=(bot-top)*.60; w=min(h*.66,600/len(txt)*.8); adv=w*1.28
    for rep in (W*.25,W*.75):
        x=rep-adv*len(txt)/2
        for ch in txt:
            oy=top+(bot-top)*.2+random.uniform(-9,9); sl=random.uniform(-.08,.08); q=random.uniform(.92,1.08)
            for s in L[ch]:
                pts=[(x+a*w+sl*b*h+random.uniform(-2,2),oy+b*h*q+random.uniform(-2,2)) for a,b in smooth(s)]
                for i,p in enumerate(pts):
                    r=(9.5 if w>75 else 7.5)+2*math.sin(i*.6); di.ellipse((p[0]-r*.8,p[1]-r,p[0]+r*.8,p[1]+r),fill=235)
                di.line(pts,fill=235,width=17 if w>75 else 13)
            x+=adv
    ink=ImageChops.multiply(ink.filter(ImageFilter.GaussianBlur(1.6)),noise(W,H,5,205,255)); g.paste((24,20,20),(0,0,W,H),ink); g.save(path)
