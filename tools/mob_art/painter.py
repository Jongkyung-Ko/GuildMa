"""Pixel painter for field monsters: shapes, shading, fur and strokes at 6x, softened outlines."""
import numpy as np
from scipy import ndimage as nd
from PIL import Image,ImageDraw
W,H,S=112,100,6; w,h=W*S,H*S
INK=(30,18,16)
hx=lambda c:tuple(int(c.lstrip('#')[i:i+2],16) for i in(0,2,4))
R=lambda *c:np.array([hx(x) for x in c],float)          # 5 tones dark->light
L=np.array([-.42,-.72,.55]);L/=np.linalg.norm(L)
def curve(p,n=10,closed=True):
    p=np.array(p,float);N=len(p);o=[]
    for i in range(N if closed else N-1):
        a,b,c,d=(p[(i+k)%N] if closed else p[min(max(i+k,0),N-1)] for k in(-1,0,1,2))
        for t in np.linspace(0,1,n,endpoint=False): o.append(.5*((2*b)+(c-a)*t+(2*a-5*b+4*c-d)*t*t+(3*b-a-3*c+d)*t**3))
    if not closed:o.append(p[-1])
    return np.array(o)
class C:
    def __init__(s,seed=1): s.rgb=np.zeros((h,w,3)); s.a=np.zeros((h,w),bool); s.r=np.random.RandomState(seed); s.t=np.zeros((h,w))
    def m(s,pts,smooth=True):
        q=curve(pts) if smooth else np.array(pts,float); im=Image.new('1',(w,h)); ImageDraw.Draw(im).polygon([tuple(x*S) for x in q],fill=1); return np.array(im)
    def tube(s,pts,rs):
        q=curve(pts,12,False); r=np.interp(np.linspace(0,1,len(q)),np.linspace(0,1,len(rs)),rs); im=Image.new('1',(w,h)); d=ImageDraw.Draw(im)
        for (x,y),k in zip(q*S,r*S): d.ellipse([x-k,y-k,x+k,y+k],fill=1)
        for i in range(len(q)-1): d.line([tuple(q[i]*S),tuple(q[i+1]*S)],fill=1,width=max(1,int(2*min(r[i],r[i+1])*S)))
        return np.array(im)
    def fill(s,m,ramp,round=7,rough=.25,bias=0,line=.85,ink=INK,gain=1):
        d=nd.distance_transform_edt(m)/S; k=np.minimum(d/round,1); z=np.sqrt(np.clip(1-(1-k)**2,0,1))*round
        z=nd.gaussian_filter(z,S*.7); gy,gx=np.gradient(z*S); n=np.dstack([-gx,-gy,np.ones_like(z)*.75]); n/=np.linalg.norm(n,axis=2,keepdims=True)
        l=(n@L); nz=nd.gaussian_filter(s.r.rand(h,w),S*.75); nz=(nz-nz.mean())/nz.std()
        t=np.clip(.3+3.9*np.clip(l,0,1)*gain-.35+nz*rough+bias,0,4); s.t=np.where(m,t,s.t)
        i=np.floor(t).astype(int);f=t-i;f=np.clip((f-.38)/.24,0,1)[...,None]; c=ramp[i]*(1-f)+ramp[np.minimum(i+1,4)]*f
        s.rgb[m]=c[m]; s.a|=m
        if line: e=m&(d<line*.62); s.rgb[e]=(ramp[0]*.62+ramp[1]*.38)*.92 if ink is INK else ink
        return m
    def st(s,pts,col,wd=.7,clip=None,taper=True,smooth=True):
        q=(curve(pts,8,False) if smooth else np.array(pts,float))*S; im=Image.new('1',(w,h)); d=ImageDraw.Draw(im); n=len(q)
        for i,(x,y) in enumerate(q):
            k=wd*S*.5*(1 if not taper else max(.18,np.sin(np.pi*(.12+.88*i/max(1,n-1)))))
            d.ellipse([x-k,y-k,x+k,y+k],fill=1)
            if i<n-1: d.line([tuple(q[i]),tuple(q[i+1])],fill=1,width=max(1,int(2*k)))
        m=np.array(im); 
        if clip is not None:m&=clip
        s.rgb[m]=hx(col) if isinstance(col,str) else col; s.a|=m
    def fur(s,m,ramp,ang,n,ln=4,wd=.8,jit=18,amp=1.1,over=0):
        ys,xs=np.nonzero(m); t0=s.t.copy()
        for j in s.r.randint(0,len(xs),n):
            x,y=xs[j]/S,ys[j]/S; a=np.radians((ang(x,y) if callable(ang) else ang)+s.r.randn()*jit); k=ln*(.6+.8*s.r.rand())
            t=np.clip(t0[ys[j],xs[j]]+s.r.randn()*amp,0,4); i=int(t); c=ramp[i]+(ramp[min(4,i+1)]-ramp[i])*(t-i)
            e=(x+np.cos(a)*k,y+np.sin(a)*k); md=((x+e[0])/2+.25*np.sin(a)*k*.5,(y+e[1])/2+.4)
            s.st([(x,y),md,e],c,wd,None if over else m)
    def spikes(s,pts,ang,ln,wd,ramp,**k):
        for (x,y),a,l in zip(pts,ang,ln):
            r=np.radians(a);d=np.array([np.cos(r),np.sin(r)]);n=np.array([-d[1],d[0]]);p=np.array([x,y])
            s.fill(s.m([p+n*wd,p+d*l*.5+n*wd*.75+[0,.5],p+d*l,p+d*l*.45-n*wd*.55,p-n*wd],False),ramp,round=3,**k)
