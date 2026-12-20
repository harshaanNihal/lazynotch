import sys; sys.path.insert(0,'/tmp/themes3-auditor')
from cm import *
from ic import *
from cand import cvd,PRO,DEU,trio,washtest
print("=== Daylight stagger options")
d=P['daylight']; g,w=d['ground'],d['well']; icw=ic_well(g,w,d['ink'])
def show(n,a,ny,f):
    wt=washtest(d,a,f)
    print(f" {n}: alive {hx(a)} g{cr(a,g):.2f}/w{cr(a,w):.2f}/IC{cr(a,icw):.2f} ny {hx(ny)} g{cr(ny,g):.2f}/w{cr(ny,w):.2f}/IC{cr(ny,icw):.2f} fault {hx(f)} g{cr(f,g):.2f}/w{cr(f,w):.2f}/IC{cr(f,icw):.2f} hue f {hs(f)[0]:.1f} amber-d {hued(f,AMBER):.1f}")
    print(f"     alive~fault {trio(a,f)}\n     ny~fault    {trio(ny,f)}\n     alive~ny    {trio(a,ny)}\n     wash alive {wt[0]:.2f} fault {wt[1]:.2f} pill {wt[2]:.2f}")
A,NY,Fa=d['aliveInk'],d['nyInk'],d['fault']
show('today',A,NY,Fa)
show('fault=IC',A,NY,H('#A71A20'))
show('fault deep',A,NY,H('#8E141A'))
show('fault deep + alive mid',H('#525A09'),NY,H('#8E141A'))
show('linen-like all',H('#525A09'),H('#784C02'),H('#A71A20'))
print("=== Linen / Sticker ny~fault for reference")
for id in ('linen','sticker'):
    p=P[id]; print(id, trio(p['nyInk'],p['fault']))
print("=== backdrop ceilings (worst text ink on well; and on candidate backdrop colours)")
for id in ('neo-mirai','lab','velvet','night','daylight','minimal-mono'):
    p=P[id]; g,w=p['ground'],p['well']
    inks={k:p[k] for k in('ink','sec','dimText','aliveInk','nyInk','fault')}
    def worst(bg): 
        k=min(inks,key=lambda k:cr(inks[k],bg)); return f"{cr(inks[k],bg):.2f} ({k})"
    half=mix(g,w,0.5)
    print(f" {id:13s} on well {hx(w)}: {worst(w)} | well vs ground {cr(w,g):.3f} | half {hx(half)} vs ground {cr(half,g):.3f} worst {worst(half)} | mix(ground,alive,.07) {hx(mix(g,p['aliveFill'],0.07))} vs g {cr(mix(g,p['aliveFill'],0.07),g):.3f} worst {worst(mix(g,p['aliveFill'],0.07))} | lime.07 worst {worst(mix(g,LIME,0.07))}")
