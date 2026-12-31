"""Cut-out rig on top of the painter: each creature paints named layers, poses move them."""
from painter import *
import math
CW,CH,OX,OY,GY=152,120,20,17,93       # frame canvas, paint offset, ground line in paint space (110/120 = foot line used by the game)
class Rig(C):
    def __init__(s,seed=1): C.__init__(s,seed); s.L=[]; s.lay('base',(56,92))
    def lay(s,name,piv):
        s.rgb=np.zeros((h,w,3)); s.a=np.zeros((h,w),bool); s.t=np.zeros((h,w)); s.L.append([name,piv,s])
        s.L[-1]=[name,piv,s.rgb,s.a]
    def crouch(s,a,b,k):
        """Squeeze rows a..b by k and drop what is above, so beasts stalk low."""
        n=int((b-a)*k*S); src=np.r_[np.arange(0,a*S),np.linspace(a*S,b*S-1,n).astype(int),np.arange(b*S,h)]; p=h-len(src)
        for l in s.L:
            l[2]=np.concatenate([np.zeros((p,w,3)),l[2][src]]); l[3]=np.concatenate([np.zeros((p,w),bool),l[3][src]])
            y=l[1][1]; l[1]=(l[1][0],y+p/S if y<a else (b-(b-y)*k if y<b else y))
    def frame(s,pose,q=96):
        """pose: {layer:(rot,dx,dy)}, '*': (rot,dx,dy,sx,sy) for the whole body about its feet."""
        g=pose.get('*',(0,0,0,1,1)); base=np.zeros((CH*S,CW*S,3)); al=np.zeros((CH*S,CW*S),bool)
        def M(rot,px,py,dx,dy,sx=1,sy=1):
            r=math.radians(rot);c_,s_=math.cos(r),math.sin(r); A=np.array([[c_*sx,-s_*sy,0],[s_*sx,c_*sy,0],[0,0,1.]])
            return np.array([[1,0,px+dx],[0,1,py+dy],[0,0,1.]])@A@np.array([[1,0,-px],[0,1,-py],[0,0,1.]])
        G=M(g[0],56,GY-2,g[1],g[2],g[3],g[4])
        for n,pv,rgb,a in s.L:
            if not a.any(): continue
            p=pose.get(n,pose.get(n[0:-1] if n[-1:].isdigit() else n,(0,0,0))); m=np.array([[1,0,OX],[0,1,OY],[0,0,1.]])@G@M(p[0],pv[0],pv[1],p[1],p[2]); iv=np.linalg.inv(m)
            T=(iv[0,0],iv[0,1],iv[0,2]*S,iv[1,0],iv[1,1],iv[1,2]*S)
            im=Image.fromarray(np.dstack([np.clip(rgb,0,255).astype(np.uint8),a.astype(np.uint8)*255]),'RGBA').transform((CW*S,CH*S),Image.AFFINE,T,Image.NEAREST); o=np.array(im); k=o[...,3]>0; base[k]=o[k][:,:3]; al|=k
        ix=nd.distance_transform_edt(~al,return_distances=False,return_indices=True); ex=nd.binary_dilation(al)&~al; rgb=base; rgb[ex]=base[ix[0][ex],ix[1][ex]]*.8; A=(al|ex).astype(float)
        f=lambda x:x.reshape(CH,S,CW,S).mean((1,3)); av=f(A); c=np.dstack([f(rgb[...,i]*A) for i in range(3)])/np.maximum(av,1e-6)[...,None]; mk=av>=.45
        bl=np.dstack([nd.gaussian_filter(c[...,i]*mk,.8)/np.maximum(nd.gaussian_filter(mk.astype(float),.8),.01) for i in range(3)]); c=np.clip(c+(c-bl)*.4,0,255)
        im=Image.fromarray(c.astype(np.uint8)).quantize(q,Image.MEDIANCUT,dither=Image.Dither.NONE).convert('RGB'); o=np.dstack([np.array(im),(mk*255).astype(np.uint8)]); o[~mk]=0; return Image.fromarray(o,'RGBA')
ORDER=['idle_00','idle_01','walk_00','walk_01','walk_02','walk_03','attack_00','attack_01','attack_02','attack_03','hit_00','death_00']
def merge(*d):
    o={}
    for x in d:
        for k,v in x.items(): o[k]=tuple(a+b for a,b in zip(o[k],v)) if k in o and k!='*' else v
    return o
def biped(atk,walk=17,head=1,cape=1):
    """atk = (windup, strike) arm poses (rot,dx,dy). Strike lands on attack_01."""
    up=lambda d:{k:(0,0,d) for k in('body','armF','armB','head','cape','wpn','shield')}
    W=lambda s,d:merge(up(d),{'legF':(-walk*s,0,-abs(s)*.4),'legB':(walk*s,0,-abs(s)*.4),'armB':(9*s,0,0),'armF':(-4*s,0,0),'wpn':(-4*s,0,0),'cape':(4*cape+3*s,0,0),'shield':(0,0,.6*s),'head':(1.5,0,0)})
    a,b=atk; mid=tuple(x*.45 for x in b); A=lambda p:{'armF':p,'wpn':p}
    tor=lambda r,x:{'body':(r*.6,x,0),'head':(r,x+r*.12,0),'armF':(0,x,0),'wpn':(0,x,0),'armB':(r*.6,x,0),'cape':(-r,x*.6,0),'shield':(0,x,0)}
    return {'idle_00':{},'idle_01':merge(up(.9),{'cape':(2*cape,0,0),'head':(0,0,.4)}),'walk_00':W(1,.4),'walk_01':W(0,-1),'walk_02':W(-1,.4),'walk_03':W(0,-1),
     'attack_00':merge(tor(-8,-2),A(a),{'legF':(6,0,0),'legB':(-3,0,0)}),'attack_01':merge(tor(10,4),A(b),{'legF':(-16,3,0),'legB':(12,0,0),'*':(0,3,0,1,1)}),
     'attack_02':merge(tor(7,3),A(tuple(x*.85 for x in b)),{'legF':(-13,2,0),'legB':(9,0,0),'*':(0,2,0,1,1)}),'attack_03':merge(tor(2,1),A(mid),{'legF':(-5,0,0),'legB':(4,0,0)}),
     'hit_00':merge(tor(-14,-3),A((18,-1,-1)),{'legF':(-9,0,0),'legB':(3,0,0),'*':(-6,-3,0,1,1)}),'death_00':{'*':(-86,36,-17,.74,.92),'head':(-10,0,2),'armF':(28,0,0),'wpn':(14,0,0),'armB':(20,0,0),'legF':(-10,0,0),'legB':(7,0,0)}}
def floater(atk):
    up=lambda d,r=0:{'*':(r,0,d,1,1)}
    a,b=atk; A=lambda p,q=(0,0,0):{'armF':p,'wpn':p,'armB':(-p[0]*.6+q[0],0,0)}
    return {'idle_00':up(-3),'idle_01':merge(up(-5),{'cape':(3,0,0),'armF':(-4,0,0),'armB':(4,0,0),'orbs':(0,0,-2)}),
     'walk_00':merge(up(-4,4),{'cape':(6,0,0)}),'walk_01':merge(up(-5,5),{'cape':(9,0,0),'armF':(-4,0,0)}),'walk_02':merge(up(-6,5),{'cape':(11,0,0),'armF':(-6,0,0)}),'walk_03':merge(up(-5,4),{'cape':(8,0,0)}),
     'attack_00':merge(up(-6,-7),A(a),{'orbs':(0,-3,-5),'head':(-5,0,0)}),'attack_01':merge({'*':(9,5,-3,1,1)},A(b),{'orbs':(0,11,3),'head':(5,1,0),'cape':(10,0,0)}),'attack_02':merge({'*':(7,4,-3,1,1)},A(tuple(x*.8 for x in b)),{'orbs':(0,8,2),'cape':(8,0,0)}),'attack_03':merge(up(-3,2),A(tuple(x*.4 for x in b))),
     'hit_00':merge({'*':(-13,-5,-2,1,1)},A((22,0,0)),{'head':(-9,0,0),'orbs':(0,-2,-3)}),'death_00':{'*':(-84,34,-15,.7,.9),'armF':(35,0,0),'armB':(-20,0,0),'head':(-14,0,2),'orbs':(0,-22,30)}}
def beast(bite=(12,5,2),rear=6,walk=17):
    up=lambda d:{k:(0,0,d) for k in('body','head','tail','back')}
    W=lambda s,d:merge(up(d),{'fF':(-walk*s,0,-abs(s)*.4),'fB':(walk*s,0,0),'hF':(walk*s,0,0),'hB':(-walk*s,0,-abs(s)*.4),'tail':(6*s,0,0),'head':(2*s,0,.4)})
    return {'idle_00':{},'idle_01':merge(up(.9),{'tail':(-6,0,0),'head':(2,0,.5)}),'walk_00':W(1,.3),'walk_01':W(0,-1.2),'walk_02':W(-1,.3),'walk_03':W(0,-1.2),
     'attack_00':{'*':(0,-5,0,1,.95),'head':(-13,-2,1),'tail':(10,0,0),'fF':(9,0,0),'fB':(6,0,0),'hF':(-7,0,0),'hB':(-7,0,0)},
     'attack_01':{'*':(-rear*.5,8,-2,1.02,1),'head':bite,'tail':(-10,0,0),'fF':(-34,2,-1),'fB':(-22,1,0),'hF':(17,0,0),'hB':(11,0,0)},
     'attack_02':{'*':(0,7,0,1,.97),'head':tuple(x*.8 for x in bite),'tail':(-5,0,0),'fF':(-14,1,0),'fB':(-8,0,0),'hF':(12,0,0),'hB':(8,0,0)},'attack_03':{'*':(0,3,0,1,1),'head':(3,1,0),'fF':(-5,0,0),'hF':(4,0,0)},
     'hit_00':{'*':(-5,-6,0,.98,1),'head':(-20,-2,-1),'tail':(16,0,0),'fF':(-14,0,0),'fB':(-20,0,0),'hF':(4,0,0)},
     'death_00':{'*':(0,0,1,1.04,.6),'head':(24,2,9),'tail':(-24,0,4),'fF':(-66,3,-2),'fB':(-58,3,-2),'hF':(60,-2,-2),'hB':(48,-2,-2)}}
