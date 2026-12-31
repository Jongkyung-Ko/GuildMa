"""The other 28 elf and orc world field monsters and the pose table for all 36."""
import human_mobs, human_mobs_base
from elf_orc_base import *

# ---- variants: redraw a human-world beast with other materials, then add its own features ----
def variant(fn, glowc=None, firepal=None, **names):
    """Run a drawing with some shared ramps (and glow/fire colours) replaced."""
    mods=(human_mobs,human_mobs_base); sw=dict(names); g0,f0=human_mobs.glow,human_mobs.fire
    if glowc: sw['glow']=lambda c,x,y,r,col,hi='#ffffff': g0(c,x,y,r,glowc if isinstance(glowc,str) else glowc(col),hi)
    if firepal: sw['fire']=lambda c,x,y,H,w,lean=0,pal=None: f0(c,x,y,H,w,lean,firepal)
    old=[(m,k,getattr(m,k)) for m in mods for k in sw if hasattr(m,k)]
    for m,k,_ in old: setattr(m,k,sw[k])
    try: return fn()
    finally:
        for m,k,v in old: setattr(m,k,v)
def on(c,name): l=[l for l in c.L if l[0]==name][-1]; c.rgb,c.a=l[2],l[3]; c.t=np.zeros((h,w)); return c.a.copy()
def leafs(c,L,rm=LEAF,s=1):
    for x,y,a in L: c.spikes([(x,y)],[a],[8*s],2.8*s,rm,line=.5,bias=.3); r=math.radians(a); c.st([(x,y),(x+math.cos(r)*6*s,y+math.sin(r)*6*s)],rm[4],.5,smooth=False)
def gem(c,x,y,r,col,rot=0):
    a=np.array(hx(col),float); rp=np.array([a*.35,a*.7,a,a*.5+127,a*.1+229]); k=math.radians(rot); P=lambda u,v:(x+u*math.cos(k)-v*math.sin(k),y+u*math.sin(k)+v*math.cos(k)); m=c.fill(c.m([P(0,-r*1.7),P(r*.8,-r*.2),P(0,r*1.3),P(-r*.8,-r*.2)],False),rp,round=3,line=.5); c.st([P(-r*.1,-r*1.3),P(-r*.15,r*.8)],'#ffffff',.6,m,smooth=False)
def cracks(c,m,L,a='#e8501c',b='#ffd860'):
    for p in L: c.st(p,a,2,m,smooth=False,taper=False); c.st(p,b,.9,m,smooth=False)

def dewwolf():
    c=variant(wolf,FU=R('#23404a','#3f6e78','#6fa4aa','#a8d2d0','#e6f8f0'),MO=R('#2a5a78','#4a92b4','#80cce0','#c0f0f4','#ffffff'),PA=R('#4c6468','#7e9c9c','#b4d0ca','#dcf0e8','#ffffff'))
    on(c,'back'); 
    for x,y,k in((36,56,1.9),(44,55,2.2),(53,54,2),(61,52,2.2),(30,62,1.5)): glow(c,x,y,k,'#58c8ec')
    on(c,'head'); leafs(c,[(66,52,205),(64,57,190),(67,48,225)],R('#1c4038','#2f6a58','#4c9c80','#84ccac','#c8f4dc'),1.2); glow(c,82,47,2,'#58d0ff'); c.st([(76,58),(82,60)],'#e8ffff',1); c.st([(85,52.6),(85,55.6)],'#0a2a48',1.7,taper=False)
    on(c,'tail'); [glow(c,x,y,1.4,'#58c8ec') for x,y in((12,72),(20,70),(8,80))]; return c
def ashwolf():
    c=variant(wolf,FU=R('#17161a','#312f36','#56525a','#878088','#c2bab8'),MO=R('#121014','#221e24','#3a343c','#5a525a','#8c8286'),PA=R('#4a4648','#767074','#a29a9a','#ccc4be','#f0ece4'))
    m=on(c,'head'); c.fill(c.m([(60,60),(66,50),(71,48),(68,58),(72,72),(66,73)]),LE,round=3); 
    for x,y,a in((63,57,200),(61.6,63,180),(65,70,150),(67,52,225)): c.spikes([(x+1,y)],[a],[7],2.2,IR,line=.5,bias=1.4)
    c.fill(c.tube([(69,75),(69.1,75)],[3,3]),DGO,round=3); c.st([(83,44),(86,50),(84,58)],R('#a04038')[0],1.3); c.st([(88,46),(89,51)],'#c8645a',1); c.fill(c.m([(80,50.4),(88,53),(87,56),(81.4,55)],False),R('#7a0e0a','#e0301a','#ff6a2c','#ffb060','#ffffff'),line=0,bias=1); c.st([(85,52.4),(85,55)],'#1a0808',1.1,taper=False); c.st([(77.4,47.8),(83.4,49.8),(90,53)],INK,1.5)
    on(c,'back'); 
    for x,y in((34,58),(40,57)): c.st([(x,y),(x+5,y+7)],'#8a3a34',1.1)
    for x,y,k in((25,48,1),(48,44,1.1),(15,60,.9)): glow(c,x,y,k,'#e8641c')
    return c
def starliz():
    c=variant(lizard,LIZ=R('#12143a','#23286a','#3c469c','#6a7ccc','#b4c8f4'),firepal=('#2438a8','#3c80e8','#90d8ff','#ffffff'))
    m=on(c,'body')
    for x,y,k in((36,68,1.5),(46,62,1.8),(56,66,1.4),(64,58,1.7),(42,73,1.1),(60,72,1.1)): glow(c,x,y,k,'#ffd860'); 
    for x,y in((50,70),(38,62),(69,65)): c.st([(x-1.8,y),(x+1.8,y)],'#e8f0ff',.7,m,smooth=False); c.st([(x,y-1.8),(x,y+1.8)],'#e8f0ff',.7,m,smooth=False)
    on(c,'head'); gem(c,80,38,2.6,'#ffd050',20); return c
def lavaliz():
    c=variant(lizard,LIZ=R('#141012','#2c2224','#4c3c3c','#7a6460','#b49c90'))
    m=on(c,'body'); cracks(c,m,[[(30,66),(36,63),(40,68),(47,65),(52,70)],[(44,58),(50,62),(57,59),(62,64),(70,61)],[(36,75),(42,72),(47,76)],[(57,59),(60,54)],[(62,64),(63,72)]])
    for n,L in(('hF',[[(30,74),(27,79),(29,84)]]),('fF',[[(65,74),(63,80),(65,86)]]),('tail',[[(24,74),(18,75),(12,69)],[(10,62),(9,55)]]),('head',[[(74,58),(77,52),(82,54)],[(80,42),(87,39),(93,42)]])): m=on(c,n); cracks(c,m,L)
    on(c,'head'); c.spikes([(101,46)],[300],[9],2.4,BO,line=.6); c.spikes([(94,40)],[285],[7],2.2,BO,line=.6); return c
def emask(c,x,y,s=1,iris='#ffffff',b=0):
    P=lambda p:[(x+a*s,y+d*s) for a,d in p]; m=c.fill(c.m(P([(-8,-6),(-3,-12),(6,-12),(12,-6),(12,2),(8,9),(4,13),(-1,9),(-7,2)])),SIL,round=8*s,bias=b+.4)
    for p in([(-5,-2),(1,-.6),(1.6,2),(-3,1.6)],[(6,-.8),(11,-2.6),(10.4,1),(7,1.8)]): c.fill(c.m(P(p),False),BLACKK,line=0)
    glow(c,x-1*s,y+.6*s,1.5*s,'#c890ff'); glow(c,x+8.6*s,y-.2*s,1.4*s,'#c890ff'); c.st(P([(2,6.6),(5,6)]),INK,.8,m); c.st(P([(-3,3.6),(-2,8)]),'#8a68c8',1,m); c.st(P([(9,3),(8,7)]),'#8a68c8',.9,m); c.fill(c.m(P([(3,-10),(4.6,-7),(3.2,-4),(1.8,-7)]),False),NAV,round=1,line=0,bias=1.6)
def mistwraith():
    c=variant(wraith,glowc='#a878f0',TEAL=R('#2c2a4a','#50507c','#8486b0','#b8bcd8','#eef0fa'),BO=R('#4a4c68','#7c80a0','#b0b6cc','#dce0ec','#ffffff'),DGO=SIL,skull=emask)
    on(c,'head'); 
    for p in([(47,18),(38,11),(37,2)],[(39,11),(31,9)],[(63,14),(70,7),(70,-1)],[(70,7),(78,5)]): c.fill(c.tube(p,[2,1.5,.6][:len(p)]),SIL,round=2,line=.5)
    on(c,'body')
    for p in([(18,88),(30,84),(42,89),(54,86)],[(50,92),(64,87),(78,90)]): c.st(p,'#c8cce8',2.4); c.st(p,'#f0f2ff',1)
    return c
def tskull(c,x,y,s=1,iris='',b=0):
    m=skull(c,x,y,s,'#ff7a20',b)
    if s>.7:
        c.spikes([(x-.6*s,y+9*s)],[255],[8*s],2*s,BO,line=.5,bias=.6); c.spikes([(x+9*s,y+8.6*s)],[285],[7.4*s],1.9*s,BO,line=.5,bias=.6)
    return m
def smokewraith():
    c=variant(wraith,glowc='#f0681c',TEAL=R('#141114','#2a2528','#4a4244','#766a68','#aca098'),BO=R('#4a3a2e','#80684c','#b49a74','#dcc8a0','#fbf2dc'),skull=tskull)
    on(c,'head'); c.spikes([(42,28)],[215],[15],3.6,BRI,line=.7,bias=1); c.spikes([(66,20)],[318],[13],3.4,BRI,line=.7,bias=1)
    on(c,'body')
    for x,y,r in((20,84,4),(27,90,3.4),(72,86,3.6),(80,91,3),(62,92,3)): c.fill(c.tube([(x,y),(x+3,y-1)],[r,r*.8]),R('#1c181a','#332c2e','#54494a','#7c706e','#a89c96'),round=4,line=.4,rough=.5)
    for x,y in((26,80),(76,80),(48,88)): glow(c,x,y,1.3,'#f0681c')
    return c
def oldlurker():
    c=variant(lurker,glowc='#8ce038',PUR=R('#2a2016','#4a3a28','#74603f','#a08a60','#d0be92'),DPU=R('#1c1610','#342818','#54422a','#7c6644','#ae9870'))
    m=on(c,'body'); leafs(c,[(33,52,215),(40,48,235),(48,46,250),(56,45,265),(64,46,285),(44,50,205),(60,50,300)],LEAF,1.15)
    for x,y,k in((36,66,5),(54,60,5.4),(66,58,4)): q=c.fill(c.m([(x-k,y),(x-k*.3,y-2.4),(x+k*.7,y-1.6),(x+k,y+1),(x+k*.2,y+3),(x-k*.6,y+2.4)]),MO,round=3,line=.4); c.fur(q,MO,95,26,2.4,.7)
    on(c,'head'); 
    for p in([(74,38),(68,28),(70,18)],[(69,29),(61,25)],[(86,35),(86,25),(92,17)]): c.fill(c.tube(p,[2.4,1.8,.7][:len(p)]),BARK,round=3,line=.6)
    leafs(c,[(70,18,250),(70,18,310),(61,25,190),(92,17,260),(92,17,330),(68,29,230)],LEAF,.9); return c
def canyonlurker():
    c=variant(lurker,glowc='#f0a020',PUR=R('#3c1e14','#6c3a22','#a26038','#cc9058','#f2cc94'),DPU=R('#2a1210','#4a2018','#703426','#9c5438','#d08c60'))
    m=on(c,'body'); 
    for i,(x,y) in enumerate(((31,58),(39,53.6),(48,51),(57,50),(65,51.6))): q=c.fill(c.m([(x-6,y+4),(x-3,y-4),(x+3,y-5),(x+6,y+3),(x,y+6)],False),STO,round=4,rough=.5,line=.7); c.st([(x-3,y-2.6),(x+2.6,y-3.4)],STO[4],1,q)
    on(c,'head'); c.spikes([(80,38)],[232],[18],3.8,BO,line=.7); c.spikes([(93,39)],[300],[14],3.4,BO,line=.7,bias=-.3); c.st([(72,60),(78,66),(76,71)],BRED[2],1.6,on(c,'head')); return c
def ambergolem():
    c=variant(golem,glowc='#fff0a0',RUNE=('#b85c10','#fff4b8'),STO=R('#5a2408','#9c4c0c','#dc8a1c','#fcc044','#fff2b0'),DGO=R('#1c3a14','#2f5e22','#4c8a34','#7eb84c','#c0e07c'))
    def shine(L,m): [c.st(p,'#fff8d8',1.4,m,smooth=False) for p in L]
    m=on(c,'body'); shine([[(33,36),(40,31),(48,29)],[(35,41),(38,37)],[(24,35),(31,29)]],m)
    for x,y,k in((39,52,1),(67,58,.9)): # insects caught in the amber
        c.fill(c.tube([(x-2*k,y),(x+2.4*k,y-1*k)],[1.5*k,1.9*k]),BLACKK,line=0); [c.st([(x+d*k,y),(x+(d-1.4)*k,y+3.6*k)],'#3a1606',.7,m) for d in(-1.4,.4,2)]; [c.st([(x+d*k,y-.8),(x+(d+1)*k,y-4*k)],'#3a1606',.7,m) for d in(-1,1)]
    c.fill(c.m([(60,34),(66,30),(72,32),(67,37)]),LEAF,round=2,line=.3); c.st([(61,34),(71,32)],LEAF[4],.5)
    m=on(c,'armF'); shine([[(82,69),(88,65.4)],[(72,34),(79,31)],[(80,56),(86,53)]],m); c.fill(c.tube([(84,76),(87,75)],[1.4,1.6]),BLACKK,line=0); [c.st([(84+d,76),(83+d,79)],'#3a1606',.7,m) for d in(0,2)]
    m=on(c,'armB'); shine([[(18,64),(24,61)]],m); m=on(c,'legF'); shine([[(58,74),(64,73)]],m)
    m=on(c,'head'); shine([[(48,13),(55,11.4)]],m); leafs(c,[(48,11,240),(52,9.6,265),(57,9,290),(45,13,215)],LEAF,1.05); return c
def colossus():
    c=variant(golem,glowc='#ff5a1c',RUNE=('#a82c10','#ffa040'),STO=R('#1a181c','#36333a','#5c5860','#8c868c','#c8c0bc'),MO=BRI)
    m=on(c,'body'); k=robe(c,[(41,63),(66,62),(70,78),(63,76),(57,85),(50,77),(44,83),(38,76)],BRED,[[(46,66),(45,79)],[(54,66),(56,80)],[(61,65),(64,74)]]); gline(c,[(39,75),(44,81.6),(50,75.6),(57,83.6),(63,74.6),(69.4,76.6)],k,1,DGO,False); c.fill(c.tube([(39,62),(54,66),(69,61)],[2.8,3,2.8]),LE,round=3); skull(c,52,64,.62,'#ff7a20')
    for p in([(28,36),(42,46)],[(76,38),(64,46)]): c.st(p,INK,3,smooth=False,taper=False); c.st(p,IR[3],1.7,smooth=False,taper=False)
    on(c,'armF'); [c.spikes([(x,y)],[a],[l],3.2,BO,line=.6) for x,y,a,l in((74,31,285,12),(82,32,310,12))]; gline(c,[(77,60),(84,61.4),(91,59)],None,2,DGO); on(c,'body'); [c.spikes([(x,y)],[a],[l],3.2,BO,line=.6) for x,y,a,l in((26,30,235,12),(33,27,258,11))]
    m=on(c,'head'); c.fill(c.tube([(42,17),(32,13),(28,3)],[4,3.2,.9]),BO,round=4,line=.7); c.fill(c.tube([(68,14),(78,10),(80,1)],[3.8,3,.9]),BO,round=4,line=.7); c.spikes([(52,34)],[262],[11],2.6,BO,line=.6,bias=.4); c.spikes([(67,33)],[280],[10],2.5,BO,line=.6,bias=.4); c.st([(58,10),(59,17)],BRED[3],2.4,m); return c
def vineknight():
    c=variant(knight,glowc='#90f040',firepal=('#1c4a18','#2f7a24','#64b83c','#c8f080'),KCAPE=LEAF,BLADE=('#2c7a24','#c8ff80'),KN=R('#16281e','#2a4a34','#477456','#78a47c','#c4e0b4'),BO=BARK,ST=R('#2c3a2c','#566c54','#8ea888','#c8d8bc','#fafff0'))
    def vine(L,lv,m=None):
        for p in L: c.st(p,LEAF[0],2.4,m,taper=False); c.st(p,LEAF[2],1.5,m,taper=False); c.st([(x-.3,y-.4) for x,y in p],LEAF[4],.5,m)
        leafs(c,lv,LEAF,.75)
    on(c,'body'); vine([[(42,72),(48,64),(56,68),(64,60)],[(44,56),(52,60),(60,55)]],[(48,64,230),(56,68,60),(62,61,300),(52,60,90)]); on(c,'armF'); vine([[(75,62),(82,56),(76,48),(82,40),(77,32)]],[(82,56,10),(76,48,190),(82,40,350),(77,32,200)]); on(c,'legF'); vine([[(60,82),(66,79),(62,74)]],[(66,79,320)])
    on(c,'head'); vine([[(42,46),(46,40),(43,33),(48,26)]],[(43,33,190),(47,40,30)]); c.fill(c.tube([(60,24),(60.1,24)],[2.2,2.2]),GO,line=.4); [c.fill(c.tube([(60+math.cos(a)*3.3,24+math.sin(a)*3.3)]*2,[1.7,1.7]),R('#7a3a5a','#b05a88','#e48ab8','#fac0dc','#ffffff'),round=2,line=.35) for a in np.linspace(0,5.03,5)]; c.fill(c.tube([(60,24),(60.1,24)],[1.6,1.6]),GO,line=.3,bias=1)
    return c
def elfsentinel():
    c=variant(sentinel,glowc='#48b4f4',DRK=SIL,RED=NAV,BLACKK=NAV,LE=NAV)
    on(c,'head'); 
    for a,l,w_ in((200,23,3.6),(214,20,3.2),(228,16,2.8)): c.spikes([(44,33)],[a],[l],w_,WF,line=.6); r=math.radians(a); c.st([(43,32),(43+math.cos(r)*l*.75,32+math.sin(r)*l*.75)],NAV[4],.7,smooth=False)
    m=on(c,'shield'); leafs(c,[(31,60,235),(31,60,190),(47,59,305),(47,59,350),(33,79,130),(45,78,50)],GO,.6); on(c,'body'); crescent(c,56,64,7,GO,-90,.5); glow(c,56,63.4,3,'#48b4f4'); return c
def orcwyvern():
    c=variant(wyvern,glowc='#ffb030',WBELLY=R('#5a3c28','#946c48','#c8a274','#ecd0a0','#fff0d0'),BLU=R('#1a1614','#38302a','#645446','#94806a','#d0bc9c'),WMEM=R('#2a0c10','#541a1c','#88322a','#ba5a42','#e8a07a'))
    m=on(c,'body'); q=c.fill(c.m([(44,56),(56,50),(66,52),(64,64),(54,72),(45,70)]),BRED,round=6,line=.7); gline(c,[(45,57),(56,51.6),(64.4,53),(62.6,63),(54,70.4),(46,69)],q,1.1,DGO); skull(c,53,61,.55,'#ff8a20')
    on(c,'head'); c.st([(72,37),(80,40),(88,44)],LE[1],2.4,taper=False); c.st([(72,36.6),(80,39.6),(88,43.6)],DGO[3],1,taper=False); c.spikes([(101,34)],[292],[11],2.8,BO,line=.6); c.st([(84,24),(88,30),(87,36)],BRED[3],1.5); return c

# ---- elf people ----
def ehead(c,hair=HAIR,iris='#2c6cc8',skin=EL,long=1,front=1):
    if long: hairlock(c,[(44,30),(33,43),(31,60),(25,74)],[6,7,5.2,1],hair,160,108,-.3,8); hairlock(c,[(46,36),(39,49),(41,64)],[5,4.4,1],hair,80,98,0,7)
    hd=c.fill(c.m([(41,38),(43,28),(52,23),(63,25),(68.6,33),(68.4,42),(63,49.4),(55,51.8),(46,48)]),skin,round=12,bias=.15); ear(c,46,40,skin,20,196); eyes(c,57,37,1.13,iris); c.fill(c.m([(64.8,37),(69,35.4),(68.8,39.6),(65.6,39.8)],False),BO,line=0,bias=2); c.st([(67.1,37.2),(67.1,39.4)],iris,1.6,taper=False); c.st([(64.4,37),(66.8,35.2),(69.8,33.4)],INK,1.3); c.st([(59.4,46),(64.4,45.2)],INK,1); c.st([(63.8,41),(65,42)],skin[1],.8)
    if front: hairlock(c,[(47,29),(44.6,40),(47,52)],[3.8,3.3,.8],hair,54,95,.2)
    return hd
def hcap(c,ramp,pts=None):
    t=c.fill(c.m(pts or [(40,42),(39,28),(46,18),(57,15),(67,20),(71,30),(66,29),(60,25),(53,29),(48,31),(46,42)]),ramp,round=8,line=.7); c.fur(t,ramp,lambda x,y:115-(x-55)*2.6,150,7,.9,amp=1); return t
def torso(c,cl,rm=None,pts=None):
    m=c.fill(c.m(pts or [(43,54),(53,51),(63,53),(66,61),(62,73),(53,76),(44,73),(40,62)]),cl,round=8); fold(c,m,[[(46,58),(47,66),(45,73)],[(60,57),(60,66),(62,72)]],cl); return m
def skirt(c,rm,trim=None,tr=GO):
    k=robe(c,[(42,72),(64,71),(69,84),(62,81.6),(57,88),(51,82),(45,87),(38,83)],rm,[[(46,75),(44,84)],[(53,75),(52,81)],[(60,74),(62,81)]])
    if trim: gline(c,[(39,82),(45,85.8),(51,80.8),(57,86.8),(62,80.6),(68.4,83)],k,.8,tr,False)
def belt(c,rm=LE,b=GO): c.fill(c.tube([(42,71),(53,74),(64,70.6)],[2.1,2.3,2.1]),rm,round=2); c.fill(c.tube([(55,73.6),(55.2,73.6)],[2.8,2.8]),b,round=3)
def pauld(c,rm,tr=GO,b=0,p=None):
    q=armr(c,p or [(54,55),(60,49),(68,52),(71,59),(67,64),(59,63)],rm,GO,6,b); gline(c,[(56,61),(62,62.6),(69,60.6)],q,1,tr); return q
def armfw(c,rm,hnd,cuff=None,big=0):
    c.fill(c.tube([(62,58),(70,64),(76,63)],[4.7+big*2,3.8+big*1.6,3.1+big*1.3]),rm,round=4+big)
    if cuff is not None: c.fill(c.tube([(72.4,63.6),(76,63)],[3.9+big,3.8+big]),cuff,round=3)
    hand(c,79,62.6,hnd,2.9+big)
def dagger(c,x,y,a,rm,l=20,w_=2.6,g=DGO):
    r=math.radians(a); P=lambda u,v:(x+math.cos(r)*u-math.sin(r)*v,y+math.sin(r)*u+math.cos(r)*v); m=c.fill(c.m([P(2,-w_),P(l*.6,-w_*1.1),P(l,0),P(l*.6,w_*.8),P(2,w_)],False),rm,round=3,line=.7); c.st([P(3,-w_*.3),P(l*.9,-.2)],'#ffffff',.7,m,smooth=False); c.fill(c.tube([P(2,-w_*1.6),P(2,w_*1.6)],[1.2,1.2]),g,round=1,line=.5); c.fill(c.tube([P(0,0),P(-5,0)],[1.4,1.4]),LE,round=2,line=.5)
def bowset(c,bowr,glowr,armr_,cuff,hnd):
    """Bow, both string states and the nocked arrow, in the layers that bow() poses."""
    c.lay('strD',(62,58)); c.st([(83,28),(66,58),(82,88)],CLO[4],.6,smooth=False,taper=False); c.lay('strS',(62,58)); c.st([(83,28),(82,88)],CLO[4],.6,smooth=False,taper=False); c.lay('armB',(62,58)); c.fill(c.tube([(83,28),(91,37),(94,48),(94,58),(94,68),(90,79),(82,88)],[1,1.9,2.5,2.9,2.5,1.9,1]),bowr,round=3,bias=.4)
    for x,y,a in((90,37,320),(94,48,340),(94,68,20),(90,79,45)): gem(c,x+1.4,y,2.6,glowr,a+90)
    c.fill(c.tube([(62,58),(76,59),(88,58)],[4.4,3.5,2.9]),armr_,round=4); c.fill(c.tube([(82,58.6),(87,58)],[3.6,3.5]),cuff,round=3); hand(c,91,58,hnd,2.8)
    c.lay('arrow',(62,58)); c.st([(64,57.4),(103,57)],INK,1.9,smooth=False,taper=False); c.st([(64,57.4),(102,57)],SIL[3],1,smooth=False,taper=False); gem(c,104,57,3,glowr,90); c.fill(c.m([(66,55),(72,57),(66,60),(63,57)],False),NAV,round=1,line=.4)
    c.lay('armF',(56,57)); c.fill(c.tube([(50,57),(53,65),(63,59)],[4.8,4.2,3.1]),armr_,round=4); c.fill(c.tube([(57,63),(62,59.6)],[3.7,3.5]),cuff,round=3); hand(c,65,58,hnd,2.8)

def forestspirit():
    c=Rig(121); SKN=R('#3a5a2c','#5c8a3e','#8cb85c','#c0e08c','#f0fcc8'); PET=R('#7a2c58','#b04c80','#e484b0','#fac0d8','#ffffff'); g='#e8f060'
    c.lay('cape',(46,58)); 
    for p,b in(([(48,58),(34,46),(20,42),(12,48),(20,56),(34,62)],-.2),([(48,61),(34,64),(22,72),(20,82),(32,79),(44,68)],-.4)): m=c.fill(c.m(p),LEAF,round=5,bias=b,line=.6); q=p[2] if p[2][1]<60 else p[3]; c.st([p[0],((p[0][0]+q[0])/2,(p[0][1]+q[1])/2),q],LEAF[4],1,m); [c.st([(p[0][0]+(q[0]-p[0][0])*t,p[0][1]+(q[1]-p[0][1])*t),(p[0][0]+(q[0]-p[0][0])*t-5,p[0][1]+(q[1]-p[0][1])*t+d)],LEAF[0],.7,m) for t in(.35,.55,.75) for d in(-5,5)]
    c.lay('armB',(45,58)); c.fill(c.tube([(45,58),(37,64),(34,71)],[3.8,3,2.4]),SKN,round=4,bias=-.6); hand(c,33,74,SKN,2.5)
    legs(c,SKN,BARK,7,LEAF); c.lay('body',(53,74)); m=torso(c,SKN); 
    for i,(x,y,a) in enumerate(((44,58,100),(50,57,95),(56,57,85),(62,58,75),(43,66,110),(49,66,95),(55,67,88),(61,66,72))): c.spikes([(x,y)],[a],[12],3.8,LEAF,line=.5,bias=.1*(i%3)); r=math.radians(a); c.st([(x,y),(x+math.cos(r)*9,y+math.sin(r)*9)],LEAF[4],.5,smooth=False)
    leafs(c,[(44,74,125),(49,75,105),(54,76,90),(59,75,78),(64,73,60)],LEAF,1.5); c.st([(42,72),(53,75),(64,71)],BARK[1],2.6,taper=False); c.st([(42,71.7),(53,74.7),(64,70.7)],BARK[3],1.2,taper=False); [c.fill(c.tube([(x,y),(x+.1,y)],[1.7,1.7]),PET,round=2,line=.4) for x,y in((46,73.4),(60,73))]
    c.lay('armF',(63,57)); c.fill(c.tube([(80,66),(88,52),(99,40),(104,28)],[2.2,3.2,2.6,.6]),BARK,round=3,line=.7); [c.spikes([(x,y)],[a],[7],1.9,BARK,line=.5,bias=.6) for x,y,a in((86,56,190),(92,49,20),(96,43,215),(101,36,350))]; leafs(c,[(84,60,200),(90,51,240),(83,62,30)],LEAF,.8); armfw(c,SKN,SKN,BARK); leafs(c,[(58,56,210),(62,53,250),(67,54,300),(70,58,340),(63,57,90)],LEAF,1)
    c.lay('head',(54,52)); [c.fill(c.tube([(54+math.cos(a)*17,33+math.sin(a)*16),(54+math.cos(a)*21.5,33+math.sin(a)*20)],[6,4.4]),PET,round=5,line=.6,bias=-.3+.2*(i%2)) for i,a in enumerate(np.linspace(2.35,7.05,9))]
    hd=c.fill(c.m([(38,38),(41,26),(51,20),(63,22),(70,31),(70,42),(64,50),(54,52),(43,48)]),SKN,round=13); ear(c,44,41,SKN,18,192); eyes(c,56,37,1.2,'#c89018'); c.fill(c.m([(64.6,37),(69.4,35),(69.2,39.8),(65.6,40)],False),BO,line=0,bias=2); c.st([(67.4,37),(67.4,39.6)],'#c89018',1.7,taper=False); c.st([(64,37),(67,35),(70.6,32.8)],INK,1.4)
    c.fill(c.m([(56,45),(62,46),(67,44),(63,49),(58,48.6)]),BLACKK,line=.4); [c.fill(c.m([(x-1,y),(x+1,y),(x,y+2.2)],False),BO,line=0,bias=2) for x,y in((58.6,45.6),(64.4,45.2))]
    leafs(c,[(43,26,215),(48,22,240),(55,20,265),(62,22,295),(67,27,325),(52,24,95),(59,24,85)],LEAF,1.2); c.st([(48,40),(47,45)],LEAF[1],1.2,hd); c.st([(51,42),(50.4,46)],LEAF[1],1,hd)
    c.lay('orbs',(56,50)); [glow(c,x,y,k,g) for x,y,k in((22,30,1.6),(92,74,1.4),(14,62,1.1),(80,18,1.3))]; return c
def frostraider():
    c=Rig(123); ICE=R('#1c4868','#3c84ac','#7cc4e0','#c4f0fa','#ffffff'); FR=R('#24405a','#3f6c88','#6ea4bc','#aad6e0','#ecfcff'); 
    c.lay('cape',(46,56)); robe(c,[(52,51),(40,52),(29,64),(17,74),(25,77),(22,87),(33,83),(40,90),(49,74)],FR,[[(44,58),(32,72),(24,84)],[(48,62),(40,76),(36,86)]],bias=-.4); [c.spikes([(x,y)],[a],[7],2.2,ICE,line=.45) for x,y,a in((19,74,150),(23,85,130),(33,82,115),(40,88,95))]
    c.lay('armB',(45,57)); dagger(c,34,74,155,ICE,21,3,SIL); c.fill(c.tube([(45,57),(37,64),(35,71)],[4,3.4,2.7]),FR,round=4,bias=-.5); hand(c,34.4,74,EL,2.7)
    legs(c,NAV,BRI,9,SIL); q=on(c,'legF'); c.fur(c.m([(57,82),(68,82),(68,86),(57,86)],False),WF,95,40,4,.9,over=1)
    c.lay('body',(53,74)); torso(c,NAV); skirt(c,FR,1,SIL); c.st([(43,57),(53,66),(63,72)],INK,3,taper=False); c.st([(43,57),(53,66),(63,72)],SIL[2],1.8,taper=False); belt(c,LE,SIL); [c.spikes([(x,y)],[a],[6],2,ICE,line=.4) for x,y,a in((47,75,95),(59,75,85))]
    c.lay('armF',(63,57)); dagger(c,80,63,-38,ICE,27,3.6,SIL); armfw(c,FR,EL,BRI); q=c.fill(c.m([(54,54),(61,49),(69,53),(71,60),(64,64),(57,61)]),WF,round=6,line=.6); c.fur(q,WF,lambda x,y:80+(62-x)*3,110,6,1,over=1); [c.spikes([(x,y)],[a],[9],2.4,ICE,line=.5) for x,y,a in((62,51,265),(67,53,300))]
    c.lay('head',(53,52)); ehead(c,HAIR,'#28a0c8',long=0); m=c.fill(c.m([(41,41),(49,42.6),(58,42),(68.6,40.6),(68,46),(62,52),(54,55),(44,51)]),NAV,round=7,bias=.4); fold(c,m,[[(44,46),(54,48),(63,45)]],NAV)
    hc=c.fill(c.m([(37,50),(35,32),(42,19),(54,13),(66,17),(73,28),(71,31),(64,27),(55,26),(48,31),(45,40),(46,52),(41,54)]),FR,round=10); fold(c,hc,[[(53,14),(44,25),(41,46)],[(61,15),(52,19),(46,27)]],FR); c.fur(c.m([(44,46),(45,33),(52,25),(62,24),(72,29),(72,32),(63,28.6),(54,28.4),(49,33),(47.6,46)]),WF,100,120,4.6,.9,over=1); [c.spikes([(x,y)],[a],[l],2.8,ICE,line=.5) for x,y,a,l in((42,21,225,12),(48,16,245,14),(55,13.6,265,14),(62,16,290,12))]; return c
def crystalarcher():
    c=Rig(125); g='#40d0e8'; TL=R('#10343c','#1e5a62','#348c90','#68c0bc','#c0f0e4')
    c.lay('cape',(46,56)); robe(c,[(50,52),(39,54),(30,66),(20,82),(28,81),(27,91),(37,85),(44,91),(50,74)],TL,[[(44,58),(34,73),(27,86)],[(48,62),(40,76),(37,88)]],bias=-.5); c.fill(c.tube([(27,72),(39,47)],[4.4,4.6]),NAV,round=5); [c.st([(x-4.2,y-1.8),(x+4.2,y+1.8)],SIL[3],1) for x,y in((28.6,68.6),(35.6,54))]; [(c.st([(x,y),(x+3,y-9)],SIL[2],.8),gem(c,x+3.6,y-11,2.4,g,20)) for x,y in((36,46),(39.4,45),(43,46.6))]
    legs(c,CLO,TL,10,SIL); c.lay('body',(52,74)); torso(c,TL); skirt(c,SIL,1,GO); belt(c,NAV,SIL); gem(c,55,73.6,2.2,g); k=c.fill(c.m([(42,55),(52,52),(63,53),(67,59),(60,64),(52,62),(43,66),(39,61)]),SIL,round=5); gline(c,[(41,63),(52,60.4),(65,60)],k,1)
    bowset(c,SIL,g,TL,NAV,EL)
    c.lay('head',(53,52)); ehead(c,R('#5c3a18','#94682c','#cc9c48','#ecc878','#fff4c4'),'#1c9cb0'); hcap(c,R('#5c3a18','#94682c','#cc9c48','#ecc878','#fff4c4')); gline(c,[(41,31),(50,25),(60,23),(70,28)],None,1.5,SIL); [gem(c,x,y,r,g,a) for x,y,r,a in((46,22,3,-32),(53,17.4,4,-10),(61,17.6,3.6,14),(68,22,2.6,36))]; hairlock(c,[(47,33),(45,45),(48,56)],[3,2.8,.8],R('#5c3a18','#94682c','#cc9c48','#ecc878','#fff4c4'),46,92,.2)
    c.lay('orbs',(56,50)); [gem(c,x,y,r,g,a) for x,y,r,a in((20,40,2.2,20),(12,62,1.7,-15),(26,24,1.6,5))]; return c
def treepriest():
    c=Rig(127); WH=R('#4c5a40','#7e906a','#b8c8a0','#e4ecd0','#ffffff'); g='#a0f050'
    c.lay('cape',(48,56)); robe(c,[(50,51),(39,54),(30,68),(19,84),(28,83),(27,92),(37,88),(45,93),(50,76)],LEAF,[[(43,60),(32,77),(28,88)],[(47,64),(41,80)]],bias=-.5)
    c.lay('armB',(44,58)); c.fill(c.tube([(44,58),(35,62),(29,55)],[5.2,4.8,3.6]),WH,round=5,bias=-.6); robe(c,[(30,57),(39,59),(38,72),(32,76),(28,66)],WH,[[(34,62),(34,72)]],bias=-.6); hand(c,27,52,EL,2.7)
    c.lay('body',(53,76)); m=robe(c,[(44,54),(62,53),(67,65),(68,78),(74,91),(62,90),(52,92.4),(41,90.6),(34,92),(39,78),(40,65)],WH,[[(45,60),(43,75),(38,90)],[(62,60),(65,75),(69,90)]]); f=c.fill(c.m([(49,54),(58,54),(59,70),(62,89),(52,92),(46,89),(48,70)]),LEAF,round=6,line=.6); c.st([(54,60),(53.6,88)],BARK[3],1.6,f); [c.st([(54,y),(54+d*4.4,y-4.4)],BARK[3],1.1,f) for y in(68,75,82,88) for d in(-1,1)]; [c.fill(c.tube([(54+d*5,y-5),(54+d*5.1,y-5)],[1.5,1.5]),R('#4c8a34','#7eb84c','#a8e060','#e0f8a0','#ffffff'),line=.3,round=1) for y in(68,75,82,88) for d in(-1,1)]
    gline(c,[(35,90.6),(42,89),(52,90.8),(62,88.8),(73,89.8)],m,1.1); belt(c,BARK,GO); leafs(c,[(44,57,160),(47,55,130),(60,55,50),(63,57,20),(52,56,95)],LEAF,1)
    c.lay('wpn',(63,57)); c.fill(c.tube([(84,93),(82.4,76),(85,60),(83,44)],[1.7,2,1.9,2.4]),BARK,round=3); [c.fill(c.tube(p,[2.4,1.9,.7]),BARK,round=3,line=.6) for p in([(83,46),(74,38),(73,26)],[(83,46),(92,38),(95,27)],[(83,44),(84,32),(81,21)])]
    for x,y,r in((73,26,7),(95,26,7),(84,17,8.4),(78,21,5.4),(90,20,5.4)): q=c.fill(c.tube([(x,y),(x+.1,y)],[r,r*1.0]),LEAF,round=6,rough=.6,line=.6); c.fur(q,LEAF,lambda u,v:60+c.r.rand()*70,int(r*9),2.8,1.1,amp=1.3)
    glow(c,84,33,4,g); [glow(c,x,y,1.3,g) for x,y in((72,23),(95,24),(84,13),(88,20))]
    c.lay('armF',(63,57)); c.fill(c.tube([(62,57),(71,62),(78,60)],[5.4,5,4]),WH,round=5); robe(c,[(70,59),(80,55),(83,63),(79,77),(73,69)],WH,[[(76,62),(77,73)]]); gline(c,[(80.6,56),(82.4,63),(79,76)],None,1); hand(c,82.6,59,EL,2.8)
    c.lay('head',(53,53)); HB=R('#3c2416','#64401f','#94683a','#c49a60','#ecd0a0'); ehead(c,HB,'#3c9c30'); hcap(c,HB); c.fill(c.tube([(41,31),(50,24.4),(60,22.6),(70.6,28)],[1.9,2.1,2.1,1.8]),BARK,round=2,line=.6); leafs(c,[(42,29,210),(46,25,235),(51,23,250),(56,21.6,270),(61,21.6,285),(66,24,310),(70,27,335),(48,26,200),(63,24,340)],LEAF,1.3); [c.fill(c.tube([(x,y),(x+.1,y)],[1.9,1.9]),R('#8a6a10','#c8a020','#f4d850','#fff4a0','#ffffff'),round=2,line=.4) for x,y in((49,25.6),(57,22.4),(66,24.6))]; hairlock(c,[(47,33),(45,45),(48,58)],[3.2,3,.8],HB,46,92,.2); c.st([(53,42),(54.4,46)],LEAF[2],1.3)
    c.lay('orbs',(26,42)); glow(c,26,41,5,g); leafs(c,[(20,44,170),(32,37,330),(24,33,260)],LEAF,.7); return c
def dusksorc():
    c=Rig(129); DU=R('#2a1030','#5a1f50','#9c3c60','#e0745a','#ffc080'); VI=R('#1a1238','#32225c','#563c90','#8c6cc4','#d0b8f0'); g='#ff9a3c'
    c.lay('cape',(50,56)); robe(c,[(49,50),(38,55),(28,70),(15,79),(23,82),(18,91),(31,87),(37,94),(46,86),(55,94),(63,85),(73,88),(68,70),(62,52)],VI,[[(40,62),(30,78),(23,88)],[(46,64),(41,80),(37,91)],[(64,66),(68,80)]])
    c.lay('armB',(44,57)); c.fill(c.tube([(44,57),(34,58),(27,49)],[5.2,4.8,3.4]),DU,round=5,bias=-.3); robe(c,[(28,50),(38,55),(37,67),(31,73),(27,62)],DU,[[(32,57),(32,69)]],bias=-.4); hand(c,25.4,46,EL,2.7)
    c.lay('body',(53,74)); m=robe(c,[(43,53),(62,52),(67,64),(67,76),(71,88),(62,84),(56,93),(50,84),(41,90),(39,76),(39,63)],DU,[[(45,60),(44,74),(42,86)],[(51,62),(51,76)],[(61,60),(63,74),(67,84)]]); gline(c,[(41,88),(50,82.6),(56,91),(62,82.6),(70,86)],m,1,GO,False); c.fill(c.tube([(40,72),(54,76),(67,72)],[2.4,2.6,2.4]),VI,round=3); c.fill(c.tube([(55,75.6),(55.1,75.6)],[3.6,3.6]),GO,round=3); glow(c,55,75.6,2.2,g); k=c.fill(c.m([(41,57),(47,51),(60,51),(67,57),(62,62),(54,59),(45,62)]),VI,round=5); gline(c,[(45,61),(54,58),(62,61)],k,1)
    c.lay('armF',(63,57)); c.fill(c.tube([(62,57),(72,60),(80,50)],[5.4,5,3.5]),DU,round=5); robe(c,[(70,57),(82,48),(85,58),(80,72),(73,66)],DU,[[(77,58),(78,68)]]); gline(c,[(82,49),(84,58),(80,71)],None,1.1); hand(c,83,46.6,EL,2.8)
    c.lay('orbs',(56,30)); glow(c,90,31,7,g,'#fff6c0'); [c.st([(90+math.cos(a)*9,31+math.sin(a)*9),(90+math.cos(a)*13,31+math.sin(a)*13)],GO[3],1.6,smooth=False) for a in np.linspace(0,5.5,8)]; crescent(c,21,33,8,R('#4c4c90','#8088c8','#b8c4f0','#e4ecff','#ffffff'),0,.6); [glow(c,x,y,1.2,'#b090ff') for x,y in((14,50),(32,20),(78,14))]
    c.lay('head',(54,54)); PH=R('#241844','#42306c','#6c54a0','#a088cc','#dccff4'); ehead(c,PH,'#e07820'); hcap(c,PH)
    t=c.fill(c.m([(33,31),(43,24),(46,14),(42,5),(34,4),(45,1),(56,5),(62,14),(67,21),(79,24),(68,30),(54,28),(44,31)]),VI,round=8); fold(c,t,[[(48,8),(52,18),(50,26)],[(56,10),(60,20)]],VI); gline(c,[(43,27.6),(53,23.6),(68,23.6)],t,2.2); glow(c,59,23.4,2.2,g); c.st([(50,12),(50.2,12)],GO[4],1.6); c.st([(55,16),(55.2,16)],GO[4],1.4); hairlock(c,[(47,33),(45,45),(48,56)],[3,2.8,.8],PH,46,92,.2); return c
def shadehunter():
    c=Rig(131); g='#88b8ff'; SK2=R('#383058','#5c5084','#8878b0','#b8a8d8','#ece4ff'); MB=R('#33589c','#6c9cdc','#b4d8fc','#ecf8ff','#ffffff')
    def moonblade(cx,cy,r,rot): crescent(c,cx,cy,r,MB,rot,.6)
    c.lay('cape',(48,54)); robe(c,[(54,50),(42,49),(29,47),(15,52),(22,56),(9,65),(21,67),(14,77),(29,73),(39,73),(50,62)],DPU,[[(46,53),(32,54),(19,55)],[(46,58),(32,62),(18,68)],[(48,62),(36,67),(23,74)]],bias=.5); gline(c,[(15,52.6),(22,56.6),(10,65),(21,67.6),(15,76.6)],None,.8,SIL,False)
    c.lay('armB',(45,58)); moonblade(24,79,11,-50); c.fill(c.tube([(45,58),(37,66),(32,71)],[3.8,3.2,2.6]),DPU,round=4,bias=.2); hand(c,30.6,73,SK2,2.7)
    c.lay('legB',(47,74)); c.fill(c.tube([(47,73),(39,80),(36,90)],[5,3.8,2.6]),DPU,round=4,bias=-.3); c.fill(c.m([(33,87),(38,87),(43,93),(31,93)]),NAV,round=2); c.lay('legF',(57,74)); m=c.fill(c.tube([(57,73),(68,79),(65,90)],[5.6,4.2,2.7]),DPU,round=4,bias=.5); c.fill(c.m([(61.6,83),(68.4,83),(68.6,88),(74,92),(74,93),(61,93)]),NAV,round=2,bias=.4); c.st([(62,84.6),(68,84.6)],SIL[3],1)
    c.lay('body',(52,74)); m=torso(c,DPU); q=c.fill(c.m([(44,55),(53,52),(62,54),(63,63),(54,69),(44,64)]),NAV,round=6,bias=.2); gline(c,[(44.6,56),(53.4,62),(62,56)],q,1,SIL); crescent(c,53.4,64,3.4,SIL,-90,.4); skirt(c,DPU,1,SIL); belt(c,NAV,SIL)
    c.lay('armF',(62,57)); moonblade(88,56,14.5,205); armfw(c,DPU,SK2,NAV); pauld(c,NAV,SIL,.3); c.spikes([(66,53)],[312],[9],2.4,SIL,line=.5)
    c.lay('head',(53,53)); WH=R('#4c4c78','#8486b4','#c0c4e4','#ecf0ff','#ffffff'); ehead(c,WH,'#6ca4ff',SK2); hcap(c,WH,[(40,40),(38,29),(45,19),(56,16),(66,20),(71,29),(66,31),(61,26),(55,30),(49,30),(46,40)]); m=c.fill(c.m([(42,42),(50,43.4),(59,42.6),(68.6,41),(67.6,47),(62,52.4),(54,54.6),(45,51)]),DPU,round=7,bias=.6); fold(c,m,[[(45,47),(54,49),(63,46)]],DPU); hd=c.fill(c.m([(36,48),(33,32),(38,20),(48,12),(36,8),(52,8),(64,14),(71,24),(64,21),(55,21),(47,27),(44,37),(45,49),(40,53)]),DPU,round=9,bias=.6); fold(c,hd,[[(52,12),(42,24),(39,45)],[(58,14),(49,18),(44,26)]],DPU); gline(c,[(45,48),(44,37),(47,27.6),(55,21.6),(64,21.6),(70.4,24.4)],None,.9,SIL); glow(c,58,25,1.6,g)
    c.lay('orbs',(50,60)); [glow(c,x,y,k,g) for x,y,k in((12,42,1.3),(96,80,1.2),(100,36,1.2))]; return c
def griffin():
    c=Rig(133); FW=R('#4a4438','#867a62','#c4b490','#ece2c4','#ffffff'); GB=R('#3a2412','#6a4420','#a0723a','#d0a460','#f6dc9c'); BK=R('#6a4408','#a87414','#e0aa2c','#fcd85c','#fff8c4'); WG=R('#2a3a5c','#4a6490','#7c9cc4','#b8d4ec','#f4fcff')
    def wing(n,pv,b,ox=0):
        c.lay(n,pv); base=[(pv[0]+3,pv[1]+5),(pv[0]-8,pv[1]-14),(pv[0]-16,pv[1]-34)]
        for i in range(8): a=258-i*13; x,y=pv[0]-3-i*.5,pv[1]-13+i*2.3; l=37-abs(i-2)*2.6; c.spikes([(x-math.cos(math.radians(a))*2,y)],[a],[l],4.4,WG,line=.6,bias=b+.12*(i%2)); r=math.radians(a); c.st([(x,y),(x+math.cos(r)*l*.8,y+math.sin(r)*l*.8)],WG[0],.6,smooth=False)
        for a,l,dx in((300,15,2),(286,22,1),(272,30,-1)): x,y=pv[0]+dx,pv[1]-8; c.spikes([(x,y)],[a],[l],4.6,WG,line=.6,bias=b+.1); r=math.radians(a); c.st([(x,y),(x+math.cos(r)*l*.8,y+math.sin(r)*l*.8)],WG[0],.6,smooth=False)
        q=c.fill(c.m([(pv[0]+6,pv[1]+6),(pv[0]+3,pv[1]-10),(pv[0]-4,pv[1]-22),(pv[0]-12,pv[1]-18),(pv[0]-15,pv[1]-6),(pv[0]-10,pv[1]+4)]),FW,round=7,line=.6,bias=b); c.fur(q,FW,250,110,5,1.1,amp=1)
    wing('wB',(63,52),-.8)
    c.lay('tail',(28,66)); c.fill(c.tube([(30,66),(18,70),(9,62),(8,50)],[3.4,2.4,1.9,1.4]),GB,round=3); q=c.fill(c.tube([(8,52),(6,42)],[3.4,3.8]),BRI,round=4,line=.6); c.fur(q,BRI,260,50,6,.9,over=1)
    c.lay('hB',(38,70)); leg(c,[(37,68),(44,78),(39,84),(41,89)],[5.4,3.4,2.2,2.2],GB,-1); c.lay('fB',(66,68)); c.fill(c.tube([(66,68),(73,78),(74,89)],[4.4,2.6,1.9]),BK,round=3,bias=-1); [c.fill(c.m([(73+d,88),(76+d,88),(78+d,93)],False),BLK,round=1,line=.4) for d in(-2,1,4)]
    c.lay('body',(50,64)); b=c.fill(c.m([(24,66),(30,56),(44,54),(58,50),(70,48),(77,56),(75,68),(66,75),(50,74),(36,75),(27,73)]),GB,round=13,line=.7); c.fur(b,GB,lambda x,y:175-(y-62)*1.4,420,5,.9,amp=.9)
    c.lay('hF',(33,68)); leg(c,[(33,67),(27,78),(33,84),(30,89)],[8.4,4.6,2.5,2.4],GB); c.lay('fF',(66,68)); m=c.fill(c.tube([(66,64),(66,74),(65,80)],[7,5,3]),FW,round=5,line=.6); c.fur(m,FW,95,70,5,.9); c.fill(c.tube([(65,79),(66,89)],[2.5,2.2]),BK,round=3); [c.st([(63.6,y),(67.6,y+.4)],BK[0],.6) for y in(81.6,84,86.4)]; [c.fill(c.m([(64+d,88),(67.4+d,88),(70+d,93)],False),BLK,round=1,line=.4) for d in(-3,.6,4)]
    c.lay('head',(70,54)); r=c.fill(c.m([(58,54),(63,42),(74,38),(83,46),(84,60),(77,71),(68,70),(60,64)]),FW,round=10,line=.6); c.fur(r,FW,lambda x,y:112-(x-72)*2,250,6.5,1.2,amp=1.2); [c.spikes([(x,y)],[a],[9],3.4,FW,line=.45,bias=.2) for x,y,a in((63,62,130),(69,67,110),(76,68,88),(81,62,65))]
    for x,y,a,l in((72,30,208,16),(75,27,226,17),(79,25,246,14)): c.spikes([(x,y)],[a],[l],3.2,FW,line=.5); r=math.radians(a); c.st([(x+math.cos(r)*l*.55,y+math.sin(r)*l*.55),(x+math.cos(r)*l*.95,y+math.sin(r)*l*.95)],WG[1],1.6,smooth=False)
    hd=c.fill(c.m([(67,42),(68,31),(76,25),(87,26),(93,33),(93,43),(85,50),(74,50)]),FW,round=9,line=.7); c.fur(hd,FW,lambda x,y:170-(y-38)*2,150,4.4,.9,amp=.9)
    c.fill(c.m([(88,30),(97,31),(105,37),(105,48),(101,43),(95,42),(88,43)]),BK,round=5,line=.7); c.fill(c.m([(88,43),(95,42.6),(100,45),(97,49),(89,49)]),BK,round=3,line=.6,bias=-.7); c.st([(88,42.8),(96,42),(102,44)],INK,1); c.st([(96,35),(97.6,36)],INK,1.2); c.st([(91,32),(98,33.4),(103,38)],BK[4],1.1)
    c.fill(c.m([(78,34),(88,37.4),(86.4,41.4),(79.6,39.6)],False),R('#a83a10','#e87820','#ffc03a','#ffec9a','#ffffff'),line=0,bias=1.2); c.st([(84,36.4),(84,40.4)],'#1a0c0c',1.3,taper=False); c.st([(75,31),(82,33.4),(90,37.4)],INK,1.8)
    wing('wF',(54,54),.1); c.lay('orbs',(56,50))
    for L_ in([(100,56),(105,61),(101,63),(107,71)],[(16,80),(21,84),(17,87)]): c.st(L_,'#2c78c8',2,smooth=False,taper=False); c.st(L_,'#d0f4ff',1,smooth=False,taper=False)
    return c

# ---- orc people ----
def obody(c,rm=OG,pts=None):
    m=c.fill(c.m(pts or [(40,55),(52,51),(65,53),(70,63),(66,75),(54,78),(42,75),(37,64)]),rm,round=11); c.st([(53,55),(54,64),(53,73)],rm[1],1,m); c.st([(45,61),(51,63.4),(57,63)],rm[1],1,m); c.st([(47,57),(51,56)],rm[4],1.3,m); return m
def olegs(c,pt,bt,fur=None):
    c.lay('legB',(47,74)); c.fill(c.tube([(47,73),(42,80),(43,87)],[6,4.8,3.6]),pt,round=5,bias=-.7); c.fill(c.m([(38,84),(48,84),(50,93),(37,93)]),bt,round=3,bias=-.6); c.lay('legF',(59,74)); m=c.fill(c.tube([(59,73),(66,80),(64,87)],[6.8,5.4,4]),pt,round=5); fold(c,m,[[(61,75),(65,81)]],pt); q=c.fill(c.m([(58,82),(69,82),(70,88),(75,91),(75,93),(57,93)]),bt,round=3)
    if fur is not None: c.fur(c.m([(56,80),(71,80),(71,85),(56,85)],False),fur,95,60,4.6,1,over=1)
    else: [c.st([(58,y),(70,y+.4)],BO[2],1,q) for y in(84,87.4)]
def oarmB(c,rm=OG,cuff=None,p=((43,57),(35,63),(37,71))):
    c.fill(c.tube(list(p),[6,5,4.2]),rm,round=5,bias=-.6)
    if cuff is not None: a,b=p[1],p[2]; c.fill(c.tube([((a[0]+b[0])/2,(a[1]+b[1])/2),b],[5,4.7]),cuff,round=4,bias=-.4)
def oarmF(c,cuff=LE,rm=OG,hy=68): c.fill(c.tube([(65,57),(74,65),(80,hy-1)],[6.6,5.4,4.3]),rm,round=6); c.st([(68,58),(73,62)],rm[4],1.2); c.fill(c.tube([(76,65.6),(79.6,hy-1)],[5,4.7]),cuff,round=4); hand(c,83,hy,OG,4)
def furpad(c,rm=BRI,sp=1):
    q=c.fill(c.m([(57,54),(62,47),(70,48),(77,55),(76,62),(68,63),(60,61)]),rm,round=6,line=.6); c.fur(q,rm,lambda x,y:80+(66-x)*3,130,6.5,1,over=1)
    if sp: c.spikes([(68,51)],[300],[9],2.6,BO,line=.6); c.spikes([(74,54)],[330],[8],2.4,BO,line=.6)
def oskirt(c,rm,trim=None):
    k=robe(c,[(42,73),(66,72),(71,85),(64,83),(59,89),(53,84),(47,88),(38,84)],rm,[[(47,76),(45,85)],[(54,77),(54,82)],[(61,75),(62,82)]]); 
    if trim is not None: gline(c,[(39,83),(47,86.6),(53,82.6),(59,87.6),(64,81.6),(70.4,83.8)],k,.9,trim,False)
    c.fill(c.tube([(41,73),(54,76.6),(67,72)],[2.7,2.9,2.7]),LE,round=3)

def orcscout():
    c=Rig(141); WG_=R('#26241f','#4a463c','#78705e','#a89e86','#dcd4bc')
    c.lay('cape',(44,56)); q=c.fill(c.m([(50,52),(38,50),(28,60),(22,76),(29,78),(28,86),(37,82),(43,86),(50,72)]),WG_,round=8,bias=-.4); c.fur(q,WG_,105,260,7,1,amp=1.2)
    c.lay('armB',(43,57)); oarmB(c,OG,LE,((44,57),(36,62),(40,69))); c.fill(c.tube([(41,72),(33,75),(28,69)],[3.4,2.8,1]),BO,round=3); hand(c,42,71,OG,3.4)
    olegs(c,LE,BRI); c.lay('body',(53,75)); m=obody(c); v=c.fill(c.m([(41,56),(48,54),(52,66),(58,54),(66,56),(66,74),(54,77),(43,75)]),LE,round=6); fold(c,v,[[(45,60),(45,72)],[(62,60),(62,72)]],LE); [c.fill(c.tube([(x,y),(x+.1,y+2)],[1,.7]),BO,line=.4,round=1) for x,y in((46,59),(49,63),(53,66),(57,63),(60,59))]; oskirt(c,WG_); c.fill(c.m([(43,75),(50,76),(50,83),(43,82)]),LE,round=2,bias=.4)
    c.lay('armF',(65,56)); c.fill(c.tube([(76,88),(84,62),(92,36)],[1.6,1.7,1.6]),LE,round=2); a=c.fill(c.m([(87,33),(95,31),(103,22),(107,28),(109,37),(107,46),(101,52),(95,43),(86,41)],False),ST,round=5,rough=.5,bias=-.2); c.st([(103.4,24),(107.6,36),(102,50)],'#ffffff',1.3,a); c.fill(c.m([(87,34),(80,32),(77,37),(81,41),(86,41)],False),ST,round=3,bias=-.8); [c.st([(86.6+d,40+d*2.4),(93+d,42+d*2.4)],BO[2],1.3,smooth=False) for d in(-.6,.4)]; c.st([(84,60),(80,66)],BRED[3],1.4); oarmF(c); furpad(c,WG_,0)
    c.lay('head',(54,51)); ohead(c); oface(c,56,35,'#f0c020'); c.st([(49,41),(46,44)],WF[4],1.5); c.st([(52,43.6),(49,47)],WF[4],1.5)
    h_=c.fill(c.m([(35,46),(33,30),(39,18),(50,11),(62,12),(72,19),(80,25),(78,29),(70,29),(60,28),(50,28),(44,34),(43,46)]),WG_,round=9); c.fur(h_,WG_,lambda x,y:190-(y-20)*3,260,6,1,amp=1.1)
    for p,b in(([(56,14),(60,2),(66,14)],-.4),([(43,19),(42,4),(54,13)],0)): c.fill(c.m(p,False),WG_,round=3,line=.6,bias=b); q=np.array(p,float); c.fill(c.m(q.mean(0)+(q-q.mean(0))*.5,False),PINK,line=0,bias=b-.6)
    c.fill(c.tube([(79,25),(80,26)],[1.8,1.7]),BLK,round=1,line=.4); c.fill(c.m([(62,18),(69,20.6),(67,23.6),(62.4,22)],False),BLACKK,line=0); c.st([(65,20),(66.4,21)],GO[3],1.2); [c.fill(c.m([(x-1.2,28),(x+1.2,28),(x,32)],False),BO,line=.35,bias=.8) for x in(60,64.6,69,73.4,77)]; return c
def maceorc():
    c=Rig(143); 
    c.lay('armB',(38,55)); oarmB(c,OG,IR,((41,56),(32,63),(33,72))); hand(c,33.6,76,OG,4)
    olegs(c,IR,IR); q=c.fill(c.tube([(66,79),(66.2,79)],[4.6,4.6]),IR,round=4,bias=.5); c.spikes([(69,78)],[340],[7],2.2,BO,line=.5)
    c.lay('body',(53,75)); obody(c,OG,[(37,55),(52,50),(67,53),(73,64),(69,76),(54,80),(40,76),(34,64)]); k=plate(c,[(40,56),(52,53),(64,55),(67,64),(60,71),(48,71),(40,65)],8); [c.fill(c.tube([(x,y),(x+.1,y)],[1.3,1.3]),DGO,round=1,line=.4) for x,y in((44,59),(62,59),(46,67),(60,67))]; skull(c,51,63,.52,'#ff7a20'); oskirt(c,BRI); c.fill(c.tube([(54,76.6),(54.2,76.6)],[4,4]),DGO,round=3)
    c.lay('armF',(66,56)); c.fill(c.tube([(80,82),(85,62),(90,44)],[2.2,2.3,2.4]),LE,round=3); [c.st([(82+d*.28,70-d),(87+d*.28,71.4-d)],BO[2],1.4,smooth=False) for d in(-8,-5,14,17)]
    for a in np.arange(0,360,40): r=math.radians(a+12); c.spikes([(92+math.cos(r)*8.6,32+math.sin(r)*8.6)],[a+12],[9],3,ST,line=.55,bias=-.2)
    b=c.fill(c.tube([(92,32),(92.2,32)],[11.4,11.4]),IR,round=10,rough=.4); c.st([(85,26),(89,22.6),(94,22)],IR[4],1.8,b); [c.spikes([(x,y)],[a],[6],2.2,ST,line=.5) for x,y,a in((90,34,120),(96,30,330),(88,27,215))]; c.st([(97,37),(94,41)],BRED[2],2,b)
    c.fill(c.tube([(66,57),(76,65),(81,67)],[7.4,6.2,4.8]),OG,round=6); c.st([(69,58),(75,63)],OG[4],1.3); c.fill(c.tube([(77,65.4),(80.4,67)],[5.6,5.2]),IR,round=4); hand(c,84,68,OG,4.4); q=plate(c,[(58,54),(62,45),(72,44),(80,50),(80,58),(72,62),(62,61)],7); gline(c,[(61,59),(71,60),(79,56)],q,1.2,DGO); [c.spikes([(x,y)],[a],[l],3,BO,line=.6) for x,y,a,l in((67,47,275,12),(75,49,315,12))]
    c.lay('head',(54,51)); hd=ohead(c); oface(c,56,35,'#ff6a1e',tusk=1.35); h_=plate(c,[(38,33),(38,21),(47,13),(59,12),(68,18),(72,28),(66,29),(56,27),(47,29),(42,35)],8); gline(c,[(40,33.6),(47,27.6),(56,25.6),(71,27.6)],h_,1.7,DGO); [c.spikes([(x,y)],[a],[l],3.2,BO,line=.6) for x,y,a,l in((46,16,245,12),(54,13,268,14),(62,14,292,12))]; c.st([(44,20),(49,16.4)],IR[4],1.6,h_); c.st([(50,42),(47,47)],OG[0],1.4,hd); c.st([(47,41.6),(51,46)],BRED[2],1.4,hd); return c
def javelin():
    c=Rig(145)
    c.lay('cape',(42,56)); c.fill(c.tube([(26,76),(40,48)],[6,6.4]),LE,round=6); [c.st([(x-6,y-2.4),(x+6,y+2.4)],BO[2],1.3) for x,y in((28.6,71),(36.4,56))]; [(c.fill(c.tube([(x,y),(x+7,y-20)],[1.4,1.2]),BO,round=2,line=.5),c.fill(c.m([(x+4.6,y-19),(x+9.6,y-29),(x+10.4,y-18)],False),BO,round=2,line=.6,bias=.4)) for x,y in((34,50),(39,47),(43.6,49))]
    c.lay('armB',(43,57)); oarmB(c,OG,LE); hand(c,38,74,OG,3.7)
    olegs(c,BRI,LE); c.lay('body',(53,75)); m=obody(c); c.st([(64,55),(54,66),(43,73)],INK,3.4,m,taper=False); c.st([(64,55),(54,66),(43,73)],LE[2],2.2,m,taper=False); [c.fill(c.m([(x-1.6,57),(x+1.6,57),(x,57+l)],False),BO,round=1,line=.45) for x,l in((45,6),(48.6,8),(52.4,9),(56.2,8),(60,6))]; c.st([(43,56.6),(52,58),(62,56)],LE[1],1.4); oskirt(c,BRED); skull(c,53,77,.42,'#1a0c0c')
    c.lay('arrow',(65,56)); c.fill(c.tube([(50,60),(76,56),(98,52.6)],[1.7,1.9,1.8]),BO,round=2,line=.6); [c.fill(c.tube([(x,y),(x+.1,y)],[2.5,2.5]),BO,round=2,line=.5) for x,y in((58,59),(88,54.4))]; c.fill(c.m([(97,48),(112-1,50.6),(98,57.4),(101,52.6)],False),BO,round=3,bias=.6,line=.7); c.spikes([(97,51)],[200],[8],2,BO,line=.5); c.st([(90,56),(88,64),(91,69)],BRED[3],1.8); c.st([(87,56),(84,63)],BRED[2],1.5)
    c.lay('armF',(65,56)); furpad(c,BRI); c.fill(c.tube([(70,60),(77,68),(83,62)],[5.6,5,4.3]),OG,round=6); c.st([(71,60),(76,64.4)],OG[4],1.2); c.fill(c.tube([(79.6,65.6),(82.6,62.6)],[4.9,4.7]),LE,round=4); hand(c,84.4,57,OG,4)
    c.lay('head',(54,51)); hairlock(c,[(46,18),(36,24),(31,38),(27,50)],[5.4,5.6,4.4,1],BRI,130,108,0,8); ohead(c); oface(c,56,35,'#f0a020'); h_=hcap(c,BRI,[(40,36),(39,25),(46,16),(57,14),(67,19),(70,27),(62,24),(54,25),(47,28),(43,37)]); c.st([(41,31),(50,24.6),(60,23),(69.6,26.6)],INK,3.2,taper=False); c.st([(41,31),(50,24.6),(60,23),(69.6,26.6)],BRED[3],2,taper=False); [c.fill(c.tube([(x,y),(x+math.cos(math.radians(a))*13,y+math.sin(math.radians(a))*13)],[1.7,.6]),BO,round=2,line=.5) for x,y,a in((46,25,222),(50,22,240),(55,20.4,258))]; c.st([(48,40),(53,41)],BRED[2],1.6); c.st([(48,43),(53,44)],BRED[2],1.6); c.st([(66,41),(69,40)],BRED[2],1.4)
    c.L.sort(key=lambda l:l[0] in('arrow','armF')); return c
def orcshaman():
    c=Rig(147); RB=R('#2a1410','#54281c','#8a482c','#bc7844','#e8b878')
    c.lay('cape',(46,56)); q=c.fill(c.m([(50,52),(38,52),(28,64),(21,82),(29,82),(28,91),(38,86),(45,92),(50,74)]),BRI,round=8,bias=.1); c.fur(q,BRI,105,240,7,1,amp=1.1)
    c.lay('armB',(43,58)); c.fill(c.tube([(43,58),(33,62),(29,70)],[5.8,5,4.2]),OG,round=5,bias=-.5); d=c.fill(c.tube([(27,76),(27.2,76)],[10.6,10.6]),LE,round=4); s=c.fill(c.tube([(27,76),(27.2,76)],[8.4,8.4]),CLO,round=9,line=.5); c.st([(22,72),(27,79),(32,72)],BRED[2],1.7,s,smooth=False); c.st([(23,80),(31,80)],BRED[2],1.5,s,smooth=False); [c.spikes([(27+math.cos(a)*10,76+math.sin(a)*10)],[math.degrees(a)],[5],1.6,BO,line=.4) for a in(1.2,2,2.8,3.6)]; hand(c,30,68,OG,3.4)
    c.lay('legB',(47,82)); c.fill(c.m([(41,84),(51,84),(52,93),(39,93)]),OG,round=3,bias=-.7); c.lay('legF',(60,82)); c.fill(c.m([(55,84),(66,84),(70,91),(70,93),(55,93)]),OG,round=3)
    c.lay('body',(53,76)); obody(c); m=robe(c,[(41,68),(66,67),(70,80),(74,90),(64,88),(54,91),(43,88),(35,90),(39,78)],RB,[[(46,72),(43,86)],[(54,74),(54,88)],[(62,71),(66,85)]]); gline(c,[(36,88.4),(43,86.4),(54,89.4),(64,86.4),(73,88.4)],m,1.1,R('#54200c','#a03c14','#e87420','#ffb040','#ffe890')); [fire(c,x,86,7,2.2) for x in(47,60)]; c.fill(c.tube([(40,70),(54,73.6),(67,69)],[2.4,2.6,2.4]),LE,round=2); skull(c,53,74,.42,'#ff8a20'); [c.fill(c.m([(x-1.6,57+y),(x+1.6,57+y),(x,64+y)],False),BO,round=1,line=.45) for x,y in((44,0),(48,2),(52,3.4),(56,3.4),(60,2),(64,0))]; c.st([(42,56.6),(53,60.4),(65,56.4)],LE[1],1.4)
    c.lay('wpn',(65,57)); c.fill(c.tube([(84,93),(83,66),(85,40)],[1.9,2,2.3]),LE,round=2); fire(c,86,24,20,7.4,-2); q=c.fill(c.m([(75,30),(76,21),(86,17),(96,21),(97,30),(93,42),(86,47),(79,42)]),R('#3a1c10','#6c381c','#a8602c','#d89448','#f8d088'),round=6); [c.fill(c.m(p,False),BLACKK,line=0) for p in([(78,28),(84,30),(83,34),(79,33)],[(88,30),(94,28),(93,33),(89,34)],[(81,37),(91,37),(89,42),(83,42)])]; glow(c,81.4,31,1.5,'#ffb020'); glow(c,91,31,1.5,'#ffb020'); [c.fill(c.m([(x-1.1,37),(x+1.1,37),(x,40)],False),BO,line=0,bias=2) for x in(83.4,86,88.6)]; c.st([(80,24),(86,21.6),(92,24)],BRED[2],1.6,q); [c.spikes([(x,y)],[a],[8],2.2,BRED,line=.5) for x,y,a in((78,20,230),(94,20,310),(86,16.6,270))]
    c.lay('armF',(65,57)); oarmF(c,LE,OG,66); furpad(c,BRI,0)
    c.lay('head',(54,51)); ohead(c); oface(c,56,35,'#ffb020'); c.st([(47,41),(50,46)],'#e87420',1.6); c.st([(51,41),(53.4,45.4)],'#e87420',1.4); c.st([(68.4,40),(68,44)],'#e87420',1.2); h_=hcap(c,BRI,[(40,38),(38,26),(45,17),(57,14),(68,19),(71,28),(63,25),(54,26),(47,29),(44,38)]); 
    for i,(x,y,a) in enumerate(((41,24,205),(44,20,222),(49,16.6,240),(55,15,258),(61,15.6,278),(66,18.6,298),(70,23,318))): c.spikes([(x,y)],[a],[15-abs(i-3)],3,BRED if i%2 else R('#54200c','#a03c14','#e87420','#ffb040','#ffe890'),line=.5,bias=.2)
    c.st([(40,31),(49,25),(60,23),(70.6,27.6)],INK,3.4,taper=False); c.st([(40,31),(49,25),(60,23),(70.6,27.6)],BO[2],2.2,taper=False); skull(c,58,24,.36,'#ff8a20'); return c
def bloodknight():
    c=Rig(149); BP=R('#22080c','#4c1014','#841e1c','#bc4030','#f09070'); g='#ff3020'
    c.lay('cape',(46,54)); robe(c,[(52,50),(38,51),(29,64),(19,83),(27,82),(26,92),(35,86),(42,93),(49,84),(54,68)],BLK,[[(44,58),(33,74),(27,86)],[(48,62),(41,78),(40,90)]],bias=.2)
    c.lay('armB',(43,57)); c.fill(c.tube([(43,58),(47,69),(60,73)],[5.4,4.8,4.2]),BP,round=4,bias=-.6)
    olegs(c,IR,BP); c.fill(c.tube([(66,79),(66.2,79)],[4.6,4.6]),BP,round=4,bias=.4); c.spikes([(69,78)],[335],[7],2.2,BO,line=.5)
    c.lay('body',(53,75)); obody(c); m=armr(c,[(39,55),(52,50),(66,53),(70,62),(66,73),(53,77),(41,73),(37,63)],BP,DGO,10); gline(c,[(41,58),(48,64),(54,66),(60,64),(68,58)],m,1.2,DGO); c.st([(54,67),(54,76)],BP[0],1.1,m); [c.st([(x,y),(x-2,y+5)],BP[0],1,m) for x,y in((46,67),(62,67))]; glow(c,54,62.6,2.4,g); oskirt(c,BLK,DGO); c.fill(c.tube([(54,76.6),(54.2,76.6)],[3.6,3.6]),DGO,round=3)
    c.lay('armF',(65,57)); b=c.fill(c.m([(75,66),(72,52),(76,47),(71.6,38),(76,33),(73,22),(80,7),(88,21),(85,31),(89.6,37),(85,45),(88.6,51),(84,66)],False),ST,round=5,bias=-.7); c.st([(80,17),(80,62)],BP[1],3,b,smooth=False,taper=False); c.st([(80,17),(80,62)],g,1.2,b,smooth=False,taper=False); c.st([(80.6,10),(86,21),(83.6,31),(87.6,37)],'#ffffff',.8,b,smooth=False); gline(c,[(68,64),(74,68),(86,68),(92,64)],None,2.8,DGO); skull(c,79,68,.44,g); c.fill(c.tube([(80,71),(80,85)],[2,2]),LE,round=2); c.fill(c.tube([(80,86.4),(80.1,86.4)],[2.8,2.8]),DGO,round=2)
    c.fill(c.tube([(65,58),(72,68),(77,74)],[6,5.2,4.4]),BP,round=5); hand(c,80,75,IR,4); hand(c,80,80.6,IR,3.8); q=armr(c,[(56,56),(60,47),(70,45),(78,51),(78,60),(70,64),(60,63)],BP,DGO,8); gline(c,[(59,61),(69,62.4),(77,58.6)],q,1.3,DGO); [c.spikes([(x,y)],[a],[l],3,BO,line=.6) for x,y,a,l in((66,48,282,13),(74,50,318,12))]
    c.lay('head',(54,51)); ohead(c); oface(c,56,35.6,'#ff3a1e',tusk=1.3); h_=armr(c,[(38,46),(35,30),(41,18),(52,12),(64,15),(72,25),(72,31),(64,31),(60,36),(56,30),(48,31),(46,40),(47,49)],BP,DGO,10); gline(c,[(47,47),(46,39),(48.6,31.6),(56,30),(60,35),(64,31),(71.4,31)],h_,1.2,DGO); c.fill(c.tube([(41,24),(31,19),(27,8)],[4.2,3.4,.9]),BO,round=4,line=.7); c.fill(c.tube([(68,20),(78,16),(81,5)],[4,3.2,.9]),BO,round=4,line=.7); c.st([(54,13),(58,21),(60,30)],DGO[3],1.7,h_); c.st([(43,23),(48,17.6)],BP[4],1.5,h_); q=c.fill(c.m([(54,14),(48,5),(36,2),(26,6),(34,8),(28,14),(40,13),(46,18)]),BRED,round=4,bias=.2); c.fur(q,BRED,190,70,6,1); return c
def chaosorc():
    c=Rig(151); g='#c040ff'; CH_=R('#1c0c2c','#3a1a54','#643088','#9858bc','#d8a4ec')
    c.lay('cape',(50,56)); robe(c,[(49,50),(37,55),(27,70),(14,80),(23,82),(18,91),(31,87),(37,94),(46,86),(55,94),(63,85),(74,88),(69,70),(63,52)],BLK,[[(40,62),(30,78),(23,88)],[(46,64),(41,80),(37,91)],[(65,66),(69,80)]],bias=.3)
    c.lay('armB',(43,57)); c.fill(c.tube([(43,57),(33,58),(26,49)],[5.8,5,4]),OG,round=5,bias=-.4); c.fill(c.tube([(30,54),(26.4,49.6)],[4.8,4.6]),BO,round=3,bias=-.3); hand(c,24,45.6,OG,3.4); fire(c,23,42,14,4.4,1,('#3c1070','#8030d0','#c878ff','#ffe8ff'))
    c.lay('body',(53,74)); obody(c); m=robe(c,[(41,66),(66,65),(69,77),(73,88),(63,84),(57,93),(50,84),(41,90),(37,77)],CH_,[[(46,70),(43,85)],[(54,72),(56,88)],[(62,70),(66,83)]]); gline(c,[(41,88),(50,82.6),(57,91),(63,82.6),(72,86)],m,1,BO,False); [c.st(p,g,1.5,smooth=False) for p in([(47,59),(51,62),(48,65)],[(58,58),(60,62),(57,65)],[(52.6,56),(53.4,60)])]; c.fill(c.tube([(40,69),(54,72.6),(67,68)],[2.4,2.6,2.4]),LE,round=2); [skull(c,x,y,.38,g) for x,y in((44,72),(53,74),(62,71.6))]
    c.lay('armF',(65,57)); c.fill(c.tube([(65,57),(75,61),(82,51)],[6.4,5.4,4.2]),OG,round=6); c.st([(68,57),(73,59)],OG[4],1.2); c.fill(c.tube([(78,57),(81.4,52)],[5,4.8]),BO,round=4); hand(c,84.4,47,OG,3.6); q=c.fill(c.m([(56,55),(61,48),(70,48),(77,55),(74,62),(66,63),(59,61)]),CH_,round=6); [c.spikes([(x,y)],[a],[9],2.6,BO,line=.55) for x,y,a in((65,50,270),(72,52,315))]
    c.lay('orbs',(56,30)); skull(c,90,31,.86,g); fire(c,92,22,13,6,-2,('#3c1070','#8030d0','#c878ff','#ffe8ff')); skull(c,16,28,.62,g); skull(c,74,12,.5,g); [glow(c,x,y,1.3,g) for x,y in((30,18),(100,50),(10,46))]
    c.lay('head',(54,53)); hairlock(c,[(46,20),(35,30),(31,46),(25,60)],[6,6.4,5,1],R('#3c3440','#6a6070','#9c94a4','#ccc6d0','#f8f4fa'),150,106,-.2,9); hd=ohead(c); oface(c,56,35,g,tusk=1.15); c.st([(60,25),(60.6,31)],g,1.7,hd); c.st([(57,27),(64,27)],g,1.2,hd); [c.st(p,g,1.5,hd) for p in([(47,40),(50,43),(47,46)],[(51,41),(53.6,44)])]
    hcap(c,R('#3c3440','#6a6070','#9c94a4','#ccc6d0','#f8f4fa'),[(40,38),(38,26),(45,17),(57,14),(68,19),(71,27),(63,23),(54,24),(47,28),(44,38)]); c.fill(c.tube([(45,20),(35,14),(33,3),(40,-2+4)],[4.2,3.4,2.2,.8]),CH_,round=4,line=.7,bias=.4); c.fill(c.tube([(66,18),(75,12),(75,3),(69,1)],[4,3.2,2.1,.8]),CH_,round=4,line=.7,bias=.4); c.st([(41,31),(50,25),(60,22.6),(70.6,26.6)],INK,3,taper=False); c.st([(41,31),(50,25),(60,22.6),(70.6,26.6)],DGO[3],1.8,taper=False); return c
def emberguard():
    c=Rig(153); LV=R('#2c0c06','#7a200a','#d84c10','#ffa028','#fff0a0'); 
    c.lay('wpn',(66,56)); c.fill(c.tube([(88,93),(86,58),(87,40)],[2,2.1,2.2]),LE,round=2); b=c.fill(c.m([(74,20),(99,18),(103,26),(102,38),(97,42),(77,43),(72,37),(71,27)]),IR,round=6,rough=.4); cracks(c,b,[[(74,30),(80,27),(84,33),(91,28),(96,33),(101,30)],[(84,33),(83,40)],[(91,28),(92,21)]]); gline(c,[(80,19),(79,42)],b,1.5,DGO,False); gline(c,[(95,18.6),(96,41)],b,1.5,DGO,False)
    olegs(c,IR,IR); c.fill(c.tube([(66,79),(66.2,79)],[4.8,4.8]),IR,round=4,bias=.5)
    c.lay('body',(53,75)); obody(c); m=armr(c,[(37,54),(51,49),(67,52),(73,62),(69,74),(54,78),(40,74),(35,63)],IR,DGO,11); cracks(c,m,[[(44,58),(49,63),(47,69)],[(62,56),(59,62),(64,68)],[(49,63),(55,65),(59,62)]]); gline(c,[(39,56),(47,54),(57,54),(69,56)],m,1.1,DGO); oskirt(c,BRI); c.fill(c.tube([(54,76.6),(54.2,76.6)],[4,4]),DGO,round=3); glow(c,54,76.6,2.2,'#ff7a1c')
    c.lay('armF',(66,56)); c.fill(c.tube([(66,57),(76,65),(82,66)],[7,5.8,4.6]),OG,round=6); c.fill(c.tube([(77,64.6),(81.4,66)],[5.6,5.2]),IR,round=4); hand(c,86,66,OG,4.2); q=armr(c,[(57,56),(60,46),(71,44),(80,50),(80,59),(71,63),(60,63)],IR,DGO,8); gline(c,[(59,61),(70,62),(79,57.4)],q,1.3,DGO); cracks(c,q,[[(64,48),(68,53),(74,51),(77,55)]]); 
    c.lay('head',(54,51)); ohead(c); oface(c,56,35,'#ff8a1e',tusk=1.4); h_=armr(c,[(37,42),(35,27),(43,15),(56,11),(68,16),(74,27),(68,30),(57,28),(48,30),(44,36),(44,46)],IR,DGO,10); gline(c,[(43,45),(43,35),(48,28.6),(57,26.6),(72.6,28)],h_,1.5,DGO); cracks(c,h_,[[(44,20),(49,23),(47,28)],[(60,13),(62,19),(67,22)]]); fire(c,54,14,16,7,-3); [c.fill(c.tube(p,[3.6,2.9,.8]),BLK,round=4,line=.6,bias=1) for p in([(40,24),(31,18),(30,7)],[(70,20),(80,15),(82,4)])]
    c.lay('shield',(40,66)); s=c.fill(c.m([(22,52),(38,46),(54,50),(57,66),(51,82),(39,93),(27,84),(20,69)]),IR,round=8,rough=.5); cracks(c,s,[[(38,69),(30,62),(25,64)],[(38,69),(34,79),(37,87)],[(38,69),(46,76),(51,74)],[(38,69),(42,58),(48,54)],[(30,62),(29,54)],[(34,79),(28,80)]]); gline(c,[(23,53),(38,47.6),(53,51),(55.6,66),(50,81),(39,91.4),(28,83),(21.6,69),(23,53)],None,1.7,DGO); glow(c,38,68.6,5.4,'#ff6a14','#fff4b0'); [c.spikes([(x,y)],[a],[7],2.4,BO,line=.5) for x,y,a in((22,53,225),(54,51,315),(20.6,69,180),(56.6,67,0))]; return c
def emberhunter():
    c=Rig(155); CK=R('#1c1012','#38201e','#5c3430','#8a5448','#c48c74'); FL=('#a82a12','#e4641c','#f8ac30','#fff0a0')
    def axe(x,y,a,s=1):
        r=math.radians(a); P=lambda u,v:(x+(math.cos(r)*u-math.sin(r)*v)*s,y+(math.sin(r)*u+math.cos(r)*v)*s); fx,fy=P(19,-8); fire(c,fx,fy+3,15*s,5*s,3 if a<0 else -3,FL); c.fill(c.tube([P(-7,0),P(22,0)],[1.7*s,1.7*s]),LE,round=2,line=.6); m=c.fill(c.m([P(14,3),P(13,-5),P(7,-11),P(12,-14),P(18,-15),P(25,-13.6),P(29,-10),P(23,-5),P(22,3),P(24,8),P(12,8)],False),ST,round=4,line=.7,bias=-.5); c.st([P(7.6,-11),P(18,-14.6),P(28,-10)],'#ff9a30',1.7,m); c.st([P(10,-11),P(18,-13.4),P(26,-10)],'#fff0a0',.7,m)
    c.lay('cape',(48,54)); robe(c,[(54,49),(41,49),(29,48),(14,53),(22,57),(8,66),(21,68),(14,78),(29,74),(40,74),(50,62)],CK,[[(46,53),(32,55),(19,56)],[(46,58),(32,62),(18,69)],[(48,62),(36,68),(22,75)]]); [fire(c,x,y,8,2.6,-3) for x,y in((14,54),(9,67),(15,79))]
    c.lay('armB',(43,58)); axe(32,75,150,.92); oarmB(c,OG,LE,((44,58),(37,65),(34,71))); hand(c,32.6,74.4,OG,3.6)
    c.lay('legB',(47,74)); c.fill(c.tube([(47,73),(39,80),(36,90)],[6,4.8,3.4]),CK,round=4,bias=-.5); c.fill(c.m([(32,86),(40,86),(44,93),(30,93)]),LE,round=2,bias=-.3); c.lay('legF',(58,74)); m=c.fill(c.tube([(58,73),(69,79),(66,89)],[6.8,5.2,3.6]),CK,round=5); q=c.fill(c.m([(61,83),(71,83),(71.6,88),(77,91.6),(77,93),(60,93)]),LE,round=3); c.st([(61,85),(71,85)],BO[2],1.1,q)
    c.lay('body',(53,75)); m=obody(c); [c.st(p,'#f08020',1.5,m,smooth=False) for p in([(58,57),(64,61)],[(57,61),(63,65)])]; c.st([(41,56),(52,66),(65,73)],INK,3.6,m,taper=False); c.st([(41,56),(52,66),(65,73)],LE[2],2.4,m,taper=False); [c.fill(c.m([(x-1.3,y-1),(x+1.3,y-1),(x-.6,y+5)],False),BO,line=.4,round=1) for x,y in((46,61),(50,65),(55,68.6))]; oskirt(c,CK); skull(c,54,78,.4,'#ff8a20')
    c.lay('armF',(65,56)); axe(83,66,-52,1.05); oarmF(c,LE,OG,66); furpad(c,BRI)
    c.lay('head',(54,51)); ohead(c); oface(c,56,35.4,'#ffa020',tusk=1.1)
    h_=c.fill(c.m([(36,50),(32,34),(37,20),(48,12),(38,6),(53,8),(66,14),(74,26),(66,24),(56,23),(47,28),(43,38),(44,50),(40,54)]),CK,round=9,bias=.2); fold(c,h_,[[(52,12),(41,24),(38,46)],[(59,14),(49,19),(43,28)]],CK); gline(c,[(44,49),(43,38),(47,28.6),(56,23.6),(66,24.6),(73.4,27)],None,1,DGO); fire(c,38,9,11,3.4,-5); [c.st(p,'#f08020',1.6) for p in([(48,40),(50.4,46)],[(51.6,40.6),(53.6,45.4)])]; return c

# ---- poses ----
def throw(p):
    ## the javelin stays in the fist through the throw and is gone from attack_02
    for k,v in p.items():
        a=v.get('armF',(0,0,0)); v['arrow']=human_mobs.HIDE if k in('attack_02','attack_03') else a
    return p
def griffpose():
    p=wyvpose(); q=beast((12,5,2),5)
    out={}
    for k in q: out[k]=dict(q[k]); [out[k].__setitem__(w_,p[k].get(w_,(0,0,0))) for w_ in('wF','wB','orbs')]
    out['death_00'].update(wF=(-28,-6,12),wB=(34,4,14),hF=(42,-6,-1),hB=(26,-8,-2)); out['death_00']['*']=(0,0,1,1.02,.68); return out
def fallen(p):
    ## wyvern on its belly: body, folded wing and both legs stay readable
    p['death_00']={'*':(0,0,1,1,.74),'wF':(-34,-6,14),'wB':(30,4,14),'head':(40,0,22),'legF':(-58,4,-4),'legB':(46,-4,-4),'tail':(-12,0,4),'orbs':human_mobs.HIDE}; return p
def orbs(p,d=1.0): return merge2(p,{'idle_01':(0,0,-2),'attack_00':(0,-4,-5),'attack_01':(0,9,5),'attack_02':(0,7,3),'attack_03':(0,3,1),'hit_00':(0,-4,-2),'death_00':(0,-10,34)})
WORLD=[
('elf_field_rat_pack',moonfox,beast((11,5,2),7,19)),('elf_forest_goblin',forestspirit,orbs(T((-38,-3,-2),(44,5,1)))),
('elf_swamp_wolf',dewwolf,beast()),('elf_shell_warrior',barkguard,T((26,-6,-3),(-22,8,-3),walk=9)),
('elf_ruin_wraith',mistwraith,floater(((-34,-3,-2),(24,5,1)))),('elf_black_iron_orc',lancer,T((-9,-15,1),(4,10,0))),
('elf_desert_raider',frostraider,T((-46,-3,-3),(48,5,1),walk=19)),('elf_sand_tracker',crystalarcher,human_mobs.bow(T((0,-2,0),(0,-7,1),walk=14))),
('elf_flame_lizard',starliz,beast((10,5,1),5)),('elf_ember_shaman',moonshaman,orbs(T((-15,-2,-6),(14,5,-5),walk=8))),
('elf_abyss_lurker',oldlurker,beast((14,6,2),7)),('elf_abyss_priest',treepriest,orbs(T((-15,-2,-6),(14,5,-5),walk=8))),
('elf_ancient_war_golem',ambergolem,T((28,-7,-3),(-50,3,-2),walk=9)),('elf_cursed_knight',vineknight,T((-5,-2,-9),(54,4,1),walk=14)),
('elf_storm_wyvern',griffin,griffpose()),('elf_chaos_sorcerer',dusksorc,floater(((-28,-2,-2),(26,5,1)))),
('elf_end_sentinel',elfsentinel,T((-24,-3,-3),(22,5,-6),walk=11)),('elf_void_hunter',shadehunter,lift(orbs(T((-44,-4,-2),(52,4,1),walk=20)),'hit_00',-3)),
('orc_field_rat_pack',warboar,beast((-10,7,-1),3,15)),('orc_forest_goblin',orcscout,T((-44,-3,-2),(42,4,1),walk=18)),
('orc_swamp_wolf',ashwolf,beast()),('orc_shell_warrior',bonewar,T((-40,-3,-2),(46,4,2),walk=12)),
('orc_ruin_wraith',smokewraith,floater(((-34,-3,-2),(24,5,1)))),('orc_black_iron_orc',maceorc,T((-42,-3,-2),(50,4,2),walk=13)),
('orc_desert_raider',plunder,T((-44,-3,-2),(54,4,2),walk=15)),('orc_sand_tracker',javelin,throw(T((-12,-8,-2),(5,7,0),walk=15))),
('orc_flame_lizard',lavaliz,beast((10,5,1),5)),('orc_ember_shaman',orcshaman,T((-15,-2,-6),(14,5,-5),walk=10)),
('orc_abyss_lurker',canyonlurker,beast((14,6,2),7)),('orc_abyss_priest',skullpriest,orbs(T((-15,-2,-6),(13,5,-5),walk=8))),
('orc_ancient_war_golem',colossus,T((28,-7,-3),(-50,3,-2),walk=9)),('orc_cursed_knight',bloodknight,T((-5,-2,-7),(52,3,0),walk=13)),
('orc_storm_wyvern',orcwyvern,fallen(wyvpose())),('orc_chaos_sorcerer',chaosorc,floater(((-28,-2,-2),(26,4,1)))),
('orc_end_sentinel',emberguard,T((-26,-3,-4),(24,4,-6),walk=11)),('orc_void_hunter',emberhunter,lift(T((-24,-1,-4),(50,4,1),walk=19),'hit_00',-3))]
