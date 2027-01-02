#!/usr/bin/env python3
"""Lord skill icons: outlined 2D pictures with layered shading, on the colour of their branch.

Writes assets/icons/skill/lord/<id>.png. Needs rsvg-convert (librsvg2-bin).
Run again after changing a picture: python3 tools/build_lord_skill_icons.py
"""
import math
import random
import subprocess
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
DEST = ROOT / "assets/icons/skill/lord"
SIZE = 256

O='#17121f'
def wrap(body,c0,c1,c2,defs=''):
    rays=''.join(f'<path d="M128 118 L{128+260*math.cos(a-.07):.0f} {118+260*math.sin(a-.07):.0f} L{128+260*math.cos(a+.07):.0f} {118+260*math.sin(a+.07):.0f}Z" fill="#fff" opacity=".035"/>' for a in [i*math.pi/8 for i in range(16)])
    return f'''<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 256 256"><defs>
<radialGradient id="bg" cx=".5" cy=".44" r=".72"><stop offset="0" stop-color="{c0}"/><stop offset=".62" stop-color="{c1}"/><stop offset="1" stop-color="{c2}"/></radialGradient>
<linearGradient id="gold" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#f6d98a"/><stop offset=".5" stop-color="#d9a441"/><stop offset="1" stop-color="#9c6420"/></linearGradient>
<linearGradient id="wood" x1="0" y1="0" x2="1" y2="0"><stop offset="0" stop-color="#b98350"/><stop offset=".45" stop-color="#8f5c33"/><stop offset="1" stop-color="#59341c"/></linearGradient>
<clipPath id="in"><rect x="6" y="6" width="244" height="244" rx="20"/></clipPath>{defs}</defs>
<rect x="4" y="4" width="248" height="248" rx="22" fill="url(#bg)"/><g clip-path="url(#in)" stroke-linejoin="round" stroke-linecap="round">{rays}{body}</g>
<rect x="4" y="4" width="248" height="248" rx="22" fill="none" stroke="#0c0d18" stroke-width="8"/><rect x="5" y="5" width="246" height="246" rx="21" fill="none" stroke="#c59a4a" stroke-width="4.5"/></svg>'''
def P(d,f,w=4,x='',s=O): return f'<path d="{d}" fill="{f}" stroke="{s}" stroke-width="{w}" {x}/>' if w else f'<path d="{d}" fill="{f}" {x}/>'
def L(d,c,w,o=1): return f'<path d="{d}" fill="none" stroke="{c}" stroke-width="{w}" opacity="{o}"/>'
# ---------------- banner: the cloth is a warped grid, so every ornament follows the folds
def banner():
    def C(u,v):
        x=82+u*146; w=math.sin(u*6.6+.5); y0=58+u*6-9*w*(.35+u*.75); h=98-8*u+3*math.cos(u*6.6)
        return x+4*math.cos(u*6.6)*u, y0+v*h
    def path(pts,close=True): return 'M'+' L'.join(f'{a:.1f} {b:.1f}' for a,b in pts)+('Z' if close else '')
    def cut(v): return 1-.20*(1-abs(2*v-1))   # swallow tail
    def rim(m,n=40):
        a=[C(m+(cut(m)-m*1.3-m)*i/n,m) for i in range(n+1)]; r=[C((cut(j/20*(1-2*m)+m))-m*1.3,m+(1-2*m)*j/20) for j in range(21)]; b=[C(m+(cut(1-m)-m*1.3-m)*(1-i/n),1-m) for i in range(n+1)]; return a+r+b
    flag=path(rim(0)); d=f'<clipPath id="f"><path d="{flag}"/></clipPath>'; b=''
    b+='<ellipse cx="74" cy="233" rx="44" ry="7" fill="#050a18" opacity=".55"/><path d="M36 234 C46 222 58 226 66 220 C78 226 92 222 112 234Z" fill="#2b2a33" stroke="#17121f" stroke-width="3.5"/><path d="M48 231 L60 226 M78 226 L92 231" stroke="#56535f" stroke-width="2.5" fill="none"/>'
    g=P('M70 40 h11 v190 h-11z','url(#wood)')+L('M74 60 V110 M77.5 92 V150 M73.5 140 V200 M77 176 V224','#4a2a15',1.2,.8)+L('M72.3 48 V226','#d9a876',1.3,.7)
    for y in(48,104,158,206): g+=P(f'M68 {y} h15 v7 h-15z','url(#gold)',3)+L(f'M70 {y+2} h11','#fff0bd',1.1,.8)
    # cloth
    g+=P(flag,'#2f5aa8',0); s=''
    N=64
    for i in range(N):   # fold shading in flat steps
        u=(i+.5)/N; k=math.cos(u*6.6+.9); col=('#5c8fdc' if k>.72 else '#3f72c4' if k>.2 else '#2f5aa8' if k>-.35 else '#234684' if k>-.8 else '#1a3566')
        s+=f'<path d="{path([C(i/N,-.05),C((i+1.15)/N,-.05),C((i+1.15)/N,1.05),C(i/N,1.05)])}" fill="{col}"/>'
    # damask pattern
    for i in range(1,11):
        for j in range(1,7):
            u=i/10.5+(.045 if j%2 else 0); v=j/7; x,y=C(u,v); s+=f'<path d="M{x:.1f} {y-3:.1f} l2.2 3 l-2.2 3 l-2.2 -3z" fill="#9cc0f2" opacity=".20"/>'
    for m,w,c in((.050,8.5,'#8a5a1c'),(.050,6,'#dcae4e'),(.030,1.6,'#f8e3a0'),(.135,2.2,'#dcae4e')): s+=f'<path d="{path(rim(m))}" fill="none" stroke="{c}" stroke-width="{w}"/>'
    # crown, drawn in cloth space
    def q(x,y): return C(.155+x*.50,.5-y*.30)
    def poly(p): return path([q(*a) for a in p])
    cr=[(.10,-.42),(.02,.42),(.24,.06),(.34,.50),(.5,.12) ,(.5,.12)]
    cr=[(.14,-.40),(.02,.42),(.28,.02),(.50,.80),(.72,.02),(.98,.42),(.86,-.40)]
    s+=P(poly(cr),'url(#gold)',3,s='#101d3c')+P(poly([(.50,.80),(.72,.02),(.98,.42),(.86,-.40),(.50,-.40)]),'#8a5717',0,'opacity=".42"')
    s+=L(path([q(.10+.0,-.02),q(.14,-.26)],False),'#fff0bd',1.5,.8)
    s+=P(poly([(.12,-.42),(.88,-.42),(.86,-.78),(.14,-.78)]),'#e9bf5e',3,s='#101d3c')
    for x,c in((.25,'#4f8ae0'),(.5,'#d2463c'),(.75,'#4f8ae0')): X,Y=q(x,-.60); s+=f'<path d="M{X:.1f} {Y-4.2:.1f} l4 4.2 l-4 4.2 l-4 -4.2z" fill="{c}" stroke="#101d3c" stroke-width="1.6"/><circle cx="{X-1:.1f}" cy="{Y-1.2:.1f}" r=".9" fill="#fff"/>'
    for x,y in((.02,.50),(.50,.90),(.98,.50)): X,Y=q(x,y); s+=f'<circle cx="{X:.1f}" cy="{Y:.1f}" r="4" fill="#f6d98a" stroke="#101d3c" stroke-width="2"/><circle cx="{X-1.2:.1f}" cy="{Y-1.2:.1f}" r="1.1" fill="#fff"/>'
    g+=f'<g clip-path="url(#f)">{s}</g>'+f'<path d="{flag}" fill="none" stroke="{O}" stroke-width="4.6"/>'
    for v in(.06,.5,.94): x,y=C(0,v); g+=P(f'M67 {y-3:.1f} h19 v6.5 h-19z','#7a4a26',2.6)
    # cord and tassel
    g+=L('M68 51 C54 46 46 62 53 76',O,5)+L('M68 51 C54 46 46 62 53 76','#dcae4e',2.4)+P('M48 75 h10 l3 21 h-16z','url(#gold)',2.8)+L('M50 81 V94 M53.5 80 V94 M57 81 V94','#7a4a14',1.2)
    # spear head
    g+=P('M66 34 h19 l-3 10 h-13z','url(#gold)',3.4)+P('M75.5 6 C84 16 88 22 82 34 H69 C63 22 67 16 75.5 6Z','#dfe5f0',4)+P('M75.5 8 C83 17 86 23 81 32.5 H75.5Z','#8f9bb4',0)+L('M75.5 12 V33','#5d6880',1.5)+L('M71 18 C69 23 69 27 71 31','#fff',1.6)
    b+=f'<g transform="translate(1 6) rotate(5 76 228) scale(.985)">{g}</g>'
    return wrap(b,'#3c629f','#223c6e','#122142',d)
# ---------------- lightning
def bolt():
    rg=random.Random(4)
    b='<path d="M0 206 L22 190 L40 200 L66 180 L92 204 L128 192 L160 204 L188 178 L212 198 L232 186 L256 202 V256 H0Z" fill="#4a1620"/><path d="M188 178 L196 196 L186 204 M66 180 L72 194 L62 200" stroke="#6b2530" stroke-width="2.5" fill="none"/>'
    b+='<path d="M0 222 C50 208 200 206 256 220 V256 H0Z" fill="#2a0c13" stroke="#17121f" stroke-width="3.5"/>'
    for x,l in((46,46),(66,70),(196,60),(214,40),(178,34),(34,30)): b+=L(f'M{x} 104 l-{l*.30:.0f} {l}','#e7a98f',1.5,.35)
    # glowing cracks in the ground
    cr='M106 220 L82 228 L64 226 L44 238 M82 228 L76 244 M106 220 L112 236 L100 252 M112 236 L134 250 M106 220 L142 226 L164 238 L190 236 M142 226 L160 222 L184 226 M164 238 L172 252'
    b+=L(cr,'#7a1f16',8)+L(cr,'#ff8a3c',4)+L(cr,'#ffe09a',1.6)
    # side bolts
    for p in('M70 96 L58 124 L68 126 L50 158 L56 159 L44 180','M196 96 L208 120 L198 124 L214 152 L207 154 L214 172'): b+=L(p,O,6.5)+L(p,'#f2a04a',3.6)+L(p,'#ffe9ad',1.4)
    B='M140 84 L98 148 L122 150 L104 222 L174 132 L144 130 L176 84Z'
    b+=P('M116 168 L92 184 L98 186 L78 204 L106 190 L101 187 L114 178Z','#ffcf62',3)+P('M150 160 L178 172 L172 175 L192 192 L164 180 L169 176 L146 168Z','#ffcf62',3)
    b+=f'<path d="{B}" fill="none" stroke="#ff9a3a" stroke-width="13" opacity=".35"/>'+P(B,'#ffd45e',4.6)+P('M176 84 L144 130 L174 132 L104 222 L117 170 L150 139 L130 137 L160 84Z','#f59a2c',0)+P('M174 132 L104 222 L110 196 L158 133Z','#d8691c',0)+P('M147 88 L109 143 L128 145 L117 184 L122 150 L112 148 L152 88Z','#fffbe6',0)+f'<path d="{B}" fill="none" stroke="{O}" stroke-width="4.6"/>'
    # cloud: back row, front row, rolls
    def puff(cs,fill,lite,dark,w=4.4):
        o=''.join(f'<circle cx="{x}" cy="{y}" r="{r+w/2}" fill="{O}"/>' for x,y,r in cs); i=''
        for x,y,r in cs: i+=f'<circle cx="{x}" cy="{y}" r="{r-w/2}" fill="{fill}"/>'
        for x,y,r in cs: i+=f'<path d="M{x-r*.72:.1f} {y-r*.18:.1f} A{r*.76:.1f} {r*.76:.1f} 0 0 1 {x+r*.30:.1f} {y-r*.70:.1f} A{r*1.05:.1f} {r*1.05:.1f} 0 0 0 {x-r*.72:.1f} {y-r*.18:.1f}Z" fill="{lite}"/><path d="M{x+r*.74:.1f} {y-r*.10:.1f} A{r*.78:.1f} {r*.78:.1f} 0 0 1 {x-r*.25:.1f} {y+r*.72:.1f} A{r*1.0:.1f} {r*1.0:.1f} 0 0 0 {x+r*.74:.1f} {y-r*.10:.1f}Z" fill="{dark}"/>'
        return o+i
    b+='<g transform="translate(14 18) scale(.885 .84)">'
    b+=puff([(58,56,24),(92,40,28),(134,34,30),(172,42,27),(204,60,21)],'#5b4a60','#77647b','#46384c')
    b+=puff([(44,82,20),(76,74,26),(112,78,27),(150,74,29),(186,82,24),(214,88,16)],'#80708a','#a998b1','#5f5068')
    b+=P('M30 90 C58 84 70 100 96 96 C120 92 130 104 154 98 C178 92 196 104 226 92 C228 102 214 106 202 104 C184 114 164 108 150 110 C128 116 108 106 92 109 C72 114 46 108 36 102 C30 100 28 94 30 90Z','#4a3c52',3.6)+L('M44 97 C60 94 74 104 92 102 M110 101 C126 102 138 106 156 103 M176 101 C188 99 200 102 212 98','#6f6078',2)
    b+='</g>'
    b+=L('M122 107 C134 110 154 110 168 106','#ffd98a',2.4,.8)
    # faceted rocks
    for x,y,s,a in((72,202,1.15,-12),(170,206,1.25,10),(198,206,.75,30),(48,212,.7,-25),(132,206,.55,15)):
        b+=f'<g transform="translate({x} {y}) rotate({a}) scale({s})">'+P('M-11 3 L-6 -9 L5 -11 L12 -2 L7 9 L-5 10Z','#6d3a36',3.4)+P('M-6 -9 L5 -11 L2 -2 L-11 3Z','#a8655a',0)+P('M12 -2 L7 9 L-5 10 L2 -2Z','#45201f',0)+L('M-6 -9 L2 -2 L12 -2 M2 -2 L-5 10',O,1.3,.8)+P('M-11 3 L-6 -9 L5 -11 L12 -2 L7 9 L-5 10Z','none',3.4)+'</g>'
    for x,y in((92,194),(122,200),(150,196),(60,184),(182,188),(214,196)): b+=f'<circle cx="{x}" cy="{y}" r="{rg.uniform(1.3,2.3):.1f}" fill="#ffc46a"/>'
    return wrap(b,'#a03c3e','#6b2029','#320d16')
# ---------------- winged sword
def feather(x,y,a,l,w,cs,lw=2.6):
    c,s=math.cos(a),math.sin(a); p=lambda u,v:f'{x+u*c-v*s:.1f} {y+u*s+v*c:.1f}'
    o=f'M{p(0,-w*.42)} C{p(l*.3,-w*.62)} {p(l*.72,-w*.60)} {p(l*.92,-w*.30)} Q{p(l*1.03,0)} {p(l*.93,w*.20)} C{p(l*.72,w*.52)} {p(l*.3,w*.52)} {p(0,w*.42)}Z'
    sh=f'M{p(0,w*.05)} C{p(l*.4,w*.08)} {p(l*.7,w*.04)} {p(l*.97,-w*.02)} Q{p(l*.97,w*.12)} {p(l*.93,w*.20)} C{p(l*.72,w*.52)} {p(l*.3,w*.52)} {p(0,w*.42)}Z'
    barb=''.join(f'M{p(l*t,w*.04)} L{p(l*(t-.07),w*.36)} ' for t in(.5,.64,.78))
    return P(o,cs[0],lw)+P(sh,cs[1],0)+L(f'M{p(l*.12,0)} L{p(l*.90,-w*.03)}',cs[2],1.1,.9)+L(barb,cs[2],.8,.6)+P(o,'none',lw)
def ret():
    rad=math.radians; far=('#cdc6ea','#9c92cc','#6d629c'); mid=('#e6e1f8','#b9b0de','#857ab3'); near=('#fbf9ff','#d8d1f0','#a79cd0')
    def bz(t): # leading edge of the wing
        a,b_,c,d=(143,124),(152,92),(186,82),(212,46); k=1-t; return tuple(k**3*a[i]+3*k*k*t*b_[i]+3*k*t*t*c[i]+t**3*d[i] for i in(0,1))
    w=''
    for i in range(10): t=.10+.90*i/9; x,y=bz(t); w+=feather(x,y,rad(98-92*t**1.15),44+20*math.sin(t*2.7),13.5,far)
    for i in range(9): t=.08+.86*i/8; x,y=bz(t); w+=feather(x,y+1,rad(92-86*t**1.15),30+12*math.sin(t*2.8),12,mid,2.3)
    for i in range(8): t=.05+.84*i/7; x,y=bz(t); w+=feather(x,y+1,rad(84-80*t**1.1),17+5*math.sin(t*2.8),10,near,2)
    e=[bz(i/24) for i in range(25)]; pa='M'+' L'.join(f'{x:.1f} {y:.1f}' for x,y in e); w+=L(pa,O,12)+L(pa,'#f3efff',7.6)+L('M'+' L'.join(f'{x-1.6:.1f} {y-1.4:.1f}' for x,y in e),'#ffffff',2.4)+L('M'+' L'.join(f'{x+2:.1f} {y+2:.1f}' for x,y in e),'#b9b0de',1.8)
    b='<path d="M112 0 H144 L164 256 H92Z" fill="#e9d8ff" opacity=".13"/><path d="M120 0 H136 L146 256 H110Z" fill="#fff" opacity=".10"/>'
    for s_ in(1,-1): b+=f'<g transform="translate({128-s_*128*.83:.2f} 20) scale({s_*.83} .86)">{w}</g>'
    # halo behind and before the pommel
    b+='<ellipse cx="128" cy="25" rx="30" ry="8" fill="none" stroke="#17121f" stroke-width="9"/><ellipse cx="128" cy="25" rx="30" ry="8" fill="none" stroke="#e0ae4c" stroke-width="5"/><path d="M99 23 A30 8 0 0 1 140 17.6" fill="none" stroke="#fff3c4" stroke-width="1.8"/>'
    # blade
    BL='M115 110 L141 110 L139 204 L128 232 L117 204Z'
    b+=P(BL,'#dfe6f2',4.6)+P('M128 110 L141 110 L139 204 L128 232Z','#98a5c0',0)+P('M115 110 L120 110 L121 203 L117 204Z','#ffffff',0)+P('M136 110 L141 110 L139 204 L135.5 203Z','#77849f',0)
    b+=P('M125 112 h6 v74 l-3 8 l-3 -8z','#6f7c98',1.6)+L('M126.6 116 V182','#cdd6e6',1.2)
    for y in(128,144,160): b+=L(f'M128 {y-5} l3.4 5 l-3.4 5 l-3.4 -5z','#c48df0',1.5)
    b+=f'<path d="{BL}" fill="none" stroke="{O}" stroke-width="4.6"/>'
    # grip
    b+=P('M121 56 h14 v38 h-14z','#6a3a7c',4)+P('M129.5 58 h4 v34 h-4z','#472456',0)
    for y in(61,68,75,82,89): b+=L(f'M121.5 {y+3} L134.5 {y-1}','#c996dc',2)
    b+=P('M119 52 h18 v6 h-18z','url(#gold)',3)
    b+=f'<circle cx="128" cy="45" r="9.5" fill="url(#gold)" stroke="{O}" stroke-width="4"/><circle cx="128" cy="45" r="4.6" fill="#a44fd6" stroke="#5b3310" stroke-width="1.5"/><circle cx="126.5" cy="43.4" r="1.4" fill="#fff"/>'
    # guard
    GU='M128 92 C142 92 152 94 164 88 C172 85 176 92 171 97 C166 103 156 106 146 108 L138 112 L128 120 L118 112 L110 108 C100 106 90 103 85 97 C80 92 84 85 92 88 C104 94 114 92 128 92Z'
    b+=P(GU,'url(#gold)',4.4)+P('M171 97 C166 103 156 106 146 108 L138 112 L128 120 L118 112 L110 108 C100 106 90 103 85 97 C98 101 112 102 128 102 C144 102 158 101 171 97Z','#8f5b1c',0,'opacity=".55"')+L('M94 91 C106 96 116 95 126 95 M132 95 C142 95 152 95 162 91','#fff0bd',1.8)+L('M100 97 q5 4 10 2 M156 97 q-5 4 -10 2','#7a4a14',1.5)
    b+=P('M128 95 l8 8.5 l-8 9 l-8 -9z','#b25fe6',2.6)+P('M128 95 l8 8.5 h-8z','#dba6ff',0)+P('M128 103.5 h8 l-8 9z','#7f33b4',0)+L('M120 103.5 h16 M128 95 v17',O,.9,.7)
    for x,y,s in((52,206,5),(206,210,4.5),(36,40,3.5),(222,140,0),(92,226,3)): b+=P(f'M{x} {y-s*1.7} L{x+s*.4} {y-s*.4} L{x+s*1.5} {y} L{x+s*.4} {y+s*.4} L{x} {y+s*1.7} L{x-s*.4} {y+s*.4} L{x-s*1.5} {y} L{x-s*.4} {y-s*.4}Z','#f0dcff',0,'opacity=".85"')
    return wrap(b,'#7a53ab','#47296f','#22123d')
AU=('#3c629f','#223c6e','#122142'); CM=('#9a6d36','#5f4019','#2c1c0b'); UL=('#7a53ab','#47296f','#22123d'); AT=('#a03c3e','#6b2029','#320d16')
def C(x,y,r,f,w=4,s=O): return f'<circle cx="{x:.1f}" cy="{y:.1f}" r="{r}" fill="{f}" stroke="{s}" stroke-width="{w}"/>' if w else f'<circle cx="{x:.1f}" cy="{y:.1f}" r="{r}" fill="{f}"/>'
def sh(x,y,r,o=.45): return f'<ellipse cx="{x}" cy="{y}" rx="{r}" ry="{r*.15:.1f}" fill="#05060e" opacity="{o}"/>'
def star(x,y,s,c,o=.85): return P(f'M{x} {y-s*1.7} L{x+s*.4} {y-s*.4} L{x+s*1.5} {y} L{x+s*.4} {y+s*.4} L{x} {y+s*1.7} L{x-s*.4} {y+s*.4} L{x-s*1.5} {y} L{x-s*.4} {y-s*.4}Z',c,0,f'opacity="{o}"')
def rivet(x,y,r=3,f='#d9a441',hi='#fff0bd'): return C(x,y,r,f,1.8)+C(x-r*.3,y-r*.3,r*.34,hi,0)
def gem(x,y,a,b,c,w=6,h=8,lw=2.4): return P(f'M{x} {y-h} L{x+w} {y} L{x} {y+h} L{x-w} {y}Z',b,lw)+P(f'M{x} {y-h} L{x+w} {y} L{x} {y}Z',a,0)+P(f'M{x} {y} L{x+w} {y} L{x} {y+h}Z',c,0)+L(f'M{x-w} {y} H{x+w} M{x} {y-h} V{y+h}',O,.8,.6)
RED=('#f07a68','#c93a33','#7c1b1c'); BLU=('#9cc6ff','#4f8ae0','#264f9a'); VIO=('#dba6ff','#b25fe6','#7f33b4')
def sword(gemc=RED,grip=('#8a4f2c','#552b14','#d49a62'),rune=None):
    """Upright sword, point at 128,16, pommel at 128,234."""
    B='M114 172 L115 48 L128 16 L141 48 L142 172Z'
    b=P(B,'#dfe6f2',4.6)+P('M128 16 L141 48 L142 172 H128Z','#98a5c0',0)+P('M114 172 L115 48 L119.5 40 L119 172Z','#fff',0)+P('M137 40 L141 48 L142 172 H137.5Z','#77849f',0)
    b+=P('M125 172 V62 l3 -9 l3 9 V172Z','#6f7c98',1.6)+L('M126.6 66 V168','#cdd6e6',1.2)+L('M133 96 l5 -4 M134 128 l5 -3 M118 142 l3 2 M117 84 l3 2','#5d6880',1.2,.8)
    if rune:
        for y in(84,104,124,144): b+=L(f'M128 {y-5} l3.4 5 l-3.4 5 l-3.4 -5z',rune,1.4)
    b+=f'<path d="{B}" fill="none" stroke="{O}" stroke-width="4.6"/>'
    b+=P('M121 182 h14 v38 h-14z',grip[0],4)+P('M129.5 184 h4 v34 h-4z',grip[1],0)
    for y in(188,195,202,209,216): b+=L(f'M121.5 {y+2} L134.5 {y-2}',grip[2],2)
    G='M128 168 C146 168 158 172 172 164 C181 160 186 169 180 175 C172 183 152 184 128 185 C104 184 84 183 76 175 C70 169 75 160 84 164 C98 172 110 168 128 168Z'
    b+=P(G,'url(#gold)',4.4)+P('M180 175 C172 183 152 184 128 185 C104 184 84 183 76 175 C98 180 112 178 128 178 C144 178 158 180 180 175Z','#8f5b1c',0,'opacity=".6"')+L('M84 168 C98 176 112 171 120 171 M136 171 C146 171 158 176 172 168','#fff0bd',1.8)
    return b+gem(128,176,*gemc,7,8)+C(128,228,9,'url(#gold)',4)+C(128,228,4,gemc[1],1.5,'#5b3310')+C(126.6,226.5,1.3,'#fff',0)
def s001():
    b=sh(128,240,54,.35)
    for s in(1,-1):   # laurel branches
        g=''; pts=[]
        for i in range(25): a=math.radians(97-i*5.9); pts.append((128+86*math.cos(a),136+94*math.sin(a)))
        pa='M'+' L'.join(f'{x:.1f} {y:.1f}' for x,y in pts); g+=L(pa,O,7)+L(pa,'#b57d2b',3.6)
        for i in range(1,12):
            x,y=pts[i*2]; t=math.degrees(math.atan2(pts[i*2+ (1 if i<12 else 0)][1]-y,pts[i*2+1][0]-x))
            for d in(-38,40):
                l=25-i*.55; g+=f'<g transform="translate({x:.1f} {y:.1f}) rotate({t+d:.1f})">'+P(f'M0 0 C{l*.3:.1f} {-l*.36:.1f} {l*.75:.1f} {-l*.30:.1f} {l:.1f} 0 C{l*.75:.1f} {l*.30:.1f} {l*.3:.1f} {l*.36:.1f} 0 0Z','#f3cf74',2.6)+P(f'M0 0 L{l:.1f} 0 C{l*.75:.1f} {l*.30:.1f} {l*.3:.1f} {l*.36:.1f} 0 0Z','#c08a35',0)+L(f'M2 0 H{l*.85:.1f}','#fbe7a8',1.1)+'</g>'
        b+=f'<g transform="translate({0 if s>0 else 256} 0) scale({s} 1)">{g}</g>'
    b+=f'<g transform="translate(0 2)">{sword()}</g>'+star(128,22,4,'#fff3c8',.9)
    return wrap(b,*CM)
def s002():
    b=sh(128,234,74,.45); cx,cy=128,126; d='<clipPath id="w"><circle cx="128" cy="126" r="74"/></clipPath>'
    b+=C(cx,cy,98,O,0)+C(cx,cy,94,'#c8d1e1',0)+P('M194.5 59.5 A94 94 0 0 1 61.5 192.5 A104 104 0 0 0 194.5 59.5Z','#8390ab',0)+f'<path d="M52 92 A84 84 0 0 1 112 41" fill="none" stroke="#fff" stroke-width="3.5"/>'+C(cx,cy,77,O,0)
    s='<rect x="50" y="48" width="156" height="156" fill="#3866b4"/>'
    for i,x in enumerate((54,79,104,128,153,178)): s+=f'<rect x="{x}" y="48" width="24.5" height="156" fill="{("#3f72c4","#3563b1","#3b6bbb")[i%3]}"/>'+L(f'M{x} 48 V204','#1d3a70',2.4)
    rg=random.Random(1)
    for i in range(26): x,y=rg.uniform(56,200),rg.uniform(56,190); s+=L(f'M{x:.0f} {y:.0f} v{rg.uniform(8,22):.0f}',rg.choice(('#27498a','#5f92dc')),1.3,.75)
    s+=P('M190 60 A90 90 0 0 1 62 194 A110 110 0 0 0 190 60Z','#16305f',0,'opacity=".55"'); b+=f'<g clip-path="url(#w)">{s}</g>'
    arm='M121 53 L119 104 L137 104 L135 53Z'
    for r in(0,90,180,270): b+=f'<g transform="rotate({r} 128 126)">'+P(arm,'url(#gold)' if r in(0,180) else '#d19a3b',3.4)+L('M124 57 L123 100','#fff0bd',1.5)+P('M128 64 l5 8 l-5 8 l-5 -8z','#8a5717',0)+P('M116 50 h24 l-4 9 h-16z','#e9bf5e',3)+'</g>'
    for a in range(0,360,30): b+=rivet(cx+86*math.cos(math.radians(a+15)),cy+86*math.sin(math.radians(a+15)),4.2,'#8f9bb4','#fff')
    b+=C(cx,cy,31,'url(#gold)',4.4)+C(cx,cy,23,'#d5dce9',3)+P('M144.3 109.7 A23 23 0 0 1 111.7 142.3 A27 27 0 0 0 144.3 109.7Z','#7e8ba7',0)+P('M112 124 A17 17 0 0 1 126 110 A22 22 0 0 0 112 124Z','#fff',0)+C(cx,cy,7,'#aab4c9',2)
    b+=L('M176 78 l10 -7 M170 168 l7 9 M66 150 l-9 5','#4b5772',1.8)
    return wrap(b,*CM,d)
def s003():
    b=''; g=''
    for x,y,l,w in((-60,92,96,5),(-40,106,60,3),(-64,164,100,5),(-36,152,56,3),(-76,128,70,4),(60,78,40,3),(64,178,44,3)): g+=P(f'M{x+l} {y-w/2} L{x} {y} L{x+l} {y+w/2} Q{x+l+5} {y} {x+l} {y-w/2}Z','#ffb873',0,'opacity=".85"')
    # pennant
    g+=P('M116 112 C100 92 84 98 66 80 C70 92 62 98 48 94 C60 106 62 114 50 122 C76 116 96 124 114 124Z','#c93a33',4)+P('M114 124 C96 124 76 116 50 122 C60 114 62 110 58 104 C80 116 98 112 116 118Z','#7c1b1c',0)+L('M70 90 C86 100 98 102 112 114','#f07a68',2)
    # shaft
    g+=P('M4 120 H132 V136 H4Z','url(#wood)',4)+P('M5 130 H131 V134.5 H5Z','#4a2a15',0)+L('M10 123.5 H126','#d9a876',1.5)+L('M20 127 H48 M58 126 H92 M100 128 H126','#4a2a15',1.1)
    for x in(28,34,40,46,52): g+=P(f'M{x} 118.5 h5 l-3 19 h-5z','#7a3a26',2)+L(f'M{x+1} 120 l-1 6','#c98a62',1.1)
    g+=P('M0 117 h9 v22 h-9z','url(#gold)',3.4)
    # vamplate
    g+=P('M118 92 C140 100 148 114 148 128 C148 142 140 156 118 164 C126 146 126 110 118 92Z','url(#gold)',4.4)+P('M148 128 C148 142 140 156 118 164 C124 150 125 140 125 128Z','#8f5b1c',0,'opacity=".6"')+L('M125 101 C137 110 141 119 141.5 126','#fff0bd',2)+L('M123 104 C129 120 129 136 123 152','#7a4a14',1.6)
    for x,y in((131,107),(138,120),(138,137),(131,149)): g+=rivet(x,y,2.4)
    # long steel point with spiral groove
    B='M146 112 L262 128 L146 144 C150 134 150 122 146 112Z'
    g+=P(B,'#dfe6f2',4.6)+P('M149 128 L262 128 L146 144 C148 139 149 133 149 128Z','#8b98b4',0)+P('M148 115 L240 127 L150 121Z','#fff',0)
    for x in(162,180,198,216): h=16*(262-x)/116; g+=L(f'M{x} {128-h*.92:.1f} Q{x+9} 128 {x-3} {128+h*.92:.1f}','#5d6880',1.8)
    g+=f'<path d="{B}" fill="none" stroke="{O}" stroke-width="4.6"/>'
    b+=f'<g transform="rotate(-40 128 128) translate(-2 2) scale(.97)">{g}</g>'
    for x,y,s in((232,92,3.6),(200,98,2.6),(176,44,3)): b+=star(x,y,s,'#ffe1b0')
    for x,y,r in((60,216,3),(84,226,2),(40,194,2),(104,214,2.4),(30,222,2)): b+=C(x,y,r,'#ffb873',0)
    return wrap(b,*AT)
def s005():
    def ring(cx,cy,c,sty):
        R=47; a=C(cx,cy,R,'none',29)+f'<circle cx="{cx}" cy="{cy}" r="{R}" fill="none" stroke="{c[1]}" stroke-width="20.5"/>'
        a+=f'<path d="M{cx+R*.94:.1f} {cy-R*.34:.1f} A{R} {R} 0 0 1 {cx-R*.77:.1f} {cy+R*.64:.1f}" fill="none" stroke="{c[2]}" stroke-width="20.5"/>'
        a+=f'<circle cx="{cx}" cy="{cy}" r="{R-7.5}" fill="none" stroke="{c[3]}" stroke-width="1.8"/><circle cx="{cx}" cy="{cy}" r="{R+7}" fill="none" stroke="{c[3]}" stroke-width="1.8"/><path d="M{cx-R-4} {cy-10} A{R+5} {R+5} 0 0 1 {cx-4} {cy-R-5}" fill="none" stroke="#fff" stroke-width="3.2"/>'
        for k in range(16):
            t=math.radians(k*22.5); x,y=cx+R*math.cos(t),cy+R*math.sin(t)
            a+=f'<g transform="translate({x:.1f} {y:.1f}) rotate({k*22.5+90})">'+(L('M-5 2 Q0 -5 5 2 M-2.5 3 h5',c[3],1.8) if sty else P('M0 -3.6 L5 0 L0 3.6 L-5 0Z',c[3],0))+'</g>'
        return a
    g=('#f6d98a','#e0ae4c','#a8701f','#6f4312'); v=('#fff','#d3dbe9','#8e9ab5','#56617c')
    d='<clipPath id="lk"><rect x="92" y="40" width="72" height="86"/></clipPath>'
    b=ring(160,134,v,0)+ring(96,118,g,1)+f'<g clip-path="url(#lk)">{ring(160,134,v,0)}</g>'
    b+=gem(64,82,*RED,9,10,3)+gem(192,170,*BLU,9,10,3)+star(84,60,4.5,'#fff3c8')+star(206,96,4,'#e4eeff')+star(44,176,3,'#cfe0ff')
    b=sh(128,222,88,.45)+f'<g transform="translate(-19 -16) scale(1.148)">{b}</g>'; return wrap(b,*AU,d)
def s006():
    b=sh(128,232,60,.4)
    for s in(-1,1):
        g=P('M70 14 L112 14 L140 100 L108 110Z','#3f72c4' if s>0 else '#31599f',4.4)+P('M98 14 L112 14 L140 100 L129 103Z','#234684',0)+P('M82 14 L91 14 L122.5 106 L115 108Z','#f2ead6',0)+P('M88 14 L91 14 L122.5 106 L120 106.5Z','#b9ab8c',0)+L('M75 17 L109 106 M107 17 L135 99','#e0ae4c',2)
        for i in range(7): g+=L(f'M{77+i*5.2:.0f} {26+i*12} l7 -2','#8fb6f0',1.1,.5)
        b+=f'<g transform="translate({256 if s<0 else 0} 0) scale({s} 1)">{g}</g>'
    b+=P('M104 96 H152 L146 112 H110Z','url(#gold)',4)+L('M110 100 H146','#fff0bd',1.8)+gem(128,104,*RED,5,6,2)
    cx,cy=128,170
    sc='M'+' '.join((f'L' if i else '')+f'{cx+(64 if i%2==0 else 58)*math.cos(math.pi*i/20):.1f} {cy+(64 if i%2==0 else 58)*math.sin(math.pi*i/20):.1f}' for i in range(40))+'Z'
    b+=P(sc,'#b97f2c',4.4)+C(cx,cy,54,'url(#gold)',2.4,'#6f4312')+P('M166 132 A54 54 0 0 1 90 208 A64 64 0 0 0 166 132Z','#8f5b1c',0,'opacity=".6"')+f'<path d="M80 156 A50 50 0 0 1 114 122" fill="none" stroke="#fff3c8" stroke-width="3"/>'+C(cx,cy,42,'#8a5520',3)+C(cx,cy,39,'#a86b2b',0)+P('M155.6 142.4 A39 39 0 0 1 100.4 197.6 A46 46 0 0 0 155.6 142.4Z','#74451a',0)
    for a in range(0,360,18): b+=C(cx+48*math.cos(math.radians(a)),cy+48*math.sin(math.radians(a)),1.9,'#7a4a14',0)
    for s in(1,-1):
        for i in range(6): a=math.radians(80-i*25); x,y=cx+s*32*math.cos(a),cy+32*math.sin(a); t=math.degrees(math.atan2(-math.cos(a),s*-math.sin(a)*-1)); b+=f'<g transform="translate({x:.1f} {y:.1f}) rotate({(-10-i*25) if s>0 else (190+i*25)})">'+P('M-6 0 Q0 -4.5 7 0 Q0 4.5 -6 0Z','#e0ae4c',1.4,s='#4a2a10')+'</g>'
    pts=[(cx+(29 if i%2==0 else 12)*math.sin(i*math.pi/5),cy+1-(29 if i%2==0 else 12)*math.cos(i*math.pi/5)) for i in range(10)]
    b+=P('M'+' L'.join(f'{x:.1f} {y:.1f}' for x,y in pts)+'Z','#f0c965',3.2)
    for i in range(10): p,q=pts[i],pts[(i+1)%10]; b+=P(f'M{cx} {cy+1} L{p[0]:.1f} {p[1]:.1f} L{q[0]:.1f} {q[1]:.1f}Z',('#fbe7a8','#bd8430')[i%2],0)
    b+=P('M'+' L'.join(f'{x:.1f} {y:.1f}' for x,y in pts)+'Z','none',3)+star(74,130,4,'#fff3c8')
    return wrap(b,*AU)
def s007():
    rg=random.Random(7); b=sh(128,226,112,.5)
    def stone(x,y,w,h):
        c=rg.choice(('#a4afc4','#96a2b9','#b1bbcd','#8c98b0')); r=f'M{x+2} {y} H{x+w-2} Q{x+w} {y} {x+w} {y+2} V{y+h-2} Q{x+w} {y+h} {x+w-2} {y+h} H{x+2} Q{x} {y+h} {x} {y+h-2} V{y+2} Q{x} {y} {x+2} {y}Z'
        o=P(r,c,3)+P(f'M{x+1.5} {y+h-5} H{x+w-1.5} V{y+h-1.5} H{x+1.5}Z','#66728d',0)+P(f'M{x+w-4.5} {y+2} H{x+w-1.5} V{y+h-2} H{x+w-4.5}Z','#717e99',0)+L(f'M{x+4} {y+3.5} H{x+w-9}','#dfe6f2',1.8)
        if rg.random()<.6: u,v=x+rg.uniform(8,max(9,w-16)),y+rg.uniform(8,h-10); o+=L(f'M{u:.0f} {v:.0f} l5 4 l-2 4',O,1.3,.65)
        for _ in range(3): o+=C(x+rg.uniform(5,w-7),y+rg.uniform(7,h-7),rg.uniform(.7,1.4),'#5f6b86',0)
        return o
    b+=P('M24 96 H232 V222 H24Z','#2a3142',4)
    for r,y in enumerate((98,129,160,191)):
        x=26
        for w in((44,52,50,58) if r%2==0 else (24,50,54,48,28)): b+=stone(x,y,w-1.5,29.5); x+=w
    for x in(24,102,180): b+=stone(x,58,52,40)+P(f'M{x-4} 48 H{x+56} V60 H{x-4}Z','#c3cbdb',4)+P(f'M{x-2.5} 55 H{x+54.5} V58.5 H{x-2.5}Z','#7c88a3',0)+L(f'M{x} 51 H{x+50}','#fff',1.8)
    b+=P('M24 222 H232','none',4)+L('M40 222 q4 -9 8 0 M46 222 q3 -7 9 -4 M206 222 q3 -10 7 0 M212 222 q5 -6 9 -3','#6f9a55',3)
    # shield on the wall
    S='M128 74 C144 86 158 88 176 88 C179 140 162 176 128 198 C94 176 77 140 80 88 C98 88 112 86 128 74Z'; I='M128 89 C141 97 152 100 164 100 C165 138 152 166 128 183 C104 166 91 138 92 100 C104 100 115 97 128 89Z'
    b+=f'<path d="{S}" fill="#000" opacity=".35" transform="translate(5 7)"/>'+P(S,'url(#gold)',4.6)+P('M176 88 C179 140 162 176 128 198 V190 C156 170 170 136 168 89Z','#8f5b1c',0,'opacity=".7"')+L('M85 92 C100 92 114 89 127 80','#fff3c8',2)+P(I,'#3f72c4',3)+P('M128 89 C141 97 152 100 164 100 C165 138 152 166 128 183Z','#264f9a',0)+P('M95 103 C97 130 104 150 114 163 C102 140 99 122 99 103Z','#9cc6ff',0)+f'<path d="{I}" fill="none" stroke="{O}" stroke-width="3"/>'
    b+=P('M114 158 V122 h-5 v-13 h8 v6 h6 v-6 h10 v6 h6 v-6 h8 v13 h-5 V158Z','url(#gold)',2.8)+P('M128 158 h14 V122 h5 v-5 h-19Z','#8f5b1c',0,'opacity=".55"')+P('M123 158 v-12 a5 5 0 0 1 10 0 v12z','#17284f',1.8)
    for x,y in((87,96),(169,96),(128,190)): b+=rivet(x,y,2.6)
    return wrap(b,*AU)
def s008():
    b=C(128,134,68,'none',25)+'<circle cx="128" cy="134" r="68" fill="none" stroke="#d9a441" stroke-width="16"/><path d="M190 106 A68 68 0 0 1 70 170" fill="none" stroke="#9c6420" stroke-width="16"/><circle cx="128" cy="134" r="62" fill="none" stroke="#6f4312" stroke-width="1.6"/><circle cx="128" cy="134" r="73" fill="none" stroke="#fbe7a8" stroke-width="1.8"/>'
    for a in range(0,360,20): b+=C(128+68*math.cos(math.radians(a)),134+68*math.sin(math.radians(a)),2,'#6f4312',0)
    for a,c in((-90,('#ffffff','#d3dbe9','#8e9ab5')),(30,BLU),(150,RED)): x,y=128+68*math.cos(math.radians(a)),134+68*math.sin(math.radians(a)); b+=C(x,y,31,'url(#gold)',4.2)+C(x,y,25,'#5b3310',2)+gem(round(x),round(y),*c,18,23,3)+L(f'M{x-8:.0f} {y-6:.0f} l6 -8','#fff',2)
    return wrap(b+star(128,134,9,'#dfeaff',.8),*AU)
def s009():
    b=sh(128,222,92,.45)
    b+=P('M44 120 C44 70 84 52 128 52 C172 52 212 70 212 120 V172 H44Z','#8e2530',4.2)+P('M128 52 C172 52 212 70 212 120 V172 H150 C160 130 150 80 128 52Z','#5d141f',0)+P('M60 110 C64 82 88 64 112 58 C92 78 84 110 84 150 H60Z','#c24a50',0)+L('M128 54 C112 84 106 120 108 160 M128 54 C146 84 152 120 150 160 M128 54 C90 66 72 100 72 150 M128 54 C168 66 186 100 186 150','#4a0f18',2)
    # back points
    b+=P('M113 116 L128 44 L143 116Z','#8f5b1c',3.4)+C(128,42,8,'#d9a441',3.6)+C(125.6,39.4,2,'#fff',0)
    F='M36 186 L22 86 L66 132 L92 72 L128 130 L164 72 L190 132 L234 86 L220 186 Q128 206 36 186Z'
    b+=P(F,'url(#gold)',4.6)
    b+=P('M92 72 L128 130 L128 196 L104 195Z','#8f5b1c',0,'opacity=".45"')+P('M164 72 L190 132 L186 191 L168 194Z','#8f5b1c',0,'opacity=".5"')+P('M234 86 L220 186 L204 189 L212 118Z','#8f5b1c',0,'opacity=".6"')+P('M22 86 L66 132 L62 190 L46 188Z','#8f5b1c',0,'opacity=".3"')
    b+=L('M27 98 L40 180 M92 82 L72 136 M164 82 L134 134 M230 98 L196 134','#fff3c8',2)
    for x,y,k in((44,150,1),(92,138,1.25),(164,138,1.25),(212,150,1)): b+=f'<g transform="translate({x} {y}) scale({k})">'+L('M0 14 C-9 8 -8 -3 0 -11 C8 -3 9 8 0 14 M0 14 V-4 M0 6 C-4 4 -5 0 -4 -3 M0 6 C4 4 5 0 4 -3','#7a4a14',1.8)+'</g>'
    for x,y,r in((22,82,9),(92,66,10),(164,66,10),(234,82,9)): b+=C(x,y,r,'#f0c965',4)+P(f'M{x+r*.7:.1f} {y-r*.3:.1f} A{r*.75:.1f} {r*.75:.1f} 0 0 1 {x-r*.2:.1f} {y+r*.72:.1f} A{r} {r} 0 0 0 {x+r*.7:.1f} {y-r*.3:.1f}Z','#a8701f',0)+C(x-r*.3,y-r*.35,r*.25,'#fff',0)
    b+=P('M32 172 Q128 196 224 172 L221 208 Q128 234 35 208Z','#e3b04c',4.6)+P('M35 200 Q128 226 221.5 200 L221 208 Q128 234 35 208Z','#8f5b1c',0)+L('M36 178 Q128 202 220 178','#fff3c8',2)+L('M36 197 Q128 222 220 197','#7a4a14',1.5)
    b+=gem(128,204,*RED,13,12,3)+gem(82,200,*BLU,9,9,2.6)+gem(174,200,*BLU,9,9,2.6)
    for x,y in((57,194),(105,203),(151,203),(199,194)): b+=C(x,y,4,'#f4efe2',2)+C(x-1.2,y-1.2,1.2,'#fff',0)
    return wrap(b+star(92,40,4,'#fff3c8')+star(206,54,3.4,'#fff3c8'),*AU)
def s010():
    b=sh(128,238,76,.5)
    for x in(70,180): b+=P(f'M{x} 50 h8 v156 h-8z','#8f5b1c',3)
    G='M82 52 H174 C176 92 152 110 139 128 C152 146 176 164 174 204 H82 C80 164 104 146 117 128 C104 110 80 92 82 52Z'
    d=f'<clipPath id="g"><path d="{G}"/></clipPath>'
    b+=P(G,'#a9c6e6',4.4); s='<rect x="128" y="50" width="60" height="160" fill="#7c9cc4" opacity=".6"/>'
    s+=P('M80 82 Q104 90 128 84 Q152 78 178 84 L140 127 H116Z','#eab24a',2.4)+P('M140 82 Q160 78 178 84 L140 127 H128Z','#b5771f',0)+L('M84 84 Q106 92 128 86 Q150 80 172 84','#ffe6a0',2)+P('M126 126 h4 v46 h-4z','#eab24a',0)+P('M76 206 C84 184 108 172 128 160 C148 172 172 184 180 206Z','#eab24a',2.4)+P('M128 160 C148 172 172 184 180 206 H140 C146 190 140 172 128 160Z','#b5771f',0)+L('M96 190 C106 182 116 176 126 166','#ffe6a0',2)
    rg=random.Random(3)
    for _ in range(26): s+=C(rg.uniform(92,166),rg.uniform(186,202),1.1,rg.choice(('#8a5717','#ffe6a0')),0)
    for _ in range(12): s+=C(rg.uniform(104,152),rg.uniform(92,106),1.1,rg.choice(('#8a5717','#ffe6a0')),0)
    for x,y in((123,140),(134,148),(122,154)): s+=C(x,y,1.3,'#eab24a',0)
    b+=f'<g clip-path="url(#g)">{s}</g>'+L('M90 62 C90 86 100 100 112 114 M90 196 C90 178 98 166 106 158','#fff',4,.85)+L('M167 64 C166 80 160 92 152 102','#e8f3ff',2,.7)+f'<path d="{G}" fill="none" stroke="{O}" stroke-width="4.4"/>'+P('M115 123 h26 v10 h-26z','url(#gold)',3)+L('M118 126 h20','#fff0bd',1.4)
    for x in(54,190):
        b+=P(f'M{x} 50 h12 v156 h-12z','url(#gold)',4)+L(f'M{x+3} 54 V202','#fff0bd',1.6)
        for y in(64,120,178): b+=P(f'M{x-4} {y} h20 v6 h-20z','#e9bf5e',2.8)
        b+=P(f'M{x+6} 84 C{x+14} 92 {x+14} 102 {x+6} 112 C{x-2} 102 {x-2} 92 {x+6} 84Z','#d9a441',2.8)+P(f'M{x+6} 138 C{x+14} 146 {x+14} 160 {x+6} 170 C{x-2} 160 {x-2} 146 {x+6} 138Z','#d9a441',2.8)
    for y,k in((26,1),(204,0)):
        b+=P(f'M42 {y+ (0 if k else 6)} H214 V{y+(20 if k else 26)} H42Z','#8f5c33',4.6)+P(f'M43.5 {y+(14 if k else 20)} H212.5 V{y+(18 if k else 24)} H43.5Z','#4a2a15',0)+L(f'M47 {y+(4 if k else 10)} H208','#d9a876',2)+L(f'M60 {y+(10 if k else 16)} H104 M116 {y+(9 if k else 15)} H160 M172 {y+(11 if k else 17)} H202','#5b3519',1.5)+P(f'M52 {y+(18 if k else -2)} H204 v9 H52Z','url(#gold)',3.6)+L(f'M58 {y+(21 if k else 1)} H196','#fff0bd',1.5)
        for x in(70,99,128,157,186): b+=C(x,y+(23 if k else 3.5),1.8,'#6f4312',0)
    return wrap(b,*AU,d)
def s012():
    out='M26 96 C32 156 88 206 154 186 C182 178 200 154 208 124 L150 74 C142 112 124 132 100 128 C74 124 56 108 46 86Z'
    d=f'<clipPath id="h"><path d="{out}"/></clipPath>'; g=sh(112,226,72,.4)+P(out,'#ead7b2',4.6)
    s=P('M22 104 C40 168 96 200 150 176 C180 164 192 146 204 126 L196 116 C178 146 156 160 124 158 C82 156 54 132 34 92Z','#c49a62',0)+P('M22 110 C38 176 96 210 156 190 C186 180 200 160 210 130 L204 128 C192 154 176 170 146 178 C96 190 50 160 28 100Z','#8d5f30',0)+L('M50 96 C62 118 82 134 104 135 C128 136 144 120 152 92','#fffaf0',3)
    for p in('M44 120 C60 142 84 154 106 156','M60 146 C78 160 98 168 118 168','M120 148 C140 146 156 136 168 120','M132 164 C154 160 172 148 184 132','M84 138 C94 144 104 146 114 146'): s+=L(p,'#93683a',1.5,.8)
    g+=f'<g clip-path="url(#h)">{s}</g><path d="{out}" fill="none" stroke="{O}" stroke-width="4.6"/>'
    def band(p,hl,eng): return P(p,'url(#gold)',3.8)+L(hl,'#fff0bd',1.8)+L(eng,'#7a4a14',1.6)
    g+=band('M76 118 L58 166 L76 177 L96 128Z','M79 124 L63 164','M85 130 L68 169 M90 131 L74 172')+band('M126 128 L142 190 L160 185 L142 116Z','M131 130 L146 185','M137 126 L153 184')
    g+=band('M20 100 L14 80 L46 70 L54 90Z','M20 84 L45 76','M22 93 L50 84')
    g+=f'<g transform="rotate(41 180 98)"><ellipse cx="180" cy="98" rx="42" ry="19" fill="url(#gold)" stroke="{O}" stroke-width="4.6"/><ellipse cx="180" cy="96" rx="33" ry="13" fill="#3a1f0c" stroke="{O}" stroke-width="3"/><path d="M150 98 A33 13 0 0 0 210 98 A40 18 0 0 1 150 98Z" fill="#8a5a2c"/><path d="M142 92 A40 17 0 0 1 190 80" fill="none" stroke="#fff3c8" stroke-width="2"/></g>'
    for x,y in((158,70),(174,78),(190,92),(204,108),(210,124)): g+=''
    # strap with tassel
    g+=L('M68 172 C78 214 128 224 150 190',O,8)+L('M68 172 C78 214 128 224 150 190','#8a3b26',4.4)+L('M70 176 C80 212 126 220 148 192','#cf7a56',1.3)+P('M100 206 h14 l4 26 h-22z','#c93a33',3.2)+P('M99 203 h16 v7 h-16z','url(#gold)',2.8)+L('M102 214 L100 229 M107 214 V230 M112 214 L114 229','#7c1b1c',1.6)
    w=''
    for r,wd,o in((32,6.5,1),(47,6,.95),(62,5,.85)): a0,a1=math.radians(-86),math.radians(-2); x0,y0,x1,y1=188+r*math.cos(a0),88+r*math.sin(a0)*.95,188+r*math.cos(a1),88+r*math.sin(a1)*.95; p=f'M{x0:.1f} {y0:.1f} A{r} {r*.95:.1f} 0 0 1 {x1:.1f} {y1:.1f}'; w+=L(p,O,wd+6)+L(p,'#f2983e',wd)+L(p,'#ffe3a4',2)
    return wrap(f'<g transform="translate(4 6) scale(.95)">{g}</g><g transform="translate(-16 14)">{w}</g>'+star(58,48,4,'#ffe9b8')+star(36,214,3,'#ffe9b8'),*CM,d)
def s013():
    body='M128 78 C146 100 190 128 190 176 C190 216 162 236 128 236 C94 236 66 216 66 176 C66 128 110 100 128 78Z'
    d=f'<clipPath id="l"><path d="{body}"/></clipPath>'; g=f'<path d="{body}" fill="#5b3217" stroke="{O}" stroke-width="5" transform="translate(7 3)"/>'+P(body,'#d79a55',4.6); s=''
    for i,x in enumerate(range(66,190,14)): s+=f'<rect x="{x}" y="70" width="14.5" height="170" fill="{("#dca25e","#cf9049","#d59854")[i%3]}"/>'
    rg=random.Random(6)
    for _ in range(34): x,y=rg.uniform(70,186),rg.uniform(110,220); s+=L(f'M{x:.0f} {y:.0f} q{rg.uniform(-2,2):.1f} 9 0 {rg.uniform(12,26):.0f}','#a86c30',1.1,.7)
    s+=P('M150 96 C184 126 196 160 186 196 C178 222 150 236 120 236 C170 226 182 160 150 96Z','#9a5f29',0,'opacity=".75"')+L('M80 176 C80 142 104 120 122 98','#ffe0ad',3)
    g+=f'<g clip-path="url(#l)">{s}</g><path d="{body}" fill="none" stroke="#7a4a20" stroke-width="2" transform="translate(12.8 16) scale(.9)"/><path d="{body}" fill="none" stroke="{O}" stroke-width="4.6"/>'
    # rose
    g+=C(128,160,25,'url(#gold)',3.6)+C(128,160,19.5,'#2c170a',2)
    for a in range(0,180,30): x,y=19*math.cos(math.radians(a)),19*math.sin(math.radians(a)); g+=L(f'M{128-x:.1f} {160-y:.1f} L{128+x:.1f} {160+y:.1f}','#c98f38',1.8)
    g+=C(128,160,11,'none',1.8,'#c98f38')+C(128,160,4,'#e9bf5e',1.5)
    # neck, frets, head, pegs
    g+=f'<g transform="rotate(-24 128 2)">'+''.join(P(f'M{128+s_*9} {y-2.5} h{s_*11} v5 h{-s_*11}z','#c98f38',2.6)+f'<ellipse cx="{128+s_*25}" cy="{y}" rx="6.5" ry="5" fill="#f2ead6" stroke="{O}" stroke-width="2.8"/>' for s_ in(1,-1) for y in(-22,-9)) +P('M117 4 L119 -34 Q128 -40 137 -34 L139 4Z','url(#wood)',4)+L('M123 -30 V0','#d9a876',1.4)+L('M128 -28 V2','#4a2a15',1.4)+'</g>'
    g+=P('M118 4 H138 L140 124 H116Z','#4d2a14',4)+P('M132 6 H136.5 L138 122 H132Z','#2c170a',0)+L('M121 10 L119 120','#9a673b',1.6)
    for y in(18,33,47,60,72,83,93,102,110): g+=L(f'M118.5 {y} H138','#e0ae4c',2)
    for x in(-5,-1.7,1.7,5): g+=L(f'M{128+x*.9} 2 L{128+x*1.5} 204','#fff3d6',1.1)
    g+=P('M102 200 H154 L150 211 H106Z','#4d2a14',3.4)+L('M107 203 H149','#9a673b',1.5)
    for x in(-7.5,-2.5,2.5,7.5): g+=C(128+x,205,1.5,'#f2ead6',0)
    def note(x,y,k):
        a='M-10 26 V-16 L20 -24 V18'; return f'<g transform="translate({x} {y}) scale({k})">'+L(a,O,12)+f'<ellipse cx="-17" cy="28" rx="13.5" ry="10.5" fill="{O}" transform="rotate(-18 -17 28)"/><ellipse cx="13" cy="20" rx="13.5" ry="10.5" fill="{O}" transform="rotate(-18 13 20)"/>'+L(a,'#7fd07a',5.5)+L('M-10 -13 L20 -21','#7fd07a',8)+'<ellipse cx="-17" cy="28" rx="9" ry="6.5" fill="#7fd07a" transform="rotate(-18 -17 28)"/><ellipse cx="13" cy="20" rx="9" ry="6.5" fill="#7fd07a" transform="rotate(-18 13 20)"/>'+L('M-10 -15 L19 -23 M-22 26 q3 -4 8 -3 M8 18 q3 -4 8 -3','#dcffd2',1.8)+'</g>'
    b=sh(112,236,76,.35)+f'<g transform="translate(4 34) rotate(33 128 128) scale(.87)">{g}</g>'+note(208,126,.88)
    for x,y,s in((96,34,3.4),(36,112,3),(62,62,3.6),(206,206,2.6)): b+=star(x,y,s,'#d8ffce')
    return wrap(b,*CM,d)
def s015():
    b=sh(128,238,84,.5)+P('M56 48 H200 V210 H56Z','#eedcb2',4.6); rg=random.Random(5)
    b+=P('M174 50 H198 V208 H174Z','#c9ab74',0)+P('M58 50 H66 V208 H58Z','#fff6de',0)+P('M58 62 H198 V74 H58Z','#c4a56e',0,'opacity=".8"')
    for _ in range(16): x,y=rg.uniform(66,190),rg.uniform(80,196); b+=C(x,y,rg.uniform(1,3.2),'#c9ab74',0)
    b+=P('M200 112 l-8 4 l8 5z M56 148 l7 3 l-7 5z','#47296f',3)
    b+=L('M70 82 H186 V196 H70Z','#a87a3c',1.6,.8)
    b+=P('M78 92 h16 v17 h-16z','#8a3fb0',2.2)+P('M86 95 l5 5.5 l-5 5.5 l-5 -5.5z','#f6d98a',0)
    for y,a,z in((95,100,178),(105,100,170),(117,78,178),(128,78,174),(139,78,178),(150,78,112),(161,78,104)):
        x=a
        while x<z-4: w=min(rg.uniform(7,18),z-x); b+=L(f'M{x:.0f} {y} q{w/4:.1f} -2 {w/2:.1f} 0 t{w/2:.1f} 0','#6a4424',2.3); x+=w+4.5
    # rolls
    for y in(24,194):
        b+=P(f'M36 {y+4} h12 v20 h-12z','url(#wood)',3.6)+P(f'M208 {y+4} h12 v20 h-12z','url(#wood)',3.6)+C(30,y+14,9,'url(#gold)',3.8)+C(226,y+14,9,'url(#gold)',3.8)+C(27,y+11,2.2,'#fff3c8',0)+C(223,y+11,2.2,'#fff3c8',0)
        b+=P(f'M50 {y} H206 Q214 {y+14} 206 {y+28} H50 Q42 {y+14} 50 {y}Z','#f4e5c0',4.6)+P(f'M48 {y+19} H208 Q208 {y+24} 205 {y+26} H51 Q48 {y+24} 48 {y+19}Z','#b8955a',0)+L(f'M54 {y+6} H200','#fffdf2',3)+L(f'M60 {y+13} H120 M134 {y+14} H192','#cdb07a',1.6)
    # ribbon and seal
    b+=P('M122 176 L102 238 L120 230 L130 244 L142 184Z','#8a3fb0',3.8)+P('M164 176 L184 238 L166 230 L156 244 L144 184Z','#6a2b8c',3.8)+L('M124 186 L110 229 M163 186 L176 229','#c98be8',1.8)
    cx,cy=143,170; n=14; w='M'+' '.join((f'Q{cx+41*math.cos(2*math.pi*(i-.5)/n):.1f} {cy+41*math.sin(2*math.pi*(i-.5)/n):.1f} ' if i else '')+f'{cx+34*math.cos(2*math.pi*i/n):.1f} {cy+34*math.sin(2*math.pi*i/n):.1f}' for i in range(n+1))+'Z'
    b+=P(w,'#a548cc',4.4)+P('M168 146 A35 35 0 0 1 118 194 A44 44 0 0 0 168 146Z','#6a2489',0)+C(cx,cy,26,'#8d36b3',2.4,'#53186f')+L('M113 160 A32 32 0 0 1 134 139','#eab8ff',3)
    b+=P('M126 184 L122 156 L133 166 L143 148 L153 166 L164 156 L160 184Z','url(#gold)',3)+P('M143 148 L153 166 L164 156 L160 184 H143Z','#8f5b1c',0,'opacity=".5"')+L('M127 179 H159','#7a4a14',1.8)
    for x,y in((122,154),(143,146),(164,154)): b+=C(x,y,2.8,'#f6d98a',1.8)
    return wrap(b+star(40,80,3.6,'#f0dcff')+star(218,92,4.2,'#f0dcff')+star(224,170,3,'#f0dcff'),*UL)
def sbal():
    b=sh(128,236,66,.5)
    def pan(x):
        o=''
        for dx in(-34,0,34):
            n=9
            for k in range(n): t=(k+.5)/n; o+=f'<ellipse cx="{x+dx*t:.1f}" cy="{82+62*t:.1f}" rx="2.6" ry="4" fill="none" stroke="{O}" stroke-width="3.6"/>'
            for k in range(n): t=(k+.5)/n; o+=f'<ellipse cx="{x+dx*t:.1f}" cy="{82+62*t:.1f}" rx="2.4" ry="3.8" fill="none" stroke="#e0ae4c" stroke-width="1.5"/>'
        o+=C(x,80,5.5,'url(#gold)',3)+f'<ellipse cx="{x}" cy="146" rx="42" ry="8" fill="#6f4312" stroke="{O}" stroke-width="4"/><ellipse cx="{x}" cy="145" rx="36" ry="5" fill="#a8701f"/>'
        o+=P(f'M{x-42} 147 C{x-36} 178 {x+36} 178 {x+42} 147 C{x+30} 156 {x-30} 156 {x-42} 147Z','url(#gold)',4.2)+P(f'M{x+42} 147 C{x+36} 178 {x-6} 178 {x-16} 170 C{x+12} 170 {x+30} 160 {x+42} 147Z','#8f5b1c',0,'opacity=".6"')+L(f'M{x-35} 155 C{x-28} 166 {x-16} 169 {x-8} 170','#fff3c8',2)
        return o
    b+=P('M78 234 C78 222 96 218 110 212 H146 C160 218 178 222 178 234Z','url(#gold)',4.6)+P('M146 212 C160 218 178 222 178 234 H140Z','#8f5b1c',0,'opacity=".6"')+L('M88 229 C94 223 106 220 114 216','#fff3c8',2)+P('M104 204 h48 v10 h-48z','#e3b04c',3.8)+L('M108 207.5 h38','#fff3c8',1.6)
    b+=P('M120 64 H136 L139 204 H117Z','url(#gold)',4.4)+P('M130 66 H134 L137 202 H130Z','#8f5b1c',0)+L('M123.5 70 L121 200','#fff3c8',2)
    for y in(100,150): b+=P(f'M112 {y} h32 v9 h-32z','#e9bf5e',3.6)+L(f'M116 {y+3} h22','#fff3c8',1.5)
    b+=P('M128 116 C138 122 138 136 128 142 C118 136 118 122 128 116Z','#d9a441',3)+gem(128,129,*BLU,5,8,2)
    b+=pan(56)+pan(200)
    BM='M36 76 C50 82 62 76 76 68 C96 58 112 56 128 56 C144 56 160 58 180 68 C194 76 206 82 220 76 C226 70 234 76 230 83 C216 96 196 90 180 80 C164 72 146 70 128 70 C110 70 92 72 76 80 C60 90 40 96 26 83 C22 76 30 70 36 76Z'
    b+=P(BM,'url(#gold)',4.4)+L('M40 82 C54 86 68 78 80 71 C98 62 112 60 126 60 M140 60 C156 61 170 66 180 72','#fff3c8',1.9)+L('M88 74 q6 -5 12 -5 M156 69 q6 0 12 5','#7a4a14',1.6)
    b+=P('M108 50 C100 40 104 30 114 30 C120 22 136 22 142 30 C152 30 156 40 148 50 C142 62 114 62 108 50Z','url(#gold)',4)+gem(128,40,*BLU,14,17,3.2)+L('M120 38 l6 -9','#fff',2)
    return wrap(b+star(40,40,4,'#fff3c8')+star(216,44,3.4,'#fff3c8')+star(98,196,0,'#fff'),*AU)
def satk():
    s=f'<g transform="translate(107 130) scale(.96) rotate(42) translate(-128 -128)">{sword(BLU,("#3f5f9a","#20365f","#a9c4ee"))}</g>'; t=f'<g transform="translate(149 130) scale(.96) rotate(-42) translate(-128 -128)">{sword(RED)}</g>'
    b=sh(128,236,70,.35)+t+s; x,y=128,106
    sp=''
    for i in range(12): a=i*math.pi/6+.13; r=36 if i%2==0 else 22; sp+=f'L{x+r*math.cos(a):.1f} {y+r*math.sin(a):.1f} L{x+12*math.cos(a+math.pi/12):.1f} {y+12*math.sin(a+math.pi/12):.1f} '
    b+=P('M'+sp[1:]+'Z','#ffb347',2.6,s='#7a3510')+P('M'+sp[1:]+'Z','#fff3c0',0,f'transform="translate({x} {y}) scale(.55) translate({-x} {-y})"')
    for dx,dy,r in((-44,-22,2.6),(40,-30,2.2),(-30,-48,1.8),(28,-54,2.4),(52,-4,1.8),(-56,4,1.8)): b+=C(x+dx,y+dy,r,'#ffd27a',0)
    return wrap(b,*AU)
def sdef():
    b=sh(128,238,70,.5)
    # plume of separate feathers
    for i in range(9):
        a=math.radians(-118+i*19); l=70-abs(i-4)*2.0; b+=feather(140,54,a,l,21,('#d9483f','#8f2023','#f59a86'),3)
    H='M128 42 C178 42 202 78 202 120 L196 190 C180 212 152 224 128 230 C104 224 76 212 60 190 L54 120 C54 78 78 42 128 42Z'
    b+=P(H,'#cfd7e5',4.8)+P('M128 42 C178 42 202 78 202 120 L196 190 C180 212 152 224 128 230Z','#8c99b4',0)+P('M176 62 C194 78 202 98 202 120 L196 190 C192 196 186 201 180 205 L186 122 C186 96 184 78 176 62Z','#67748f',0)+P('M58 118 C60 88 76 60 104 50 C86 68 76 92 76 120 L79 196 C72 192 66 189 62 184Z','#f8fbff',0)
    b+=L('M92 58 C84 72 80 88 80 104 M164 58 C172 72 176 88 176 104','#5d6880',1.8)+L('M88 82 l8 5 M166 90 l-7 6 M92 200 l6 -7 M160 204 l8 -9','#4b5772',1.7)
    b+=f'<path d="{H}" fill="none" stroke="{O}" stroke-width="4.8"/>'
    V='M66 118 C88 106 110 108 124 118 V140 C108 148 88 148 70 142Z'
    for s in(1,-1): b+=f'<g transform="translate({0 if s>0 else 256} 0) scale({s} 1)">'+P(V,'#0d0a14',4)+L('M76 138 C90 142 106 142 119 136','#3a4a72',2)+'</g>'
    b+=P('M54 110 C78 88 108 90 128 102 C148 90 178 88 202 110 L201 122 C178 102 148 104 128 116 C108 104 78 102 55 122Z','url(#gold)',3.8)+L('M62 107 C84 94 108 96 124 104 M134 104 C150 96 172 95 192 106','#fff3c8',1.8)
    b+=P('M120 40 h16 l2 64 l-4 92 l-6 10 l-6 -10 l-4 -92z','url(#gold)',3.8)+P('M129 42 h6 l2 62 l-4 90 l-4 8z','#8f5b1c',0,'opacity=".6"')+L('M122.5 46 L121 102 L124 190','#fff3c8',1.8)
    for y in(56,72,88,136,152,168): b+=C(128,y,2.3,'#7a4a14',0)
    for x in(82,96,110,146,160,174):
        for y in(162,177,192):
            if abs(x-128)+ (y-162)*.45<50: b+=f'<rect x="{x-2.2}" y="{y-5}" width="4.4" height="10" rx="2.2" fill="#17121f"/>'
    b+=P('M59 184 C78 206 104 218 128 223 C152 218 178 206 197 184 L195 198 C178 216 152 228 128 234 C104 228 78 216 61 198Z','url(#gold)',3.8)+L('M66 196 C84 212 106 221 126 226','#fff3c8',1.7)
    for x,y in((72,200),(90,212),(109,221),(147,221),(166,212),(184,200)): b+=rivet(x,y,2.4)
    b+=gem(128,106,*BLU,8,10,2.6)
    b=f'<g transform="translate(13 20) scale(.90)">{b}</g>'; return wrap(b+star(44,60,4,'#dfeaff')+star(220,150,3.2,'#dfeaff'),*AU)
RC=('#3f8a68','#22553f','#102c22'); SM=('#6c7690','#3e465e','#1c2031')
def drop(x,y,k): return f'<g transform="translate({x} {y}) scale({k})">'+P('M0 -62 C18 -34 40 -10 40 18 C40 44 22 60 0 60 C-22 60 -40 44 -40 18 C-40 -10 -18 -34 0 -62Z','#3f9be8',4.6/k)+P('M0 -62 C18 -34 40 -10 40 18 C40 44 22 60 0 60 C18 44 24 10 0 -62Z','#1f62b4',0)+P('M-28 14 C-28 -2 -18 -16 -10 -28 C-14 -6 -20 8 -18 32 C-25 28 -28 22 -28 14Z','#bfe6ff',0)+C(-12,40,5,'#bfe6ff',0)+'</g>'
def s016():
    b=sh(128,236,86,.5)+P('M104 176 H152 L160 222 H96Z','#96a2b9',4.4)+P('M128 176 H152 L160 222 H128Z','#66728d',0)+P('M82 220 H174 V236 H82Z','#b1bbcd',4.4)+P('M84 230 H172 V234 H84Z','#66728d',0)
    b+=P('M34 138 H222 C218 170 180 188 128 188 C76 188 38 170 34 138Z','#a9b4c8',4.6)+P('M222 138 C218 170 180 188 128 188 C160 180 184 166 190 138Z','#66728d',0)+L('M46 152 C54 168 78 178 104 181','#eef2fa',2.4)
    b+=f'<ellipse cx="128" cy="138" rx="95" ry="19" fill="#c8d1e1" stroke="{O}" stroke-width="4.6"/><ellipse cx="128" cy="138" rx="82" ry="13.5" fill="#1f62b4" stroke="{O}" stroke-width="3"/><ellipse cx="128" cy="140" rx="66" ry="8.5" fill="#3f9be8"/><ellipse cx="128" cy="140" rx="38" ry="4.6" fill="#bfe6ff"/>'
    for x in(66,97,128,159,190): b+=gem(x,165-abs(x-128)*.09,*BLU,5,7,2)
    for s_ in(1,-1): b+=f'<g transform="translate({0 if s_>0 else 256} 0) scale({s_} 1)">'+L('M140 112 C150 84 176 76 184 124',O,11)+L('M140 112 C150 84 176 76 184 124','#3f9be8',6.5)+L('M142 110 C152 86 172 80 182 116','#d5f0ff',2)+'</g>'
    b+=drop(128,72,.84)
    for x,y,r in((84,64,5),(174,58,4),(64,98,3.4),(196,92,4)): b+=C(x,y,r,'#7cc4f7',2.4)
    return wrap(b+star(50,50,4,'#d5f0ff')+star(208,42,4.4,'#d5f0ff'),*RC)
def leaf2(x,y,a,l,k=1): return f'<g transform="translate({x} {y}) rotate({a}) scale({k})">'+P(f'M0 0 C{l*.25:.0f} {-l*.42:.0f} {l*.75:.0f} {-l*.40:.0f} {l} 0 C{l*.75:.0f} {l*.40:.0f} {l*.25:.0f} {l*.42:.0f} 0 0Z','#79c95f',3.6)+P(f'M0 0 H{l} C{l*.75:.0f} {l*.40:.0f} {l*.25:.0f} {l*.42:.0f} 0 0Z','#3f8a3c',0)+L(f'M4 0 H{l*.86:.0f} M{l*.3:.0f} 0 l{l*.14:.0f} {-l*.17:.0f} M{l*.52:.0f} 0 l{l*.14:.0f} {-l*.15:.0f} M{l*.3:.0f} 0 l{l*.14:.0f} {l*.17:.0f} M{l*.52:.0f} 0 l{l*.14:.0f} {l*.15:.0f}','#d5f5b5',1.5)+'</g>'
def s017():
    H='M128 214 C66 172 38 138 38 102 C38 72 60 54 84 54 C104 54 120 64 128 82 C136 64 152 54 172 54 C196 54 218 72 218 102 C218 138 190 172 128 214Z'
    b=sh(128,232,64,.45)
    for s_ in(1,-1): b+=f'<g transform="translate({0 if s_>0 else 256} 0) scale({s_} 1)">'+leaf2(150,206,-8,66)+leaf2(146,212,-44,54)+leaf2(140,214,24,48)+'</g>'
    b+=P(H,'#d9483f',4.8)+P('M218 102 C218 138 190 172 128 214 V190 C172 158 196 130 196 98 C196 78 188 64 178 54.5 C202 56 218 74 218 102Z','#8f2023',0)+P('M52 104 C52 80 68 66 86 66 C74 74 66 88 66 106 C66 120 72 134 82 146 C62 130 52 116 52 104Z','#f9a697',0)+C(98,76,5,'#ffe0d8',0)
    b+=L('M92 176 C108 190 118 198 126 204','#f07a68',2.4,.8)+f'<path d="{H}" fill="none" stroke="{O}" stroke-width="4.8"/>'
    b+=L('M128 82 C126 62 130 46 140 34',O,8)+L('M128 82 C126 62 130 46 140 34','#5aa54c',4)+leaf2(138,38,-24,46)+leaf2(130,52,-152,40)
    return wrap(b+star(42,46,4.4,'#d8ffce')+star(222,42,3.6,'#d8ffce')+star(206,182,3,'#d8ffce'),*RC)
def s018():
    b='<path d="M0 206 C60 192 196 192 256 206 V256 H0Z" fill="#14352a"/>'+sh(128,222,92,.5)
    for x,y,k,a in((52,214,1.1,-8),(80,226,1.0,10),(112,232,.95,0),(146,232,1.0,14),(178,226,1.05,-10),(206,214,1.1,8)): b+=f'<g transform="translate({x} {y}) rotate({a}) scale({k})">'+P('M-17 5 C-18 -8 -8 -13 2 -12 C13 -12 18 -4 17 6 C10 12 -10 12 -17 5Z','#8c98b0',3.6)+P('M17 6 C10 12 -10 12 -17 5 C-4 8 8 6 12 -6 C16 -3 18 1 17 6Z','#5b667f',0)+L('M-10 -5 C-7 -8 -3 -9 1 -9','#dfe6f2',2)+'</g>'
    def log(x1,y1,x2,y2):
        a=math.degrees(math.atan2(y2-y1,x2-x1)); l=math.hypot(x2-x1,y2-y1); return f'<g transform="translate({x1} {y1}) rotate({a:.1f})">'+P(f'M0 -12 H{l:.0f} V12 H0Z','#8f5c33',4.4)+P(f'M2 4 H{l:.0f} V10 H2Z','#4a2a15',0)+L(f'M8 -7 H{l*.6:.0f} M{l*.3:.0f} 0 H{l*.8:.0f}','#c9935d',1.8)+f'<ellipse cx="0" cy="0" rx="7" ry="12" fill="#d9a876" stroke="{O}" stroke-width="4"/><ellipse cx="0" cy="0" rx="3.2" ry="6.4" fill="none" stroke="#8f5c33" stroke-width="2"/></g>'
    b+=log(60,206,176,176)+log(196,206,80,176)
    F='M128 190 C84 190 66 160 74 130 C80 108 96 100 94 74 C110 82 116 94 116 106 C124 84 120 52 138 26 C142 58 176 78 182 114 C186 110 188 104 188 98 C202 130 196 190 128 190Z'
    b+=f'<path d="{F}" fill="none" stroke="#ff9a3a" stroke-width="16" opacity=".22"/>'+P(F,'#f2702a',4.8)+P('M128 188 C98 188 84 166 92 142 C98 126 110 120 110 102 C124 112 126 122 126 132 C134 114 134 94 138 74 C148 96 168 112 168 142 C168 170 154 188 128 188Z','#ffb02e',0)+P('M130 187 C112 187 102 172 108 156 C112 146 120 142 122 128 C134 136 136 146 137 152 C142 146 144 138 144 130 C154 142 158 156 154 168 C150 180 142 187 130 187Z','#fff0a8',0)
    b+=L('M92 86 C98 100 84 112 80 130','#ffc27a',2.4)
    for x,y,r in((98,48,3.4),(166,44,3),(184,70,2.6),(76,76,2.4),(150,18,2.2),(112,26,2.2)): b+=C(x,y,r,'#ffc46a',0)
    return wrap(b+star(40,52,4.4,'#e9f6ff')+star(214,46,3.8,'#e9f6ff')+star(34,116,2.8,'#e9f6ff')+star(224,122,3,'#e9f6ff'),*RC)
def crown(x,y,k,c1='url(#gold)'):
    return f'<g transform="translate({x} {y}) scale({k})">'+P('M-44 22 L-54 -22 L-28 -2 L-15 -32 L0 -6 L15 -32 L28 -2 L54 -22 L44 22Z',c1,4.4/k)+P('M15 -32 L28 -2 L54 -22 L44 22 H0 V-6Z','#8f5b1c',0,'opacity=".5"')+P('M-46 20 H46 L43 36 H-43Z','#e9bf5e',4/k)+gem(0,28,*RED,7,7,2.2/k)+gem(-25,28,*BLU,5,6,2/k)+gem(25,28,*BLU,5,6,2/k)+''.join(C(a,b_,5.5,'#f0c965',3/k) for a,b_ in((-54,-24),(-15,-34),(15,-34),(54,-24)))+L('M-46 -14 L-40 16 M-16 -24 L-26 2','#fff3c8',2)+'</g>'
def shieldp(x,y,k,f,f2,em=''):
    S='M0 -72 C18 -60 38 -56 58 -56 C62 4 42 48 0 74 C-42 48 -62 4 -58 -56 C-38 -56 -18 -60 0 -72Z'; I='M0 -56 C16 -47 32 -43 46 -43 C48 3 32 38 0 58 C-32 38 -48 3 -46 -43 C-32 -43 -16 -47 0 -56Z'
    return f'<g transform="translate({x} {y}) scale({k})">'+P(S,'url(#gold)',4.6/k)+P('M58 -56 C62 4 42 48 0 74 V62 C34 40 50 4 48 -56Z','#8f5b1c',0,'opacity=".7"')+L('M-52 -51 C-36 -52 -18 -55 -2 -66','#fff3c8',2.4)+P(I,f,3/k)+P('M0 -56 C16 -47 32 -43 46 -43 C48 3 32 38 0 58Z',f2,0)+em+f'<path d="{I}" fill="none" stroke="{O}" stroke-width="{3/k:.1f}"/></g>'
def spear(x,y,a,l,pen=''):
    return f'<g transform="translate({x} {y}) rotate({a})">'+P(f'M-4.5 0 h9 v{l} h-9z','url(#wood)',3.6)+L(f'M-1.8 6 V{l-6}','#d9a876',1.4)+pen+P('M-10 -4 h20 v9 h-20z','url(#gold)',3.2)+P('M0 -48 C11 -32 15 -20 9 -4 H-9 C-15 -20 -11 -32 0 -48Z','#dfe5f0',3.8)+P('M0 -46 C10 -31 13 -20 8 -5 H0Z','#8f9bb4',0)+L('M0 -40 V-6','#5d6880',1.5)+'</g>'
def pen(c,c2,s_=1): return f'<g transform="scale({s_} 1)">'+P('M5 10 C24 4 34 18 58 10 L48 26 L58 42 C34 50 24 36 5 42Z',c,3.6)+P('M5 30 C24 26 34 38 53 34 L58 42 C34 50 24 36 5 42Z',c2,0)+L('M9 15 C24 11 34 23 49 17','#fff3c8',1.8)+'</g>'
def tguard():
    em=P('M-15 34 V0 h-5 v-13 h8 v6 h7 v-6 h10 v6 h7 v-6 h8 v13 h-5 V34Z','url(#gold)',2.8)+P('M-5 34 v-12 a5 5 0 0 1 10 0 v12z','#17284f',1.8)
    return wrap(sh(128,236,78,.5)+spear(72,64,-17,178)+spear(184,64,17,178)+shieldp(128,140,1.22,'#3f72c4','#264f9a',em)+star(40,52,4,'#eef3ff')+star(128,32,4.4,'#eef3ff')+star(216,52,4,'#eef3ff'),*SM)
def tknight():
    b=sh(128,238,80,.5)
    N='M70 220 C62 174 74 146 98 124 C86 128 70 138 56 142 C42 144 32 132 36 120 C48 100 60 76 84 60 C88 50 88 38 84 26 C98 30 108 38 114 48 C160 46 204 84 206 150 C208 182 200 202 190 220Z'
    b+=P('M114 48 C122 30 142 22 158 28 C154 34 152 40 154 46 C172 40 192 50 200 64 C192 64 188 70 190 76 C208 78 222 96 222 114 C214 110 208 114 208 120 C222 132 228 156 218 174 C214 166 206 166 202 172 C206 190 202 208 190 220 C206 150 176 70 114 48Z','#7a3a26',4.4)+L('M132 36 C150 40 168 52 178 64 M172 56 C190 70 200 88 204 104 M196 88 C210 108 214 130 210 150','#c98a62',2.6)
    b+=P(N,'#dfe5f0',4.8)+P('M114 48 C160 46 204 84 206 150 C208 182 200 202 190 220 H128 C150 180 150 120 114 48Z','#98a5c0',0)+P('M70 220 C62 174 74 146 98 124 C96 150 88 180 96 220Z','#fff',0)
    b+=P('M98 124 C112 122 126 114 132 100 C130 122 116 138 98 142Z','#77849f',0)+L('M98 124 C112 122 126 114 132 100',O,3.4)+P('M88 82 C94 76 104 78 106 84 C100 90 92 90 88 82Z','#1a1222',2.4)+C(95,82,1.8,'#fff',0)+C(46,124,3,O,0)+L('M40 136 C50 134 58 130 64 126',O,2.8)
    b+=L('M84 60 L60 134 M64 92 C90 104 116 100 140 86 M140 86 C150 76 148 58 138 52',O,9)+L('M84 60 L60 134 M64 92 C90 104 116 100 140 86 M140 86 C150 76 148 58 138 52','#a9463a',5)+C(66,94,5.5,'url(#gold)',2.6)+C(140,86,6.5,'url(#gold)',2.8)
    b+=P('M72 190 C106 204 156 204 199 184 L192 220 H70Z','#3f72c4',4)+P('M146 200 C166 198 184 192 199 184 L192 220 H146Z','#264f9a',0)+L('M74 197 C106 210 156 210 196 192','#e0ae4c',3.4)+gem(128,210,*RED,7,8,2.4)+f'<path d="{N}" fill="none" stroke="{O}" stroke-width="4.8"/>'+P('M62 220 H200 V234 H62Z','url(#gold)',4.2)+L('M68 224 H190','#fff3c8',2)
    return wrap(b+star(38,58,4.4,'#eef3ff')+star(50,188,3.4,'#eef3ff')+star(226,40,3.4,'#eef3ff'),*SM)
def tpriest():
    b=sh(128,238,86,.5)
    st='<g transform="rotate(28 128 128)">'+P('M123 66 h10 v186 h-10z','url(#wood)',4)+L('M126 72 V248','#d9a876',1.6)
    for y in(78,150): st+=P(f'M118 {y} h20 v8 h-20z','url(#gold)',3)
    st+=C(128,38,33,'url(#gold)',4.4)+C(128,38,23,'#2a3142',3.4)+'<g transform="rotate(-28 128 38)">'+P('M121 20 h14 v11 h11 v14 h-11 v11 h-14 v-11 h-11 v-14 h11z','#8be08a',3.2)+P('M128 20 h7 v11 h11 v14 h-11 v11 h-7z','#3f9a4c',0)+'</g>'+L('M104 28 A27 27 0 0 1 122 12','#fff3c8',2.4)+'</g>'
    b+=st
    def page(s_): return f'<g transform="translate({0 if s_>0 else 256} 0) scale({s_} 1)">'+P('M128 148 C150 130 186 128 222 138 V214 C186 204 150 206 128 222Z','#f6e9c8',4)+P('M128 148 C136 142 144 138 154 135 V209 C144 211 136 215 128 222Z','#cdb07a',0,'opacity=".7"')+''.join(L(f'M164 {y} C180 {y-3} 198 {y-2} 212 {y+1}','#9a7447',2.6) for y in(152,164,176,188))+'</g>'
    b+=P('M24 146 C60 134 104 138 128 156 C152 138 196 134 232 146 V226 C196 214 152 216 128 234 C104 216 60 214 24 226Z','#8e2530',4.6)+P('M24 218 C60 206 104 208 128 226 C152 208 196 206 232 218 V226 C196 214 152 216 128 234 C104 216 60 214 24 226Z','#5d141f',0)+page(-1)+page(1)+L('M128 148 V224',O,3)+P('M120 150 h12 v84 l-6 -8 l-6 8z','#3f9a4c',3)
    return wrap(b+star(44,60,4.6,'#dcffd2')+star(84,106,3.4,'#dcffd2')+star(224,100,3.6,'#dcffd2'),*SM)
def s019():
    em=crown(0,-4,.62)
    ring=''.join(L(f'M{128+104*math.cos(a):.1f} {128+104*math.sin(a):.1f} L{128+92*math.cos(a):.1f} {128+92*math.sin(a):.1f}','#ffe9a8',3) for a in [i*math.pi/12 for i in range(24)])
    b=C(128,128,104,'none',9)+f'<circle cx="128" cy="128" r="104" fill="none" stroke="#e0ae4c" stroke-width="4"/><circle cx="128" cy="128" r="90" fill="none" stroke="#e0ae4c" stroke-width="2"/>'+ring+shieldp(128,130,1.14,'#a9363a','#6a1c22',em)
    return wrap(b,*SM)
def s020():
    b='<ellipse cx="128" cy="190" rx="106" ry="36" fill="#e0ae4c" opacity=".20"/>'
    for rx,ry,w,c in((104,35,9,O),(104,35,4.4,'#ffd05e'),(84,27,5,O),(84,27,2.4,'#ffe9a8')): b+=f'<ellipse cx="128" cy="190" rx="{rx}" ry="{ry}" fill="none" stroke="{c}" stroke-width="{w}"/>'
    for i in range(12): a=i*math.pi/6; b+=P(f'M{128+94*math.cos(a):.1f} {190+31*math.sin(a)-5:.1f} l4.5 5 l-4.5 5 l-4.5 -5z','#fff3c8',1.8)
    st=[(128+72*math.cos(math.radians(a)),190+23*math.sin(math.radians(a))) for a in(-90,54,198,-18,126)]; b+=L('M'+' L'.join(f'{x:.1f} {y:.1f}' for x,y in st)+'Z','#ffd05e',2.6)
    b+='<path d="M70 186 L92 20 H164 L186 186 Q128 210 70 186Z" fill="#ffe7a0" opacity=".26"/>'
    # hourglass over the circle: longer service, sooner return
    G='M96 62 H160 C160 90 144 102 135 114 C144 126 160 138 160 166 H96 C96 138 112 126 121 114 C112 102 96 90 96 62Z'
    b+=P(G,'#cfe2fa',4.4)+P('M103 82 H153 C150 94 140 102 134 110 H122 C116 102 106 94 103 82Z','#eab24a',0)+P('M128 82 H153 C150 94 140 102 134 110 H128Z','#b5771f',0)+P('M101 163 C104 148 116 142 128 136 C140 142 152 148 155 163Z','#eab24a',0)+P('M128 136 C140 142 152 148 155 163 H128Z','#b5771f',0)+L('M128 108 V140','#eab24a',3.4)+L('M103 70 C104 86 112 96 119 104','#fff',3)+f'<path d="{G}" fill="none" stroke="{O}" stroke-width="4.4"/>'
    for y in(48,164): b+=P(f'M84 {y} H172 V{y+16} H84Z','url(#gold)',4.2)+L(f'M89 {y+4} H166','#fff3c8',1.8)+gem(128,y+8,*RED,6,5.5,2)
    for s_ in(1,-1): b+=f'<g transform="translate({0 if s_>0 else 256} 0) scale({s_} 1)">'+P('M206 112 V76 H194 L214 48 L234 76 H222 V112Z','#8be08a',3.8)+P('M214 48 L234 76 H222 V112 H214Z','#3f9a4c',0)+'</g>'
    return wrap(b+star(62,142,4,'#fff3c8')+star(198,142,4,'#fff3c8'),*SM)
def helm(x,y,k,c):
    return f'<g transform="translate({x} {y}) scale({k})">'+P('M-4 -50 C-2 -72 26 -82 46 -66 C36 -64 30 -58 30 -48Z',c,4.2/k)+P('M0 -54 C30 -54 44 -32 44 -6 L40 34 C28 48 14 54 0 58 C-14 54 -28 48 -40 34 L-44 -6 C-44 -32 -30 -54 0 -54Z','#cfd7e5',4.4/k)+P('M0 -54 C30 -54 44 -32 44 -6 L40 34 C28 48 14 54 0 58Z','#8c99b4',0)+P('M-36 -8 C-24 -16 -12 -14 -4 -8 V6 C-14 12 -26 11 -33 8Z M36 -8 C24 -16 12 -14 4 -8 V6 C14 12 26 11 33 8Z','#0d0a14',3/k)+P('M-5 -54 h10 l1 50 l-3 44 h-6 l-3 -44z','url(#gold)',3/k)+''.join(L(f'M{s_*a} 20 v9 M{s_*a} 34 v6',O,3) for s_ in(1,-1) for a in(14,23,31))+L('M-34 -18 C-32 -34 -22 -44 -12 -46','#fff',3)+'</g>'
def s021():
    b=sh(128,236,98,.5)+spear(38,76,-7,170)+spear(218,76,7,170)
    b+=helm(74,126,.92,'#3f72c4')+helm(182,126,.92,'#3f72c4')+P('M58 236 C60 196 92 184 128 184 C164 184 196 196 198 236Z','#a9363a',4.6)+P('M128 184 C164 184 196 196 198 236 H128Z','#6a1c22',0)+helm(128,140,1.22,'#d9483f')
    b+=C(206,52,27,'#2c8a46',4.4)+P('M201 37 h10 v10 h10 v10 h-10 v10 h-10 v-10 h-10 v-10 h10z','#eaffdf',2.6)
    return wrap(b+star(58,44,4,'#eef3ff')+star(112,42,3.4,'#eef3ff'),*SM)
def s022():
    b=sh(128,238,104,.5)
    b+=spear(56,62,-15,186,pen('#3f72c4','#264f9a',-1))+spear(200,62,15,186,pen('#3f9a4c','#24622f'))
    em1=P('M-10 30 V-2 h-4 v-12 h7 v5 h5 v-5 h5 v5 h5 v-5 h7 v12 h-4 V30Z','url(#gold)',3)
    em3=P('M-7 -28 h14 v18 h18 v14 h-18 v30 h-14 v-30 h-18 v-14 h18z','#eaffdf',3)
    em2=''.join(f'<g transform="rotate({a}) translate(0 2)">'+P('M-4 20 V-28 L0 -38 L4 -28 V20Z','#dfe5f0',2.4)+P('M-12 18 h24 v6 h-24z','url(#gold)',2.2)+P('M-2.5 24 h5 v11 h-5z','#7a4a26',2)+'</g>' for a in(38,-38))
    b+=shieldp(62,172,.74,'#3f72c4','#264f9a',em1)+shieldp(194,172,.74,'#3f9a4c','#24622f',em3)+shieldp(128,164,.98,'#a9363a','#6a1c22',em2)+crown(128,58,.98)
    return wrap(b+star(128,14,0,'#fff')+star(34,36,3.6,'#fff3c8')+star(222,36,3.6,'#fff3c8'),*SM)
ALL={'SK_LRD_001':s001,'SK_LRD_002':s002,'SK_LRD_003':s003,'SK_LRD_004':banner,'SK_LRD_005':s005,'SK_LRD_006':s006,'SK_LRD_007':s007,'SK_LRD_008':s008,'SK_LRD_009':s009,'SK_LRD_010':s010,'SK_LRD_011':bolt,'SK_LRD_012':s012,'SK_LRD_013':s013,'SK_LRD_014':ret,'SK_LRD_015':s015,'spec_balanced':sbal,'spec_attack':satk,'spec_defense':sdef,
    'SK_LRD_016':s016,'SK_LRD_017':s017,'SK_LRD_018':s018,'SK_LRD_019':s019,'SK_LRD_020':s020,'SK_LRD_021':s021,'SK_LRD_022':s022,'troop_guard':tguard,'troop_knight':tknight,'troop_priest':tpriest}
if __name__ == "__main__":
    for name, make in ALL.items():
        subprocess.run(["rsvg-convert", "-w", str(SIZE), "-h", str(SIZE), "-o", str(DEST / f"{name}.png")], input=make().encode(), check=True)
    print(f"{len(ALL)} icons -> {DEST}")
