"""Rebuild the field monster frames of all three worlds (needs Pillow, numpy, scipy).

    python3 tools/mob_art/build.py            # writes assets/sprites/monsters/<id>/*.png
    python3 tools/mob_art/build.py /some/dir  # writes there instead
    ONLY=orc_ python3 tools/mob_art/build.py  # only ids that start with this
"""
from elf_orc_mobs import *
from multiprocessing import Pool
import os, sys
OUT = sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'assets', 'sprites', 'monsters')
def job(a):
    n,f,p=a; c=f(); d=f'{OUT}/{n}'; os.makedirs(d,exist_ok=True); r=[]
    for k in ORDER:
        i=c.frame(p[k]); b=i.getbbox()
        while k=='death_00' and b[3]>114: g=p[k]['*']; p[k]['*']=(g[0],g[1],g[2]-3,g[3],g[4]); i=c.frame(p[k]); b=i.getbbox()
        i.save(f'{d}/{k}.png',optimize=True); r.append((k,b))
    return n,[(k,b) for k,b in r if b[0]<=0 or b[1]<=0 or b[2]>=CW or b[3]>=CH]
if __name__=='__main__':
    with Pool(4) as P:
        for n,e in P.imap(job,[a for a in ALL+WORLD if a[0].startswith(os.environ.get('ONLY',''))]): print(n,'EDGE' if e else 'ok',e)
