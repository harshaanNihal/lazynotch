import sys; sys.path.insert(0,'/tmp/themes3-auditor')
from cm import *
from ic import *
def enc(v): 
    v=min(max(v,0),1); return 12.92*v if v<=0.0031308 else 1.055*v**(1/2.4)-0.055
PRO=[[0.152286,1.052583,-0.204868],[0.114503,0.786281,0.099216],[-0.003882,-0.048116,1.051998]]
DEU=[[0.367322,0.860646,-0.227968],[0.280085,0.672501,0.047413],[-0.011820,0.042940,0.968881]]
def cvd(c,M):
    l=[lin(x) for x in c]; return tuple(enc(sum(M[i][j]*l[j] for j in range(3))) for i in range(3))
def trio(a,b): return f"dE {de00(a,b):5.1f} protan {de00(cvd(a,PRO),cvd(b,PRO)):5.1f} deutan {de00(cvd(a,DEU),cvd(b,DEU)):5.1f} L {cr(a,b):.2f}"
def wash(ink,a,base): return mix(base,ink,a)
def washtest(p,alive,fault):
    card=wash(p['well'],0.5,p['ground'])
    return cr(alive,wash(alive,0.06,card)), cr(fault,wash(fault,0.06,card)), cr(alive,wash(alive,0.08,p['ground']))
print("--- A. bubble inks on #0062CC")
B=H('#0062CC')
for h in ['#FFFFFF','#E6E8F2','#F2E8F3','#F4F6FC','#EEF2F9']:
    c=H(h); print(f"  {h} on bubble {cr(c,B):.2f} sat {hs(c)[1]:.3f} | on daylight aliveInk {cr(c,P['daylight']['aliveInk']):.2f} (onAccent ink {cr(P['daylight']['ink'],P['daylight']['aliveInk']):.2f}) dE vs white {de00(c,(1,1,1)):.1f}")
print("--- B. Velvet fault candidates (orchid #F5B0EC)")
v=P['velvet']; icw=ic_well(v['ground'],v['well'],v['ink'])
for h in ['#FF6B6B','#FF4D4D','#FF5A5A','#FF5757','#FF5C52','#FF5F4F','#FF6452','#F9554F','#FF5E5E','#FF6259']:
    c=H(h); print(f"  {h} hue {hs(c)[0]:5.1f} g {cr(c,v['ground']):.2f} w {cr(c,v['well']):.2f} ICw {cr(c,icw):.2f} black {cr(c,BLACK):.2f} amber {hued(c,AMBER):.1f} red {hued(c,(1,0,0)):.1f} claude dE {de00(c,PROV['claude']):.1f} | vs orchid {trio(c,ORCHID)} | vs amber dE {de00(c,AMBER):.1f}")
print("   other packs alive~fault:"); 
for id in P: print(f"     {id:14s} {trio(P[id]['aliveInk'],P[id]['fault'])}  | ny~fault {trio(P[id]['nyInk'],P[id]['fault'])} | alive~ny {trio(P[id]['aliveInk'],P[id]['nyInk'])}")
print("--- C. Daylight aliveInk candidates")
d=P['daylight']; icw=ic_well(d['ground'],d['well'],d['ink'])
import colorsys
def mk(hue,s,target):
    # find v such that contrast on well >= target
    best=None
    for vi in range(100,0,-1):
        c=colorsys.hsv_to_rgb(hue/360,s,vi/100)
        if cr(c,d['well'])>=target and cr(c,d['ground'])>=target: best=c; break
    return best
cands=[H('#5F690A')]+[mk(h,0.9,4.62) for h in (75,82,90,100,110,120)]+[H('#4B6B0E'),H('#3F6F12')]
for c in cands:
    wt=washtest(d,c,d['fault'])
    print(f"  {hx(c)} hue {hs(c)[0]:5.1f} g {cr(c,d['ground']):.2f} w {cr(c,d['well']):.2f} | vs nyInk {trio(c,d['nyInk'])} | vs fault {trio(c,d['fault'])} | fillhue d {abs(hs(c)[0]-69.8):.1f} devin {hued(c,PROV['devin']):.1f} amber {hued(c,AMBER):.1f} | wash {wt[0]:.2f} pill {wt[2]:.2f}")
print("--- D. Neo gold candidates (amber #FFB454)")
n=P['neo-mirai']; icw=ic_well(n['ground'],n['well'],n['ink'])
for h in ['#D4AF37','#D9BE4E','#CDB84A','#C9B458','#D8C36A','#E0CE7A','#C2B14A','#BFB24F','#D6C25C','#E3D08A']:
    c=H(h); print(f"  {h} hue {hs(c)[0]:5.1f} sat {hs(c)[1]:.2f} g {cr(c,n['ground']):.2f} w {cr(c,n['well']):.2f} ICw {cr(c,icw):.2f} black {cr(c,BLACK):.2f} | vs amber {trio(c,AMBER)} hue {hued(c,AMBER):.1f} | devin {hued(c,PROV['devin']):.1f} dE {de00(c,PROV['devin']):.1f} | from gold dE {de00(c,H('#D4AF37')):.1f}")
print("--- E. Mono tints")
m=P['minimal-mono']
for a,bb in [('#F1F1F1','#EEF1F4'),('#A9A9A9','#A5A9AE'),('#888888','#84888D'),('#6E6E6E','#6B6E72')]:
    c=H(bb); o=H(a); print(f"  {a}->{bb} sat {hs(c)[1]:.3f} hue {hs(c)[0]:.0f} g {cr(c,m['ground']):.2f} (was {cr(o,m['ground']):.2f}) w {cr(c,m['well']):.2f} (was {cr(o,m['well']):.2f}) black {cr(c,BLACK):.2f} dE {de00(c,o):.2f}")
print("  ground sat",hs(m['ground']),"well",hs(m['well']),"deep",hs(m['deep']))
