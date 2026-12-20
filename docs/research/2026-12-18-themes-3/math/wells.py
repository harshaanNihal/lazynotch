import sys; sys.path.insert(0,'/tmp/themes3-auditor')
from cm import *
from ic import *
DARKW=["#161c36","#222222","#2a2a30","#1c2a22"]; LIGHTW=["#e8e2d4","#e4e4ea","#dfe4f2"]
def row(id,extra=[]):
    p=P[id]; own=[hx(p['well']).lower(),hx(p['ground']).lower()]
    shared=(LIGHTW if p['light'] else DARKW)+extra
    seen={hx(p['well']).lower()}; out=[]
    def ok(h):
        c=H(h); return all(cr(p[k],c)>=4.5 for k in('ink','sec','dimText'))
    for h in own+shared:
        if h in seen: continue
        seen.add(h)
        if ok(h): out.append(h)
    for k in('dim','deep','sec','dimText'):
        h=hx(p[k]).lower()
        if len(out)<3 and h not in seen:
            seen.add(h)
            if ok(h): out.append(h)
    return out
for id in P:
    p=P[id]
    print(f"{id:14s} well row: {row(id)}   (dimText on own well {cr(p['dimText'],p['well']):.2f})")
print("Night dimText on candidates:")
n=P['night']
for h in ['#161c36','#1c2a22','#222222','#2a2a30','#12202e','#1a1a33','#221a36','#1f1a30','#14212b','#201b2e','#1b1f2e','#22192d','#131f29']:
    c=H(h); print(f"  {h} dimText {cr(n['dimText'],c):.2f} vs ground {cr(c,n['ground']):.2f} black {cr(c,BLACK):.2f} icon {cr(mix(c,n['ink'],0.7),c):.2f}")
