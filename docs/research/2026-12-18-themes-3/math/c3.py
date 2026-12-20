import sys,io,contextlib; sys.path.insert(0,'/tmp/themes3-auditor')
from cm import *
from ic import *
with contextlib.redirect_stdout(io.StringIO()):
    from cand import cvd,PRO,DEU,trio
f=P['fern']; g,w=f['ground'],f['well']; icw=ic_well(g,w,f['ink'])
print("Fern fault candidates vs sage #85B57E")
for h in ['#FF6B6B','#FF5A5A','#FF4D4D','#F25555','#E84A4A']:
    c=H(h); print(f"  {h} g {cr(c,g):.2f} w {cr(c,w):.2f} ICw {cr(c,icw):.2f} black {cr(c,BLACK):.2f} | vs sage {trio(c,f['aliveInk'])} | vs amber {trio(c,AMBER)}")
print("Night well near-duplicates vs #161C36:")
for h in ['#1a1a33','#22192d','#131f29','#0a0d1a']:
    print(f"  {h} dE00 {de00(H(h),H('#161C36')):.1f}")
print("Mono asleep fill at 0.55 on black:", hx(mix(BLACK,H('#37383B'),0.55)), f"{cr(mix(BLACK,H('#37383B'),0.55),BLACK):.2f}", "ring", f"{cr(H('#6E6E6E'),BLACK):.2f}")
print("Daylight onBubble #EEF2F9: bubble", f"{cr(H('#EEF2F9'),H('#0062CC')):.2f}", "on aliveInk", f"{cr(H('#EEF2F9'),P['daylight']['aliveInk']):.2f}", "on IC aliveInk #525A09", f"{cr(H('#EEF2F9'),H('#525A09')):.2f}", "sat", f"{hs(H('#EEF2F9'))[1]:.3f}")
# user accents on daylight: onAliveInk picks max(onAccent ink, onBubble) against darkened accent inks
d=P['daylight']
for n,a in {'mint':H('#9df2c6'),'glacier':H('#8fbeff'),'lilac':H('#d8b8ff'),'orchid':H('#f5b0ec')}.items():
    ink=darkened(a,[d['ground'],d['well']],4.6)
    print(f"  daylight accent {n}: ink {hx(ink)} white {cr((1,1,1),ink):.2f} new {cr(H('#EEF2F9'),ink):.2f} onAccent {cr(d['ink'],ink):.2f}")
