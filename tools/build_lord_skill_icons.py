#!/usr/bin/env python3
"""Lord skill icons: simple outlined 2D pictures, one object each, on the colour of their branch.

Writes assets/icons/skill/lord/<id>.png. Needs rsvg-convert (librsvg2-bin).
Run again after changing a picture: python3 tools/build_lord_skill_icons.py
"""
import math
import subprocess
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
DEST = ROOT / "assets/icons/skill/lord"
SIZE = 256

OUT='#1b1526'
def wrap(body,c0,c1,defs='',b='#c59a4a'):
    return f'''<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 256 256" width="1024" height="1024"><defs>
<radialGradient id="bg" cx=".5" cy=".45" r=".75"><stop offset="0" stop-color="{c0}"/><stop offset="1" stop-color="{c1}"/></radialGradient>
<linearGradient id="gold" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#f7d57c"/><stop offset="1" stop-color="#c98a2c"/></linearGradient>
<linearGradient id="steel" x1="0" y1="0" x2="1" y2="0"><stop offset="0" stop-color="#eef2fa"/><stop offset="1" stop-color="#cdd6e8"/></linearGradient>
<clipPath id="in"><rect x="6" y="6" width="244" height="244" rx="20"/></clipPath>{defs}</defs>
<rect x="4" y="4" width="248" height="248" rx="22" fill="url(#bg)"/><g clip-path="url(#in)" stroke-linejoin="round" stroke-linecap="round">{body}</g>
<rect x="4" y="4" width="248" height="248" rx="22" fill="none" stroke="#0c0d18" stroke-width="8"/><rect x="5" y="5" width="246" height="246" rx="21" fill="none" stroke="{b}" stroke-width="4.5"/></svg>'''
S=f'stroke="{OUT}" stroke-width="6"'
def banner():
    flag='M82 52 C112 34 146 76 218 50 L194 98 L216 148 C150 172 116 128 82 148 Z'
    crown='M108 118 L102 80 L120 95 L134 72 L148 97 L167 84 L161 123 C143 126 126 116 108 118 Z'
    d=f'<clipPath id="f"><path d="{flag}"/></clipPath><linearGradient id="bl" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#4f86dc"/><stop offset="1" stop-color="#2f5db4"/></linearGradient>'
    b=f'''<ellipse cx="86" cy="229" rx="46" ry="9" fill="#0b1730" opacity=".55"/>
<g transform="translate(6 16) scale(.94) rotate(5 76 228)"><path d="M70 42 h12 v188 h-12z" fill="#a9713a" {S}/><path d="M70 42 h5 v188 h-5z" fill="#d09a58"/>
<path d="{flag}" fill="url(#bl)" {S}/>
<g clip-path="url(#f)"><path d="M124 30 C112 80 126 120 112 175 L146 175 C154 120 142 90 150 30Z" fill="#23478f" opacity=".75"/><path d="M188 30 C176 80 190 110 180 175 L240 175 L240 30Z" fill="#23478f" opacity=".55"/><path d="M92 30 C86 80 94 120 88 175 L102 175 C108 120 98 80 106 30Z" fill="#7fb0f2" opacity=".55"/><path d="M160 30 C152 80 166 120 156 175 L168 175 C176 120 164 80 172 30Z" fill="#7fb0f2" opacity=".45"/>
<path d="{flag}" fill="none" stroke="#e3b252" stroke-width="17"/><path d="{flag}" fill="none" stroke="{OUT}" stroke-width="6"/></g><path d="{flag}" fill="none" {S}/>
<path d="{crown}" fill="url(#gold)" stroke="#1a3060" stroke-width="4.5"/><path d="M109 109 C127 107 143 116 162 114" fill="none" stroke="#9a6420" stroke-width="3.5"/>
<path d="M62 42 h28 v9 h-28z" fill="url(#gold)" {S}/><path d="M76 10 L87 28 L76 42 L65 28Z" fill="url(#steel)" {S}/><path d="M76 13 L84 28 L76 39Z" fill="#9fabc6"/></g>'''
    return wrap(b,'#35568f','#172a50',d)
def bolt():
    B='M142 78 L96 148 L126 148 L104 216 L172 130 L138 130 L168 78 Z'
    d=f'<clipPath id="b"><path d="{B}"/></clipPath><linearGradient id="y" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#fff6cf"/><stop offset="1" stop-color="#ffd766"/></linearGradient>'
    cl='M62 92 C34 92 28 60 54 54 C54 28 92 20 106 38 C122 16 164 20 170 44 C196 34 224 52 212 76 C208 90 196 92 186 92 Z'
    b=f'''<path d="M0 226 C70 208 186 208 256 226 L256 256 L0 256Z" fill="#3a1118"/><path d="M60 219 L84 226 L76 240 M104 217 L112 234 L100 250 M112 234 L134 246 M104 217 L150 224 L168 240 M150 224 L190 220" fill="none" stroke="#ff9a4a" stroke-width="4.5"/>
<path d="{B}" fill="url(#y)" {S}/><g clip-path="url(#b)"><path d="M168 78 L138 130 L172 130 L104 216 L118 166 L146 138 L122 138 L154 78Z" fill="#ffae3d"/></g><path d="{B}" fill="none" {S}/>
<path d="{cl}" fill="#6d5a70" {S}/><path d="M62 89 C38 88 34 64 56 58 C60 34 90 26 104 44 C120 24 160 24 166 50 C176 44 190 44 198 50 C170 56 168 66 150 66 C130 74 118 60 102 70 C84 70 78 78 62 89Z" fill="#97829a"/>
<path d="M68 206 l14 -12 10 12 -8 9z" fill="#8a4a42" {S}/><path d="M160 200 l12 -14 14 9 -6 14z" fill="#8a4a42" {S}/>'''
    return wrap(b,'#96343a','#45131f',d)
def ret():
    W1='M140 126 C148 92 176 66 232 58 C234 76 226 90 212 98 C222 100 222 104 220 108 C214 122 202 130 188 132 C194 136 194 140 190 144 C178 156 154 156 140 146 Z'
    w=f'<path d="{W1}" fill="#f4f1ff" {S}/><path d="M140 146 C154 156 178 156 190 144 C194 140 194 136 188 132 C172 138 154 138 140 134Z" fill="#c9c1ec"/><path d="M188 132 C202 130 214 122 220 108 C222 104 222 100 212 98 C196 110 176 116 160 116 M188 132 C176 134 164 134 154 130" fill="none" stroke="{OUT}" stroke-width="5"/><path d="{W1}" fill="none" {S}/>'
    b=f'''<ellipse cx="128" cy="29" rx="32" ry="8" fill="none" stroke="{OUT}" stroke-width="11"/><ellipse cx="128" cy="29" rx="32" ry="8" fill="none" stroke="#f2c766" stroke-width="5.5"/>
<g>{w}</g><g transform="translate(256 0) scale(-1 1)">{w}</g>
<path d="M115 104 L141 104 L139 206 L128 228 L117 206Z" fill="url(#steel)" {S}/><path d="M128 107 L138 107 L136 205 L128 222Z" fill="#9fabc6"/>
<path d="M121 58 h14 v36 h-14z" fill="#7a3f8f" {S}/><path d="M121 70 h14 M121 82 h14" stroke="#c98be0" stroke-width="3.5"/>
<path d="M90 92 C104 98 152 98 166 92 L168 104 C152 112 104 112 88 104Z" fill="url(#gold)" {S}/><circle cx="128" cy="56" r="9" fill="url(#gold)" {S}/><circle cx="128" cy="102" r="6.5" fill="#b56be0" stroke="{OUT}" stroke-width="4"/>'''
    return wrap(b,'#6a4797','#2c1a4c')
AURA=('#35568f','#172a50'); CMD=('#8f6632','#432b10'); ULT=('#6a4797','#2c1a4c'); ATT=('#96343a','#45131f')
S5=f'stroke="{OUT}" stroke-width="5"'
def poly(p,fill,st=S,x=''): return f'<path d="{p}" fill="{fill}" {st} {x}/>'
def shadow(cx,cy,rx,c='#000',o=.28): return f'<ellipse cx="{cx}" cy="{cy}" rx="{rx}" ry="{rx*.17:.0f}" fill="{c}" opacity="{o}"/>'
def sword(grip='#8a5530',gem='#d9473f'):
    return f'''{poly('M115 176 L115 50 L128 24 L141 50 L141 176Z','url(#steel)')}<path d="M128 30 L138 51 L138 173 L128 173Z" fill="#9fabc6"/>
{poly('M121 186 h14 v32 h-14z',grip)}<path d="M121 197 h14 M121 208 h14" stroke="#d6a06a" stroke-width="3.5"/>
{poly('M90 172 C104 178 152 178 166 172 L169 186 C152 194 104 194 87 186Z','url(#gold)')}<circle cx="128" cy="225" r="9" fill="url(#gold)" {S}/><circle cx="128" cy="183" r="6" fill="{gem}" stroke="{OUT}" stroke-width="4"/>'''
def s001(): # 지휘: raised sword, attack going up
    ch=lambda x,y:f'<path d="M{x-24} {y+22} L{x} {y} L{x+24} {y+22} L{x+24} {y+42} L{x} {y+20} L{x-24} {y+42}Z" fill="#ff9a4a" {S}/>'
    return wrap(ch(54,84)+ch(54,128)+ch(202,84)+ch(202,128)+sword(),*CMD)
def s002(): # 수비: round shield
    b=shadow(128,226,66)
    b+=f'<circle cx="128" cy="126" r="88" fill="url(#steel)" {S}/><path d="M190 64 A88 88 0 0 1 66 188 A96 96 0 0 0 190 64Z" fill="#9fabc6"/><circle cx="128" cy="126" r="66" fill="#3f73c8" {S}/><path d="M175 80 A66 66 0 0 1 82 173 A78 78 0 0 0 175 80Z" fill="#2c559c"/>'
    b+=f'<path d="M119 62 h18 v55 h55 v18 h-55 v55 h-18 v-55 h-55 v-18 h55z" fill="url(#gold)" {S5}/><circle cx="128" cy="126" r="22" fill="url(#gold)" {S}/><path d="M118 120 A12 12 0 0 1 130 113" fill="none" stroke="#fff0bd" stroke-width="5"/>'
    for a in range(45,360,90): b+=f'<circle cx="{128+77*math.cos(math.radians(a)):.1f}" cy="{126+77*math.sin(math.radians(a)):.1f}" r="5" fill="#6c7796" stroke="{OUT}" stroke-width="3.5"/>'
    b+=f'<circle cx="128" cy="126" r="88" fill="none" {S}/>'
    return wrap(b,*CMD)
def s003(): # 돌격: lance thrust with speed streaks
    st=lambda x,y,l:f'<path d="M{x} {y} L{x+l} {y-l*.0}" stroke="#ffb26b" stroke-width="8"/>'
    b='<g transform="rotate(-38 128 128)">'+st(10,84,70)+st(-12,106,52)+st(-12,152,52)+st(10,174,70)
    b+=poly('M4 121 h128 v14 h-128z','#a9713a')+'<path d="M7 131 h122 v3 h-122z" fill="#7d4e25"/>'
    b+=poly('M60 114 h34 v28 h-34z','#c8402f')+'<path d="M70 115 l6 26 M82 115 l6 26" stroke="#ff9a7a" stroke-width="4"/>'
    b+=poly('M120 96 C140 104 146 118 146 128 C146 138 140 152 120 160 C126 138 126 118 120 96Z','url(#gold)')
    b+=poly('M146 112 L250 128 L146 144 C150 134 150 122 146 112Z','#eef2fa')+'<path d="M149 129 L240 129 L149 141Z" fill="#9fabc6"/></g>'
    return wrap(b,*ATT)
def s005(): # 결속: two linked rings
    def ring(cx,g,d): return f'<circle cx="{cx}" cy="128" r="46" fill="none" stroke="{OUT}" stroke-width="32"/><circle cx="{cx}" cy="128" r="46" fill="none" stroke="{g}" stroke-width="20"/><path d="M{cx-43} 146 A46 46 0 0 0 {cx+43} 146" fill="none" stroke="{d}" stroke-width="20"/>'+f'<path d="M{cx-34} 102 A42 42 0 0 1 {cx+6} 83" fill="none" stroke="#fff" stroke-width="5" opacity=".75"/>'
    d='<clipPath id="lk"><rect x="90" y="50" width="76" height="78"/></clipPath>'
    b=shadow(128,206,84)+ring(157,'#d5ddee','#9fabc6')+ring(99,'#f0c763','#c98a2c')+f'<g clip-path="url(#lk)">{ring(157,"#d5ddee","#9fabc6")}</g>'
    return wrap(b,*AURA,d)
def s006(): # 노련한 지휘: medal
    star=' '.join(('M' if i==0 else 'L')+f'{128+r*math.sin(a):.1f} {158-r*math.cos(a):.1f}' for i in range(10) for r,a in [((36 if i%2==0 else 16),i*math.pi/5)])+'Z'
    b=poly('M74 24 L112 24 L138 108 L108 116Z','#4f86dc')+poly('M182 24 L144 24 L118 108 L148 116Z','#3563b5')+'<path d="M88 27 L98 27 L124 108 L115 111Z M168 27 L158 27 L132 108 L141 111Z" fill="#f4f1ff"/>'
    b+=f'<circle cx="128" cy="158" r="62" fill="url(#gold)" {S}/><path d="M172 114 A62 62 0 0 1 84 202 A74 74 0 0 0 172 114Z" fill="#b5772a"/><circle cx="128" cy="158" r="62" fill="none" {S}/><circle cx="128" cy="158" r="46" fill="#a9682a" {S5}/>'+poly(star,'#ffe39a',S5)
    return wrap(b,*AURA)
def s007(): # 철벽: battlement wall
    o='M30 214 V72 H70 V98 H94 V72 H162 V98 H186 V72 H226 V214Z'
    b=shadow(128,220,110)+poly(o,'#b9c3d8')+f'<clipPath id="w"><path d="{o}"/></clipPath><g clip-path="url(#w)">'
    for x,y,w in((30,112,48),(118,112,50),(70,146,48),(168,146,58),(30,180,50),(120,180,52)): b+=f'<rect x="{x}" y="{y}" width="{w}" height="34" fill="#94a1bd"/>'
    b+=f'<path d="M30 112 H226 M30 146 H226 M30 180 H226 M78 112 V146 M118 112 V146 M168 112 V146 M70 146 V180 M118 146 V180 M168 146 V180 M80 180 V214 M120 180 V214 M172 180 V214" stroke="{OUT}" stroke-width="5" fill="none"/><path d="M34 77 H66 M98 77 H158 M190 77 H222" stroke="#eef2fa" stroke-width="5"/></g>'+f'<path d="{o}" fill="none" {S}/>'
    b+=poly('M128 50 C146 62 160 64 176 64 C178 112 164 146 128 166 C92 146 78 112 80 64 C96 64 110 62 128 50Z','url(#gold)')+poly('M128 68 C142 76 150 78 162 78 C162 110 152 134 128 149 C104 134 94 110 94 78 C106 78 114 76 128 68Z','#4f86dc',S5)+'<path d="M130 73 C142 79 150 81 159 81 C159 108 150 131 130 144Z" fill="#2f5db4"/>'
    return wrap(b,*AURA)
def s008(): # 오라 특화: three gems on a ring
    b=f'<circle cx="128" cy="134" r="66" fill="none" stroke="{OUT}" stroke-width="24"/><circle cx="128" cy="134" r="66" fill="none" stroke="#e3b252" stroke-width="13"/>'
    for a,c,d in((-90,'#f4f1ff','#c3bdea'),(30,'#7fb0f2','#3f73c8'),(150,'#ff8a6a','#c8402f')):
        x=128+66*math.cos(math.radians(a)); y=134+66*math.sin(math.radians(a)); b+=poly(f'M{x:.0f} {y-38:.0f} l28 38 l-28 38 l-28 -38z',c)+f'<path d="M{x:.0f} {y-33:.0f} l24 33 l-24 33z" fill="{d}"/>'
    return wrap(b,*AURA)
def s009(): # 왕의 위엄: royal crown
    b=shadow(128,210,88)
    b+=poly('M50 186 L30 86 L78 122 L98 62 L128 112 L158 62 L178 122 L226 86 L206 186Z','url(#gold)')+'<path d="M128 122 L156 76 L176 134 L217 98 L205 172 L128 180Z" fill="#b5772a" opacity=".45"/>'
    for x,y in((30,84),(98,56),(158,56),(226,84)): b+=f'<circle cx="{x}" cy="{y}" r="11" fill="#ffe39a" {S5}/>'
    b+=poly('M46 172 C90 186 166 186 210 172 L206 204 C166 216 90 216 50 204Z','#f7d57c')+poly('M128 180 l13 14 l-13 14 l-13 -14z','#d9473f',S5)+poly('M82 180 l9 11 l-10 10 l-9 -12z M174 180 l-9 11 l10 10 l9 -12z','#7fb0f2',S5)
    return wrap(b,*AURA)
def s010(): # 전장 장악: hourglass
    g='M80 58 H176 C176 96 150 112 142 128 C150 144 176 160 176 198 H80 C80 160 106 144 114 128 C106 112 80 96 80 58Z'
    b=shadow(128,228,72)+poly(g,'#cfe2fa')+'<path d="M92 84 H164 C158 102 142 112 134 126 H122 C114 112 98 102 92 84Z" fill="#f4b84a"/><path d="M128 124 V180" stroke="#f4b84a" stroke-width="6"/><path d="M86 196 C90 176 108 166 128 160 C148 166 166 176 170 196Z" fill="#f4b84a"/><path d="M128 160 C148 166 166 176 170 196 H138 C142 182 138 170 128 160Z" fill="#d98f2a"/><path d="M92 68 C94 92 108 106 116 116" fill="none" stroke="#fff" stroke-width="6"/>'+f'<path d="{g}" fill="none" {S}/>'
    b+=poly('M62 34 H194 V58 H62Z','#a9713a')+poly('M62 198 H194 V222 H62Z','#a9713a')+'<path d="M66 39 H190 M66 203 H190" stroke="#d09a58" stroke-width="5"/>'
    b+=poly('M66 58 h12 v140 h-12z M178 58 h12 v140 h-12z','url(#gold)')
    return wrap(b,*AURA)
def s012(): # 승리의 함성: war horn
    b='<g transform="translate(-10 8)">'+poly('M34 90 C44 150 96 196 156 172 C176 164 188 146 196 124 L150 78 C142 112 128 128 106 126 C80 124 60 106 52 82Z','#f3e3c3')
    b+='<path d="M40 104 C56 152 100 184 150 168 C172 160 184 144 192 126 L178 112 C166 140 148 154 120 154 C84 152 56 130 40 104Z" fill="#cfa777"/>'
    b+=f'<path d="M34 90 C44 150 96 196 156 172 C176 164 188 146 196 124 L150 78 C142 112 128 128 106 126 C80 124 60 106 52 82Z" fill="none" {S}/>'
    b+=poly('M84 120 L68 164 L84 174 L101 126Z','url(#gold)')+poly('M30 92 L26 78 L48 70 L54 84Z','url(#gold)')
    b+=f'<ellipse cx="174" cy="100" rx="17" ry="37" transform="rotate(-45 174 100)" fill="url(#gold)" {S}/><ellipse cx="176" cy="98" rx="8" ry="25" transform="rotate(-45 176 98)" fill="#5a3314"/></g>'
    b+=f'<g fill="none"><path d="M176 52 A52 52 0 0 1 208 84" stroke="{OUT}" stroke-width="19"/><path d="M182 24 A78 78 0 0 1 236 78" stroke="{OUT}" stroke-width="19"/><path d="M176 52 A52 52 0 0 1 208 84 M182 24 A78 78 0 0 1 236 78" stroke="#ffb04f" stroke-width="9"/></g>'
    return wrap(b,*CMD)
def s013(): # 격려의 노래: lute with healing notes
    b='<g transform="translate(14 34) scale(.86) rotate(38 128 128)">'+poly('M118 6 h20 v104 h-20z','#7d4e25')+poly('M112 -18 h32 l-4 32 h-24z','#a9713a')
    for y in(-8,6): b+=f'<circle cx="106" cy="{y}" r="6" fill="url(#gold)" stroke="{OUT}" stroke-width="4"/><circle cx="150" cy="{y}" r="6" fill="url(#gold)" stroke="{OUT}" stroke-width="4"/>'
    b+=poly('M128 82 C168 100 186 134 184 166 C182 202 156 222 128 222 C100 222 74 202 72 166 C70 134 88 100 128 82Z','#e0a35a')+'<path d="M128 88 C164 104 180 136 178 166 C176 198 152 216 128 216 C160 190 164 130 128 88Z" fill="#b8763a"/>'
    b+=f'<circle cx="128" cy="146" r="19" fill="#4a2912" {S5}/>'+poly('M104 190 h48 v10 h-48z','#7d4e25',S5)+'<path d="M123 14 V190 M133 14 V190" stroke="#fff3d6" stroke-width="3"/></g>'
    b+=f'<path d="M50 104 V46 L92 36 V92" fill="none" stroke="{OUT}" stroke-width="19"/><ellipse cx="41" cy="106" rx="18" ry="14" fill="{OUT}"/><ellipse cx="83" cy="95" rx="18" ry="14" fill="{OUT}"/><path d="M50 104 V46 L92 36 V92" fill="none" stroke="#8fe08a" stroke-width="8"/><ellipse cx="41" cy="106" rx="12" ry="8.5" fill="#8fe08a"/><ellipse cx="83" cy="95" rx="12" ry="8.5" fill="#8fe08a"/>'
    return wrap(b,*CMD)
def s015(): # 최후의 명령: sealed royal order
    b=shadow(128,226,76)+poly('M62 52 H194 V204 H62Z','#f6e7c4')+'<path d="M160 55 H191 V201 H160Z" fill="#dcc193"/>'
    b+='<path d="M84 92 H172 M84 112 H172 M84 132 H150" stroke="#9a7447" stroke-width="7"/>'
    b+=poly('M50 34 H206 C218 34 218 62 206 62 H50 C38 62 38 34 50 34Z','#fff4da')+'<path d="M48 54 H208" stroke="#dcc193" stroke-width="7"/>'+poly('M50 192 H206 C218 192 218 220 206 220 H50 C38 220 38 192 50 192Z','#fff4da')+'<path d="M48 212 H208" stroke="#dcc193" stroke-width="7"/>'
    b+=poly('M112 168 L98 232 L116 222 L128 238 L132 176Z','#8a3fb0')+poly('M146 168 L160 232 L142 222 L130 238 L126 176Z','#6f2f93')
    b+=f'<circle cx="129" cy="162" r="37" fill="#b04fd0" {S}/><path d="M155 136 A37 37 0 0 1 103 188 A46 46 0 0 0 155 136Z" fill="#7f349e"/><circle cx="129" cy="162" r="37" fill="none" {S}/>'+poly('M110 177 L106 149 L119 159 L129 142 L139 159 L152 149 L148 177Z','url(#gold)',f'stroke="{OUT}" stroke-width="4"')
    return wrap(b,*ULT)
def sbal():
    def pan(x): return f'<path d="M{x} 78 L{x-32} 140 M{x} 78 L{x+32} 140" stroke="{OUT}" stroke-width="5"/>'+poly(f'M{x-40} 140 H{x+40} C{x+36} 172 {x-36} 172 {x-40} 140Z','url(#gold)')+f'<path d="M{x+4} 144 H{x+35} C{x+30} 158 {x+14} 162 {x+2} 163Z" fill="#b5772a"/>'
    b=shadow(128,222,70)+pan(58)+pan(198)+poly('M121 56 h14 v146 h-14z','url(#gold)')+poly('M82 220 C86 200 108 198 128 198 C148 198 170 200 174 220Z','url(#gold)')
    b+=poly('M50 72 C84 64 108 62 128 62 C148 62 172 64 206 72 L206 84 C172 78 148 78 128 78 C108 78 84 78 50 84Z','#f7d57c')+poly('M128 26 l18 24 l-18 24 l-18 -24z','#7fb0f2')+'<path d="M128 31 l14 19 l-14 19z" fill="#3f73c8"/>'
    return wrap(b,*AURA)
def satk():
    sw=f'<g transform="translate(128 132) scale(.98) rotate(43) translate(-128 -130)">{sword()}</g>'
    return wrap(f'<g transform="translate(256 0) scale(-1 1)">{sw}</g>{sw}',*AURA)
def sdef(): # closed helm with plume
    b=shadow(128,226,70)+poly('M126 52 C130 20 176 8 214 34 C234 50 232 84 220 104 C206 78 180 62 140 66Z','#e5533f')+'<path d="M140 62 C178 56 206 72 220 98 C226 76 218 56 200 50 C180 42 154 48 140 62Z" fill="#b53a2c"/>'
    h='M128 48 C176 48 198 82 198 122 L194 184 C176 210 148 220 128 224 C108 220 80 210 62 184 L58 122 C58 82 80 48 128 48Z'
    b+=poly(h,'url(#steel)')+'<path d="M128 51 C174 51 195 84 195 122 L191 182 C175 206 148 216 128 220Z" fill="#9fabc6"/>'
    b+=poly('M120 46 h16 v66 h-16z','url(#gold)')+poly('M70 112 C90 104 110 106 128 116 C146 106 166 104 186 112 L180 140 C160 142 146 138 138 132 L138 192 H118 L118 132 C110 138 96 142 76 140Z','#241c33')
    b+=poly('M58 116 C80 92 110 94 128 104 C146 94 176 92 198 116 L198 102 C176 80 146 82 128 92 C110 82 80 80 58 102Z','url(#gold)',S5)
    b+=f'<path d="M80 164 h20 M82 180 h18 M156 164 h20 M156 180 h18" stroke="{OUT}" stroke-width="6"/>'
    return wrap(b,*AURA)
ALL={'SK_LRD_001':s001,'SK_LRD_002':s002,'SK_LRD_003':s003,'SK_LRD_004':banner,'SK_LRD_005':s005,'SK_LRD_006':s006,'SK_LRD_007':s007,'SK_LRD_008':s008,'SK_LRD_009':s009,'SK_LRD_010':s010,'SK_LRD_011':bolt,'SK_LRD_012':s012,'SK_LRD_013':s013,'SK_LRD_014':ret,'SK_LRD_015':s015,'spec_balanced':sbal,'spec_attack':satk,'spec_defense':sdef}
if __name__ == "__main__":
    for name, make in ALL.items():
        subprocess.run(["rsvg-convert", "-w", str(SIZE), "-h", str(SIZE), "-o", str(DEST / f"{name}.png")], input=make().encode(), check=True)
    print(f"{len(ALL)} icons -> {DEST}")
